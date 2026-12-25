classdef ThreeFieldCaseListTest < matlab.unittest.TestCase
    %THREEFIELDCASELISTTEST Checks of the case list of the target three-field
    % (cases/three-field.json): the cases are cases of the three-field solver
    % with unique names, every wall layout keeps the total perimeter of the
    % one-wall channel and power fractions that add up to one, the default film
    % and drop models are among the cases, and every transient case has a
    % changing boundary condition. Where upstream's code is on the path (the
    % tests job checks it out), the list also passes validateCaseList.
    %
    % Each check is a function of a list, run on the real list and on the same
    % list with one fault, so that the check is seen to fail.

    properties
        list
    end

    methods (TestClassSetup)

        function addPathsAndReadList(testCase)
            import matlab.unittest.fixtures.PathFixture
            here = fileparts(mfilename('fullpath'));
            testCase.applyFixture(PathFixture(fullfile(here, '..', 'matlab')));
            raw = jsondecode(fileread( ...
                fullfile(here, '..', 'cases', 'three-field.json')));
            if iscell(raw)
                testCase.list = reshape(raw, 1, []);
            else
                testCase.list = num2cell(reshape(raw, 1, []));
            end
        end

    end

    methods (Static)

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

        function testTheListPassesTheCaseListValidation(testCase)
            root = fullfile(fileparts(mfilename('fullpath')), '..', ...
                'upstream', 'openstream');
            testCase.assumeTrue(isfolder(root), 'upstream code is not checked out');
            import matlab.unittest.fixtures.PathFixture
            testCase.applyFixture(PathFixture(root));
            validateCaseList(testCase.list, root);
        end

    end

end
