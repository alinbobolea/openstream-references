classdef TwoFluidWallCaseListTest < matlab.unittest.TestCase
    %TWOFLUIDWALLCASELISTTEST Checks of the case list of the target
    % two-fluid-walls (cases/two-fluid-walls.json): that the cases are cases
    % of the two-fluid solver with unique names, that every layout keeps the
    % total perimeter of the one-wall channel, that the power fractions of
    % each entry add up to one, that every case with several equal walls has
    % the one-wall case of the same models next to it, and that the list
    % covers the four momentum combinations without full momentum and the
    % full-momentum controls. Where upstream's code is on the path (the
    % tests job checks it out), the list also passes validateCaseList.

    properties
        list
    end

    methods (TestClassSetup)

        function addPathsAndReadList(testCase)
            import matlab.unittest.fixtures.PathFixture
            here = fileparts(mfilename('fullpath'));
            testCase.applyFixture(PathFixture(fullfile(here, '..', 'matlab')));
            raw = jsondecode(fileread( ...
                fullfile(here, '..', 'cases', 'two-fluid-walls.json')));
            if iscell(raw)
                testCase.list = reshape(raw, 1, []);
            else
                testCase.list = num2cell(reshape(raw, 1, []));
            end
        end

    end

    methods (Test)

        function testNamesAreUniqueAndTheSolverIsTheTwoFluidOne(testCase)
            names = strings(1, numel(testCase.list));
            for k = 1:numel(testCase.list)
                c = testCase.list{k};
                names(k) = string(c.name);
                testCase.verifyEqual(string(c.solver), ...
                    "Solvers.TwoFluid.TwoFluidSolver", char(names(k)));
                testCase.verifyTrue(startsWith(names(k), "tfw_"), char(names(k)));
            end
            testCase.verifyEqual(numel(unique(names)), numel(names));
        end

        function testEveryLayoutKeepsTheTotalPerimeterAndThePowerFractions(testCase)
            for k = 1:numel(testCase.list)
                c = testCase.list{k};
                name = char(c.name);
                perim = 0.0276;
                if isfield(c, 'geometry') && isfield(c.geometry, 'PERIM')
                    perim = c.geometry.PERIM(:)';
                end
                testCase.verifyEqual(sum(perim), 0.0276, 'AbsTol', 1e-12, name);
                for e = 1:numel(c.boundaryConditions)
                    entry = c.boundaryConditions(e);
                    if iscell(c.boundaryConditions), entry = c.boundaryConditions{e}; end
                    testCase.verifyEqual(numel(entry.WPOWER), ...
                        numel(entry.WMESH) * numel(perim), name);
                    testCase.verifyEqual(sum(entry.WPOWER), 1, 'AbsTol', 1e-12, name);
                end
            end
        end

        function testEveryEqualWallCaseHasItsOneWallCase(testCase)
            names = strings(1, numel(testCase.list));
            for k = 1:numel(testCase.list)
                names(k) = string(testCase.list{k}.name);
            end
            for name = names(~cellfun(@isempty, regexp(cellstr(names), '_w\d+eq$', 'once')))
                one = regexprep(name, "_w\d+eq$", "_w1");
                if ~startsWith(name, "tfw_full_")
                    testCase.verifyTrue(ismember(one, names), char(name));
                end
            end
        end

        function testTheFourMomentumCombinationsAreCoveredWithoutFullMomentum(testCase)
            for combo = ["mm" "ss" "ms" "sm"]
                for layout = ["w1" "w2eq" "w3eq" "w4eq"]
                    c = TwoFluidWallCaseListTest.byName(testCase.list, ...
                        "tfw_" + combo + "_" + layout);
                    testCase.verifyNotEqual(string(c.model.MOMENTLIQUID), "FULL");
                    testCase.verifyNotEqual(string(c.model.MOMENTGAS), "FULL");
                end
            end
        end

        function testTheFullMomentumControlsAreInTheList(testCase)
            for tag = ["ff" "fs" "sf" "fm" "mf"]
                for layout = ["w1" "w2eq"]
                    c = TwoFluidWallCaseListTest.byName(testCase.list, ...
                        "tfw_full_" + tag + "_" + layout);
                    testCase.verifyTrue( ...
                        string(c.model.MOMENTLIQUID) == "FULL" ...
                        || string(c.model.MOMENTGAS) == "FULL");
                end
            end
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

    methods (Static)

        function c = byName(list, name)
            c = [];
            for k = 1:numel(list)
                if string(list{k}.name) == name
                    c = list{k};
                    return
                end
            end
            error('TwoFluidWallCaseListTest:NoCase', 'No case %s', name);
        end

    end

end
