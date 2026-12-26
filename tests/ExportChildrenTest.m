classdef ExportChildrenTest < matlab.unittest.TestCase
    %EXPORTCHILDRENTEST The option childrenOfFields of exportDerived, the
    % options of the four-field export and the extra compared paths of
    % exportSolver.
    %
    % The fake classes FakeParentField and FakeChildField are described in
    % their files; the solver has one state in film and one in drop.

    methods (TestClassSetup)

        function addPaths(testCase)
            import matlab.unittest.fixtures.PathFixture
            here = fileparts(mfilename('fullpath'));
            testCase.applyFixture(PathFixture(here));
            testCase.applyFixture(PathFixture(fullfile(here, '..', 'matlab')));
        end

    end

    methods (Static)

        function solver = fakeSolver()
            solver = TestData.FakeFieldSolver();
            solver.film = TestData.FakeParentField(500);
            solver.drop = TestData.FakeDrop(500);
        end

        function derived = exportFake(solver, childrenOfFields)
            derived = [];
            evalc(['derived = exportDerived(solver, ''includePrefixes'', "TestData.", ' ...
                '''excludedClasses'', "TestData.NoSuchBase", ' ...
                '''objectClasses'', "matlab.mixin.Copyable", ' ...
                '''partners'', ["film" "drop"], ''partnerNames'', ["film" "drop"], ' ...
                '''copyClasses'', ["TestData.FakeParentField" "TestData.FakeChildField" ' ...
                '"TestData.FakeDrop"], ''childrenOfFields'', childrenOfFields);']);
        end

        function value = nodes(offset)
            value = offset + (1:3).';
        end

        function ok = fourFieldComesFirst(text)
            four = strfind(text, 'elseif fourField');
            three = strfind(text, 'elseif threeFieldExports');
            ok = isscalar(four) && isscalar(three) && four < three;
        end

    end

    methods (Test)

        function testAChildSeesItsOwnChangesThroughItsParent(testCase)
            solver = ExportChildrenTest.fakeSolver();
            derived = ExportChildrenTest.exportFake(solver, true);
            child = derived.film.children.base;
            testCase.verifyEqual(child.values.SEARCH, ExportChildrenTest.nodes(600));
            testCase.verifyEqual(solver.film.base.U, ExportChildrenTest.nodes(500));
        end

        function testACopyOfTheChildAloneReadsTheOldParent(testCase)
            % The control of the test above: without the option the child is
            % copied on its own, and its parent reads the unchanged child.
            solver = ExportChildrenTest.fakeSolver();
            derived = ExportChildrenTest.exportFake(solver, false);
            child = derived.film.children.base;
            testCase.verifyEqual(child.values.SEARCH, ExportChildrenTest.nodes(500));
            testCase.verifyEqual(solver.film.base.U, ExportChildrenTest.nodes(500));
        end

        function testAChildIsGivenTheOtherFieldOfItsState(testCase)
            solver = ExportChildrenTest.fakeSolver();
            derived = ExportChildrenTest.exportFake(solver, true);
            child = derived.film.children.base;
            testCase.verifyEqual(child.values.MTOT, ...
                ExportChildrenTest.nodes(500) + 500 + 10 * (1:3).');
            without = ExportChildrenTest.exportFake(solver, false);
            testCase.verifyEqual(without.film.children.base.errorId.MTOT, ...
                'References:NoPartner');
        end

        function testTheFourFieldOptionsAreTheThreeFieldOnesAndTheChildren(testCase)
            options = fourFieldDerivedOptions();
            three = threeFieldDerivedOptions();
            testCase.verifyEqual(options(1:numel(three)), three);
            testCase.verifyEqual(options(numel(three)+1:end), ...
                {'childrenOfFields', true});
        end

        function testExtraPathsAreCompared(testCase)
            solver = TestData.FakeComparedSolver();
            result = exportSolver(solver, struct('name', 'x'), ...
                extraPaths = ["filmInit" "filmInit.base"]);
            testCase.verifyEqual(result.compared.filmInit(2).W, 2);
            testCase.verifyEqual(result.compared.filmInit_base(2).U, 20);
            without = exportSolver(solver, struct('name', 'x'));
            testCase.verifyFalse(isfield(without.compared, 'filmInit'));
        end

        function testRunCasesAsksForTheFourFieldSolverFirst(testCase)
            % The four-field solver is a three-field solver: its branch must
            % come first. A check of the text of runCases, which the unit
            % tests cannot run.
            here = fileparts(mfilename('fullpath'));
            text = fileread(fullfile(here, '..', 'matlab', 'runCases.m'));
            testCase.verifyTrue(ExportChildrenTest.fourFieldComesFirst(text));
            swapped = strrep(text, 'elseif fourField', 'elseif never');
            testCase.verifyFalse(ExportChildrenTest.fourFieldComesFirst(swapped));
        end

    end

end
