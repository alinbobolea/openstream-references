classdef TwoFluidCaseListTest < matlab.unittest.TestCase
    %TWOFLUIDCASELISTTEST Checks of the case list of the target
    % two-fluid-options (cases/two-fluid-options.json): that the cases are
    % cases of the two-fluid solver with unique names, that the list covers
    % every member of the model switches it sweeps and the two property models,
    % and that the boundary-condition entries are consistent. Where upstream's
    % code is on the path (the tests job checks it out), the list also passes
    % validateCaseList.

    properties
        list
    end

    methods (TestClassSetup)

        function addPathsAndReadList(testCase)
            import matlab.unittest.fixtures.PathFixture
            here = fileparts(mfilename('fullpath'));
            testCase.applyFixture(PathFixture(fullfile(here, '..', 'matlab')));
            raw = jsondecode(fileread( ...
                fullfile(here, '..', 'cases', 'two-fluid-options.json')));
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
                testCase.verifyTrue(startsWith(names(k), "tf_"), char(names(k)));
            end
            testCase.verifyEqual(numel(unique(names)), numel(names));
            testCase.verifyTrue(ismember("tf_baseline", names));
        end

        function testEverySweptMemberIsInTheList(testCase)
            swept = struct( ...
                'MOMENTLIQUID', ["MIXTURE" "SLIP"], ...
                'MOMENTGAS', ["MIXTURE" "SLIP"], ...
                'LOCRELVEL', ["SCALED" "DRIFT" "SIMPLE"], ...
                'INTNU', ["CONSTANT" "RANZMARSHALL"], ...
                'INTTRANSH', "SATURATED", ...
                'DROPDRAG', ["CONSTANT" "STOKES" "DISTORDED"], ...
                'BUBBLEDRAG', ["CONSTANT" "VISCOUS" "DISTORDED"], ...
                'PROPERTIES', "PSYSTEM");
            for field = string(fieldnames(swept))'
                for member = swept.(field)
                    testCase.verifyTrue( ...
                        TwoFluidCaseListTest.hasModelMember(testCase.list, ...
                        char(field), member), char(field + "=" + member));
                end
            end
        end

        function testTheListHasSeveralWallsAndSeveralTimes(testCase)
            walls = 0;
            times = 0;
            for k = 1:numel(testCase.list)
                c = testCase.list{k};
                if isfield(c, 'geometry') && isfield(c.geometry, 'PERIM')
                    walls = max(walls, numel(c.geometry.PERIM));
                end
                if isfield(c, 'boundaryConditions')
                    times = max(times, numel(c.boundaryConditions));
                end
            end
            testCase.verifyGreaterThanOrEqual(walls, 2);
            testCase.verifyGreaterThanOrEqual(times, 2);
        end

        function testEachPropertyPairHasTheSameInputsButTheModel(testCase)
            for tag = ["superheated_vapor" "subcooled_liquid" "long_length"]
                a = TwoFluidCaseListTest.byName(testCase.list, ...
                    "tf_prop_" + tag + "_saturated");
                b = TwoFluidCaseListTest.byName(testCase.list, ...
                    "tf_prop_" + tag + "_psystem");
                testCase.verifyEqual(string(a.model.PROPERTIES), "SATURATED");
                testCase.verifyEqual(string(b.model.PROPERTIES), "PSYSTEM");
                a.model = rmfield(a.model, 'PROPERTIES');
                b.model = rmfield(b.model, 'PROPERTIES');
                a.name = '';
                b.name = '';
                testCase.verifyEqual(a, b, char(tag));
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

        function found = hasModelMember(list, field, member)
            found = false;
            for k = 1:numel(list)
                c = list{k};
                if isfield(c, 'model') && isfield(c.model, field) ...
                        && string(c.model.(field)) == member
                    found = true;
                    return
                end
            end
        end

        function c = byName(list, name)
            c = [];
            for k = 1:numel(list)
                if string(list{k}.name) == name
                    c = list{k};
                    return
                end
            end
            error('TwoFluidCaseListTest:NoCase', 'No case %s', name);
        end

    end

end
