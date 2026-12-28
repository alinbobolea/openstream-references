classdef FourFieldCaseListTest < matlab.unittest.TestCase
    %FOURFIELDCASELISTTEST Checks of the case lists of the targets four-field,
    % four-field-2, the five four-field-tr targets, four-field-wallisthick,
    % four-field-wallisthick-full, four-field-walls-short and the five other
    % four-field-walls targets (one request, split so that each run stays
    % inside the time limit of a job), four-field-settling (two further cases
    % with the settings of a case of the first list, meant to let the velocity
    % searches settle) and four-field-spread: the cases are
    % cases of the four-field
    % solver with unique names, every wall layout keeps the total perimeter of
    % the one-wall channel and power fractions that add up to one, the default
    % drop model is among the cases, every transient case has a changing
    % boundary condition, and the spread case is the baseline case under
    % another name. The case with the vapor friction WALLISTHICK is alone in the
    % fifth list, the fourth holds the same case stopped after three pseudo-time
    % steps, and the third one joins five lists of one transient case each. The second
    % list holds no case with an unheated wall; each of the last five lists
    % holds one such case, and the sixth holds four of them stopped after three
    % pseudo-time steps. Where upstream's code is on the path (the tests job
    % checks it out), the lists also pass validateCaseList.
    %
    % Each check is a function of a list, run on the real list and on the same
    % list with one fault, so that the check is seen to fail.

    properties
        list
        parts
        transients
        settling
        spread
    end

    methods (TestClassSetup)

        function addPathsAndReadList(testCase)
            import matlab.unittest.fixtures.PathFixture
            here = fileparts(mfilename('fullpath'));
            testCase.applyFixture(PathFixture(fullfile(here, '..', 'matlab')));
            alone = ["four-field-tr-tutorial.json" ...
                "four-field-tr-power-step.json" ...
                "four-field-tr-flow-ramp.json" ...
                "four-field-tr-power-step-defaults.json" ...
                "four-field-tr-walls-2-power-step.json"];
            testCase.transients = cell(1, numel(alone));
            for k = 1:numel(alone)
                testCase.transients{k} = FourFieldCaseListTest.read(alone(k));
            end
            files = ["four-field.json" "four-field-2.json" ...
                "four-field-wallisthick.json" ...
                "four-field-wallisthick-full.json" "four-field-walls-short.json" ...
                "four-field-walls-heat-on-2.json" ...
                "four-field-walls-one-adiabatic.json" ...
                "four-field-walls-heat-on-1.json" ...
                "four-field-walls-equilibrium-base.json" ...
                "four-field-walls-posfilm-off.json"];
            testCase.parts = cell(1, numel(files));
            for k = 1:numel(files)
                testCase.parts{k} = FourFieldCaseListTest.read(files(k));
            end
            testCase.parts = [testCase.parts(1:2) ...
                {[testCase.transients{:}]} testCase.parts(3:end)];
            testCase.settling = FourFieldCaseListTest.read('four-field-settling.json');
            testCase.list = [testCase.parts{:} testCase.settling];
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

        function problems = aloneProblems(transients)
            % Each of the transient lists holds one transient case.
            problems = strings(1, 0);
            for k = 1:numel(transients)
                if numel(transients{k}) ~= 1 ...
                        || ~startsWith(string(transients{k}{1}.name), "ffd_tr_")
                    problems(end+1) = "list " + k ...
                        + " is not one transient case"; %#ok<AGROW>
                end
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

        function found = hasUnheatedWall(c)
            % True when a wall gets no power at any level of a boundary
            % condition; the fractions are ordered by wall, then by level.
            found = false;
            if ~isfield(c, 'geometry') || ~isfield(c.geometry, 'PERIM') ...
                    || ~isfield(c, 'boundaryConditions')
                return
            end
            walls = numel(c.geometry.PERIM);
            for e = 1:numel(c.boundaryConditions)
                if iscell(c.boundaryConditions)
                    entry = c.boundaryConditions{e};
                else
                    entry = c.boundaryConditions(e);
                end
                levels = numel(entry.WMESH);
                power = reshape(entry.WPOWER, levels, walls);
                found = found || any(all(power == 0, 1));
            end
        end

        function problems = unheatedProblems(parts)
            % The second list has no case with an unheated wall; the lists 7 to
            % 11 hold one such case each; the sixth holds four of them, stopped
            % after three pseudo-time steps.
            problems = strings(1, 0);
            for k = 1:numel(parts{2})
                if FourFieldCaseListTest.hasUnheatedWall(parts{2}{k})
                    problems(end+1) = string(parts{2}{k}.name) ...
                        + ": an unheated wall in the second list"; %#ok<AGROW>
                end
            end
            full = {};
            for p = 7:numel(parts)
                if numel(parts{p}) ~= 1 ...
                        || ~FourFieldCaseListTest.hasUnheatedWall(parts{p}{1})
                    problems(end+1) = "list " + p ...
                        + " is not one case with an unheated wall"; %#ok<AGROW>
                else
                    full{end+1} = parts{p}{1}; %#ok<AGROW>
                end
            end
            if numel(parts{6}) ~= 4
                problems(end+1) = "not four short cases";
            end
            names = FourFieldCaseListTest.names(full);
            for k = 1:numel(parts{6})
                c = parts{6}{k};
                index = find(names + "_short" == string(c.name), 1);
                if isempty(index) || ~isfield(c, 'options') ...
                        || c.options.SSMAXITER ~= 3 ...
                        || ~isequal(rmfield(c, {'name', 'options'}), ...
                            rmfield(full{index}, 'name'))
                    problems(end+1) = string(c.name) ...
                        + ": not a full case stopped after three steps"; %#ok<AGROW>
                end
            end
        end

        function problems = settlingProblems(settling, list)
            % Two cases, each with the model switches of the case of the list
            % whose name it extends.
            problems = strings(1, 0);
            originals = ["ffd_govan" "ffd_vaporfric_wallis"];
            if numel(settling) ~= numel(originals)
                problems(end+1) = "not two cases";
                return
            end
            for k = 1:numel(originals)
                index = find(FourFieldCaseListTest.names(list) == originals(k), 1);
                if isempty(index) ...
                        || ~startsWith(string(settling{k}.name), originals(k) + "_") ...
                        || ~isequal(settling{k}.model, list{index}.model)
                    problems(end+1) = originals(k) ...
                        + ": not the settings of that case"; %#ok<AGROW>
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

        function testTheSettlingCases(testCase)
            testCase.verifyEmpty(FourFieldCaseListTest.settlingProblems( ...
                testCase.settling, testCase.list));
            broken = testCase.settling;
            broken{2}.model.VAPORFRIC = 'CONSTANT';
            testCase.verifyNotEmpty(FourFieldCaseListTest.settlingProblems( ...
                broken, testCase.list));
        end

        function testEachTransientCaseIsAlone(testCase)
            testCase.verifyEmpty(FourFieldCaseListTest.aloneProblems(testCase.transients));
            broken = testCase.transients;
            broken{1} = [broken{1} broken{2}];
            testCase.verifyNotEmpty(FourFieldCaseListTest.aloneProblems(broken));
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

        function testTheCasesWithAnUnheatedWall(testCase)
            testCase.verifyEmpty(FourFieldCaseListTest.unheatedProblems(testCase.parts));
            broken = testCase.parts;
            broken{2} = [broken{2} broken{7}];
            testCase.verifyNotEmpty(FourFieldCaseListTest.unheatedProblems(broken));
            broken = testCase.parts;
            broken{6}{1}.options.SSMAXITER = 30;
            testCase.verifyNotEmpty(FourFieldCaseListTest.unheatedProblems(broken));
            broken = testCase.parts;
            broken{11} = broken{2}(1);
            testCase.verifyNotEmpty(FourFieldCaseListTest.unheatedProblems(broken));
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
