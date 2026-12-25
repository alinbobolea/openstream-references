classdef ThreeFieldCaseListTest < matlab.unittest.TestCase
    %THREEFIELDCASELISTTEST Checks of the case lists of the targets three-field
    % (cases/three-field.json) and three-field-2 (cases/three-field-2.json):
    % the cases are cases of the three-field solver with names that are unique
    % over both lists, every wall layout keeps the total perimeter of the
    % one-wall channel and power fractions that add up to one, the default film
    % and drop models are among the cases of the first list, and every
    % transient case has a changing boundary condition. Where upstream's code
    % is on the path (the tests job checks it out), both lists also pass
    % validateCaseList.
    %
    % Each check is a function of a list, run on the real list and on the same
    % list with one fault, so that the check is seen to fail.

    properties
        list
        second
    end

    methods (TestClassSetup)

        function addPathsAndReadList(testCase)
            import matlab.unittest.fixtures.PathFixture
            here = fileparts(mfilename('fullpath'));
            testCase.applyFixture(PathFixture(fullfile(here, '..', 'matlab')));
            testCase.list = ThreeFieldCaseListTest.read('three-field.json');
            testCase.second = ThreeFieldCaseListTest.read('three-field-2.json');
        end

    end

    methods (Static)

        function list = read(file)
            here = fileparts(mfilename('fullpath'));
            raw = jsondecode(fileread(fullfile(here, '..', 'cases', file)));
            if iscell(raw)
                list = reshape(raw, 1, []);
            else
                list = num2cell(reshape(raw, 1, []));
            end
        end

        function problems = sharedNameProblems(first, second)
            problems = strings(1, 0);
            shared = intersect(ThreeFieldCaseListTest.names(first), ...
                ThreeFieldCaseListTest.names(second));
            for name = reshape(shared, 1, [])
                problems(end+1) = name + ": in both lists"; %#ok<AGROW>
            end
        end

        function problems = nameProblems(list)
            problems = strings(1, 0);
            names = ThreeFieldCaseListTest.names(list);
            if numel(unique(names)) ~= numel(names)
                problems(end+1) = "two cases have one name";
            end
            for k = 1:numel(list)
                c = list{k};
                if ~startsWith(names(k), "thf_")
                    problems(end+1) = names(k) + ": no prefix thf_"; %#ok<AGROW>
                end
                if string(c.solver) ~= "Solvers.ThreeField.ThreeFieldSolver"
                    problems(end+1) = names(k) + ": not the three-field solver"; %#ok<AGROW>
                end
            end
        end

        function problems = wallProblems(list)
            problems = strings(1, 0);
            for k = 1:numel(list)
                c = list{k};
                name = string(c.name);
                perim = 0.0276;
                if isfield(c, 'geometry') && isfield(c.geometry, 'PERIM')
                    perim = c.geometry.PERIM(:)';
                end
                if abs(sum(perim) - 0.0276) > 1e-12
                    problems(end+1) = name + ": total perimeter"; %#ok<AGROW>
                end
                if ~isfield(c, 'boundaryConditions')
                    continue
                end
                for e = 1:numel(c.boundaryConditions)
                    if iscell(c.boundaryConditions)
                        entry = c.boundaryConditions{e};
                    else
                        entry = c.boundaryConditions(e);
                    end
                    if numel(entry.WPOWER) ~= numel(entry.WMESH) * numel(perim)
                        problems(end+1) = name + ": number of power fractions"; %#ok<AGROW>
                    end
                    if abs(sum(entry.WPOWER) - 1) > 1e-12
                        problems(end+1) = name + ": power fractions add up wrong"; %#ok<AGROW>
                    end
                end
            end
        end

        function problems = defaultModelProblems(list)
            problems = strings(1, 0);
            names = ThreeFieldCaseListTest.names(list);
            index = find(names == "thf_default_models", 1);
            if isempty(index)
                problems(end+1) = "no case thf_default_models";
            elseif ~isfield(list{index}, 'model') ...
                    || string(list{index}.model.MOMENTFILM) ~= "ALGEBRAIC" ...
                    || string(list{index}.model.MOMENTDROP) ~= "SLIP"
                problems(end+1) = "thf_default_models does not set ALGEBRAIC and SLIP";
            end
            if ~ismember("thf_default_slip_ratio", names)
                problems(end+1) = "no case thf_default_slip_ratio";
            end
        end

        function problems = transientProblems(list)
            % A case thf_tr_* reads a transient file, or has a boundary
            % condition that changes in time.
            problems = strings(1, 0);
            names = ThreeFieldCaseListTest.names(list);
            count = 0;
            for k = 1:numel(list)
                c = list{k};
                if ~startsWith(names(k), "thf_tr_")
                    continue
                end
                count = count + 1;
                if contains(string(c.bcFile), "transient")
                    continue
                end
                if ~isfield(c, 'boundaryConditions') || numel(c.boundaryConditions) < 2
                    problems(end+1) = names(k) + ": nothing changes in time"; %#ok<AGROW>
                end
            end
            if count == 0
                problems(end+1) = "no transient case";
            end
        end

        function names = names(list)
            names = strings(1, numel(list));
            for k = 1:numel(list)
                names(k) = string(list{k}.name);
            end
        end

    end

    methods (Test)

        function testNamesAndSolver(testCase)
            testCase.verifyEmpty(ThreeFieldCaseListTest.nameProblems(testCase.list));
            broken = testCase.list;
            broken{2}.name = broken{1}.name;
            testCase.verifyNotEmpty(ThreeFieldCaseListTest.nameProblems(broken));
        end

        function testWallLayouts(testCase)
            testCase.verifyEmpty(ThreeFieldCaseListTest.wallProblems(testCase.list));
            broken = testCase.list;
            broken{1}.geometry = struct('PERIM', [0.01 0.01]);
            testCase.verifyNotEmpty(ThreeFieldCaseListTest.wallProblems(broken));
        end

        function testTheDefaultModelsAreCases(testCase)
            testCase.verifyEmpty( ...
                ThreeFieldCaseListTest.defaultModelProblems(testCase.list));
            broken = testCase.list;
            index = find(ThreeFieldCaseListTest.names(broken) == "thf_default_models", 1);
            broken{index}.model.MOMENTDROP = 'EQUILIBRIUM';
            testCase.verifyNotEmpty( ...
                ThreeFieldCaseListTest.defaultModelProblems(broken));
        end

        function testTheTransientCasesChangeInTime(testCase)
            testCase.verifyEmpty( ...
                ThreeFieldCaseListTest.transientProblems(testCase.list));
            broken = testCase.list;
            index = find(ThreeFieldCaseListTest.names(broken) == "thf_tr_power_step", 1);
            broken{index} = rmfield(broken{index}, 'boundaryConditions');
            testCase.verifyNotEmpty( ...
                ThreeFieldCaseListTest.transientProblems(broken));
        end

        function testTheSecondListNamesSolverAndWalls(testCase)
            testCase.verifyEmpty(ThreeFieldCaseListTest.nameProblems(testCase.second));
            testCase.verifyEmpty(ThreeFieldCaseListTest.wallProblems(testCase.second));
            broken = testCase.second;
            broken{1}.solver = 'Solvers.TwoFluid.TwoFluidSolver';
            testCase.verifyNotEmpty(ThreeFieldCaseListTest.nameProblems(broken));
        end

        function testNoNameIsInBothLists(testCase)
            testCase.verifyEmpty(ThreeFieldCaseListTest.sharedNameProblems( ...
                testCase.list, testCase.second));
            broken = testCase.second;
            broken{1}.name = testCase.list{1}.name;
            testCase.verifyNotEmpty(ThreeFieldCaseListTest.sharedNameProblems( ...
                testCase.list, broken));
        end

        function testTheSecondListTransientCasesChangeInTime(testCase)
            testCase.verifyEmpty( ...
                ThreeFieldCaseListTest.transientProblems(testCase.second));
            broken = testCase.second;
            index = find(ThreeFieldCaseListTest.names(broken) ...
                == "thf_tr_flow_ramp_060", 1);
            broken{index} = rmfield(broken{index}, 'boundaryConditions');
            testCase.verifyNotEmpty( ...
                ThreeFieldCaseListTest.transientProblems(broken));
        end

        function testTheListsPassTheCaseListValidation(testCase)
            root = fullfile(fileparts(mfilename('fullpath')), '..', ...
                'upstream', 'openstream');
            testCase.assumeTrue(isfolder(root), 'upstream code is not checked out');
            import matlab.unittest.fixtures.PathFixture
            testCase.applyFixture(PathFixture(root));
            validateCaseList(testCase.list, root);
            validateCaseList(testCase.second, root);
        end

    end

end
