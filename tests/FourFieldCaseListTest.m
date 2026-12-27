classdef FourFieldCaseListTest < matlab.unittest.TestCase
    %FOURFIELDCASELISTTEST Checks of the case lists of the targets four-field,
    % four-field-2, four-field-3, four-field-wallisthick and
    % four-field-wallisthick-full (one request, split so that each run stays
    % inside the time limit of a job) and four-field-spread: the cases are
    % cases of the four-field
    % solver with unique names, every wall layout keeps the total perimeter of
    % the one-wall channel and power fractions that add up to one, the default
    % drop model is among the cases, every transient case has a changing
    % boundary condition, and the spread case is the baseline case under
    % another name. The case with the vapor friction WALLISTHICK is alone in the
    % fifth list, the fourth holds the same case stopped after three pseudo-time
    % steps, and the transient cases are together in the third one. Where
    % upstream's code is on the path (the tests job checks it out), the lists
    % also pass validateCaseList.
    %
    % Each check is a function of a list, run on the real list and on the same
    % list with one fault, so that the check is seen to fail.

    properties
        list
        parts
        spread
    end

    methods (TestClassSetup)

        function addPathsAndReadList(testCase)
            import matlab.unittest.fixtures.PathFixture
            here = fileparts(mfilename('fullpath'));
            testCase.applyFixture(PathFixture(fullfile(here, '..', 'matlab')));
            files = ["four-field.json" "four-field-2.json" ...
                "four-field-3.json" "four-field-wallisthick.json" ...
                "four-field-wallisthick-full.json"];
            testCase.parts = cell(1, numel(files));
            for k = 1:numel(files)
                testCase.parts{k} = FourFieldCaseListTest.read(files(k));
            end
            testCase.list = [testCase.parts{:}];
            testCase.spread = FourFieldCaseListTest.read('four-field-spread.json');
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

        function names = names(list)
            names = strings(1, numel(list));
            for k = 1:numel(list)
                names(k) = string(list{k}.name);
            end
        end

        function problems = nameProblems(list)
            problems = strings(1, 0);
            names = FourFieldCaseListTest.names(list);
            if numel(unique(names)) ~= numel(names)
                problems(end+1) = "two cases have one name";
            end
            for k = 1:numel(list)
                if ~startsWith(names(k), "ffd_")
                    problems(end+1) = names(k) + ": no prefix ffd_"; %#ok<AGROW>
                end
                if string(list{k}.solver) ~= "Solvers.FourField.FourFieldSolver"
                    problems(end+1) = names(k) + ": not the four-field solver"; %#ok<AGROW>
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

        function problems = defaultDropProblems(list)
            problems = strings(1, 0);
            index = find(FourFieldCaseListTest.names(list) == "ffd_drop_slip", 1);
            if isempty(index)
                problems(end+1) = "no case ffd_drop_slip";
            elseif ~isfield(list{index}, 'model') ...
                    || string(list{index}.model.MOMENTDROP) ~= "SLIP"
                problems(end+1) = "ffd_drop_slip does not set SLIP";
            end
        end

        function problems = transientProblems(list)
            % A case ffd_tr_* reads a transient file, or has a boundary
            % condition that changes in time.
            problems = strings(1, 0);
            names = FourFieldCaseListTest.names(list);
            count = 0;
            for k = 1:numel(list)
                c = list{k};
                if ~startsWith(names(k), "ffd_tr_")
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

        function problems = splitProblems(parts)
            % The fifth list is the WALLISTHICK case alone, the fourth is that
            % case stopped after three steps, and the third one holds the
            % transient cases and no other.
            problems = strings(1, 0);
            short = "ffd_vaporfric_wallisthick_short";
            full = "ffd_vaporfric_wallisthick";
            if numel(parts{4}) ~= 1 || numel(parts{5}) ~= 1 ...
                    || FourFieldCaseListTest.names(parts{4}) ~= short ...
                    || FourFieldCaseListTest.names(parts{5}) ~= full
                problems(end+1) = "the last two lists are not the WALLISTHICK cases";
            elseif ~isfield(parts{4}{1}, 'options') ...
                    || parts{4}{1}.options.SSMAXITER ~= 3 ...
                    || ~isequal(rmfield(parts{4}{1}, {'name', 'options'}), ...
                        rmfield(parts{5}{1}, 'name'))
                problems(end+1) = "the short case is not the full one stopped after three steps";
            end
            for p = 1:numel(parts)
                names = FourFieldCaseListTest.names(parts{p});
                transient = startsWith(names, "ffd_tr_");
                if p == 3 && ~all(transient)
                    problems(end+1) = "a steady case in the transient list"; %#ok<AGROW>
                elseif p ~= 3 && any(transient)
                    problems(end+1) = "a transient case outside its list"; %#ok<AGROW>
                end
            end
        end

        function problems = spreadProblems(spread, list)
            % One case, the baseline case of the list under another name.
            problems = strings(1, 0);
            if numel(spread) ~= 1
                problems(end+1) = "not one case";
                return
            end
            index = find(FourFieldCaseListTest.names(list) == "ffd_baseline", 1);
            if isempty(index)
                problems(end+1) = "no case ffd_baseline";
            elseif ~isequal(rmfield(spread{1}, 'name'), rmfield(list{index}, 'name'))
                problems(end+1) = "not the inputs of ffd_baseline";
            end
        end

    end

    methods (Test)

        function testNamesAndSolver(testCase)
            testCase.verifyEmpty(FourFieldCaseListTest.nameProblems(testCase.list));
            testCase.verifyEmpty(FourFieldCaseListTest.nameProblems(testCase.spread));
            broken = testCase.list;
            broken{2}.name = broken{1}.name;
            testCase.verifyNotEmpty(FourFieldCaseListTest.nameProblems(broken));
        end

        function testWallLayouts(testCase)
            testCase.verifyEmpty(FourFieldCaseListTest.wallProblems(testCase.list));
            broken = testCase.list;
            broken{1}.geometry = struct('PERIM', [0.01 0.01]);
            testCase.verifyNotEmpty(FourFieldCaseListTest.wallProblems(broken));
        end

        function testTheDefaultDropModelIsACase(testCase)
            testCase.verifyEmpty(FourFieldCaseListTest.defaultDropProblems(testCase.list));
            broken = testCase.list;
            index = find(FourFieldCaseListTest.names(broken) == "ffd_drop_slip", 1);
            broken{index}.model.MOMENTDROP = 'FULL';
            testCase.verifyNotEmpty(FourFieldCaseListTest.defaultDropProblems(broken));
        end

        function testTheTransientCasesChangeInTime(testCase)
            testCase.verifyEmpty(FourFieldCaseListTest.transientProblems(testCase.list));
            broken = testCase.list;
            index = find(FourFieldCaseListTest.names(broken) == "ffd_tr_power_step", 1);
            broken{index} = rmfield(broken{index}, 'boundaryConditions');
            testCase.verifyNotEmpty(FourFieldCaseListTest.transientProblems(broken));
        end

        function testTheSplitOfTheRequest(testCase)
            testCase.verifyEmpty(FourFieldCaseListTest.splitProblems(testCase.parts));
            broken = testCase.parts;
            broken{2} = [broken{2} broken{3}(1)];
            testCase.verifyNotEmpty(FourFieldCaseListTest.splitProblems(broken));
            broken = testCase.parts;
            broken{4}{1}.options.SSMAXITER = 30;
            testCase.verifyNotEmpty(FourFieldCaseListTest.splitProblems(broken));
        end

        function testTheSpreadCaseIsTheBaseline(testCase)
            testCase.verifyEmpty(FourFieldCaseListTest.spreadProblems( ...
                testCase.spread, testCase.list));
            broken = testCase.spread;
            broken{1}.bcFile = 'other.inp';
            testCase.verifyNotEmpty(FourFieldCaseListTest.spreadProblems( ...
                broken, testCase.list));
        end

        function testTheListsPassTheCaseListValidation(testCase)
            root = fullfile(fileparts(mfilename('fullpath')), '..', ...
                'upstream', 'openstream');
            testCase.assumeTrue(isfolder(root), 'upstream code is not checked out');
            import matlab.unittest.fixtures.PathFixture
            testCase.applyFixture(PathFixture(root));
            validateCaseList(testCase.list, root);
            validateCaseList(testCase.spread, root);
        end

    end

end
