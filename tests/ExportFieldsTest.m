classdef ExportFieldsTest < matlab.unittest.TestCase
    %EXPORTFIELDSTEST The options of exportDerived for fields that take the
    % other field: partnerNames, copyClasses (each call on a fresh copy), flags
    % (one more call for each value of an input after the node index) and
    % perNodeMethods (one more call for each node).
    %
    % The fake classes FakeFilm and FakeDrop are described in their files; the
    % solver has two states in filmInit and dropInit (offsets 100 and 200) and
    % one in film and drop (offset 500).

    methods (TestClassSetup)

        function addPaths(testCase)
            import matlab.unittest.fixtures.PathFixture
            here = fileparts(mfilename('fullpath'));
            testCase.applyFixture(PathFixture(here));
            testCase.applyFixture(PathFixture(fullfile(here, '..', 'matlab')));
        end

    end

    methods (Static)

        function options = fieldOptions()
            % Every option of this test, as name-value arguments.
            options = {'partners', ["filmInit" "dropInit"; "film" "drop"], ...
                'partnerNames', ["film" "drop"], ...
                'copyClasses', ["TestData.FakeFilm" "TestData.FakeDrop"], ...
                'flags', struct('enhanced', [false true], 'opt', [0 1]), ...
                'perNodeMethods', ["MENT" "UEQUILS" "UEQUIL" "MDEP" "BROKEN"]};
        end

        function derived = exportFake(solver, varargin)
            % Output of the summary is not part of what is tested.
            derived = [];
            evalc(['derived = exportDerived(solver, ''includePrefixes'', "TestData.", ' ...
                '''excludedClasses'', "TestData.NoSuchBase", ' ...
                '''objectClasses'', "matlab.mixin.Copyable", varargin{:});']);
        end

        function value = nodes(offset)
            value = offset + (1:3).';
        end

    end

    methods (Test)

        function testPartnersOfOtherNamesGiveTheOtherField(testCase)
            solver = TestData.FakeFieldSolver(2);
            options = ExportFieldsTest.fieldOptions();
            derived = ExportFieldsTest.exportFake(solver, options{:});
            steady = derived.filmInit(2).values;
            testCase.verifyEqual(steady.MTOT, ...
                ExportFieldsTest.nodes(200) + 200 + 10 * (1:3).');
            testCase.verifyEqual(derived.film.values.MTOT, ...
                ExportFieldsTest.nodes(500) + 500 + 10 * (1:3).');
            testCase.verifyEqual(derived.drop.values.FTOT, ...
                derived.film.values.MTOT);
        end

        function testEveryCallSeesTheRecordedState(testCase)
            solver = TestData.FakeFieldSolver(2);
            options = ExportFieldsTest.fieldOptions();
            derived = ExportFieldsTest.exportFake(solver, options{:});
            testCase.verifyEqual(derived.filmInit(1).values.UREAD, ...
                ExportFieldsTest.nodes(100));
            testCase.verifyEqual(derived.filmInit(1).values.UEQUILS, ...
                ExportFieldsTest.nodes(100) + 100 + 3000);
            testCase.verifyEqual(derived.dropInit(1).values.DREAD, ...
                100 + 10 * (1:3).');
            testCase.verifyEqual(solver.filmInit(1).U, ExportFieldsTest.nodes(100));
            testCase.verifyEqual(solver.dropInit(1).D, 100 + 10 * (1:3).');
        end

        function testTheOtherFieldIsAFreshCopyToo(testCase)
            solver = TestData.FakeFieldSolver(1);
            options = ExportFieldsTest.fieldOptions();
            ExportFieldsTest.exportFake(solver, options{:});
            testCase.verifyEqual(solver.filmInit(1).U, ExportFieldsTest.nodes(100));
            testCase.verifyEqual(solver.film.U, ExportFieldsTest.nodes(500));
        end

        function testWithoutCopyClassesTheStateIsChanged(testCase)
            % The control of the two tests above: without the option the
            % calls leave their iterates in the solver's own objects.
            solver = TestData.FakeFieldSolver(1);
            ExportFieldsTest.exportFake(solver, ...
                'partners', ["filmInit" "dropInit"], 'partnerNames', ["film" "drop"]);
            testCase.verifyNotEqual(solver.filmInit(1).U, ...
                ExportFieldsTest.nodes(100));
        end

        function testEachValueOfAFlagIsOneMoreCall(testCase)
            solver = TestData.FakeFieldSolver(1);
            options = ExportFieldsTest.fieldOptions();
            derived = ExportFieldsTest.exportFake(solver, options{:});
            u = ExportFieldsTest.nodes(500);
            d = 500 + 10 * (1:3).';
            drop = derived.drop;
            testCase.verifyEqual(drop.values.MDEP, 2 * d + 3000);
            testCase.verifyEqual(drop.variants.values.MDEP_enhanced_0, d + 3000);
            testCase.verifyEqual(drop.variants.values.MDEP_enhanced_1, 2 * d + 3000);
            testCase.verifyEqual(drop.values.FTOT, u + d);
            testCase.verifyEqual(drop.variants.values.FTOT_opt_0, u + d);
            testCase.verifyEqual(drop.variants.values.FTOT_opt_1, u + d + 10000);
            testCase.verifyEqual(drop.variants.values.UEQUIL_opt_1, ...
                d + 1 + 10000 + 3000);
            testCase.verifyEmpty(drop.variants.errorId.MDEP_enhanced_0);
            testCase.verifyFalse(drop.variants.nodeByNode.MDEP_enhanced_0);
        end

        function testPerNodeCallsAskForOneNodeAtATime(testCase)
            solver = TestData.FakeFieldSolver(1);
            options = ExportFieldsTest.fieldOptions();
            derived = ExportFieldsTest.exportFake(solver, options{:});
            u = ExportFieldsTest.nodes(500);
            d = 500 + 10 * (1:3).';
            film = derived.film;
            testCase.verifyEqual(film.values.MENT, u + 3000);
            testCase.verifyEqual(film.perNode.values.MENT, u + 1000);
            testCase.verifyEqual(film.perNode.values.UEQUILS, u + 100 + 1000);
            drop = derived.drop;
            testCase.verifyEqual(drop.perNode.values.MDEP_enhanced_0, d + 1000);
            testCase.verifyEqual(drop.perNode.values.MDEP_enhanced_1, 2 * d + 1000);
            testCase.verifyEqual(drop.perNode.values.UEQUIL_opt_0, d + 1 + 1000);
            testCase.verifyEqual(drop.perNode.values.UEQUIL_opt_1, ...
                d + 1 + 10000 + 1000);
            testCase.verifyFalse(isfield(drop.perNode.values, 'MDEP'));
            testCase.verifyFalse(isfield(drop.perNode.values, 'FTOT'));
            testCase.verifyEmpty(film.perNode.errorId.MENT);
        end

        function testAFailingPerNodeCallIsRecorded(testCase)
            solver = TestData.FakeFieldSolver(1);
            options = ExportFieldsTest.fieldOptions();
            derived = ExportFieldsTest.exportFake(solver, options{:});
            testCase.verifyEqual(derived.film.perNode.errorId.BROKEN, 'Fake:broken');
            testCase.verifyEmpty(derived.film.perNode.values.BROKEN);
        end

        function testTheMethodsWithFlagsAreListedAsExported(testCase)
            solver = TestData.FakeFieldSolver(1);
            options = ExportFieldsTest.fieldOptions();
            derived = ExportFieldsTest.exportFake(solver, options{:});
            list = derived.methods;
            row = list(strcmp({list.name}, 'MDEP'));
            testCase.verifyTrue(row.exported);
            testCase.verifyEqual(row.inputNames, {'zIdx', 'enhanced'});
            row = list(strcmp({list.name}, 'FTOT'));
            testCase.verifyTrue(row.exported);
            testCase.verifyEqual(row.inputNames, {'film', 'zIdx', 'opt'});
        end

        function testWithoutTheNewOptionsNothingIsAdded(testCase)
            solver = TestData.FakeFieldSolver(1);
            derived = ExportFieldsTest.exportFake(solver);
            testCase.verifyFalse(isfield(derived.drop, 'variants'));
            testCase.verifyFalse(isfield(derived.drop, 'perNode'));
            testCase.verifyFalse(isfield(derived.drop.values, 'MDEP'));
            testCase.verifyFalse(isfield(derived.drop.values, 'FTOT'));
            list = derived.methods;
            row = list(strcmp({list.name}, 'MDEP'));
            testCase.verifyEqual(row.reason, ...
                'the method needs the input zIdx, enhanced');
        end

        function testTheThreeFieldOptionsAreTheOnesTheExportTakes(testCase)
            options = threeFieldDerivedOptions();
            names = string(options(1:2:end));
            testCase.verifyEqual(sort(names), sort(["partners" "partnerNames" ...
                "copyClasses" "flags" "perNodeMethods"]));
            given = struct(options{:});
            testCase.verifyEqual(given.partners, ...
                ["filmInit" "dropInit"; "film" "drop"]);
            testCase.verifyEqual(given.partnerNames, ["film" "drop"]);
            testCase.verifyEqual(given.perNodeMethods, ...
                ["MENT" "UEQUILS" "UEQUIL" "MDEP"]);
            testCase.verifyEqual(given.flags.enhanced, [false true]);
            testCase.verifyEqual(given.flags.opt, [0 1]);
        end

        function testTheThreeFieldOptionsReachTheUpstreamMethods(testCase)
            % The upstream classes, without a solve: which methods the export
            % would call. Every call fails on the empty fields; that is not
            % what is tested.
            root = fullfile(fileparts(mfilename('fullpath')), '..', ...
                'upstream', 'openstream');
            testCase.assumeTrue(isfolder(fullfile(root, '+Solvers')), ...
                'upstream code is not checked out');
            import matlab.unittest.fixtures.PathFixture
            testCase.applyFixture(PathFixture(root));
            solver = TestData.FakeFieldSolver();
            solver.filmInit = Solvers.ThreeField.Film();
            solver.dropInit = Solvers.ThreeField.Drop();
            solver.film = Solvers.ThreeField.Film();
            solver.drop = Solvers.ThreeField.Drop();
            options = threeFieldDerivedOptions();
            derived = [];
            evalc('derived = exportDerived(solver, options{:});');
            list = derived.methods;
            exported = string({list([list.exported]).class}) + "." + ...
                string({list([list.exported]).name});
            for name = ["Film.MTOT" "Film.FDEP" "Film.FTOT" "Film.UEQUIL" ...
                    "Film.UEQUILS" "Film.MENT" "Drop.FENT" "Drop.FTOT" ...
                    "Drop.UALGEBR" "Drop.UEQUIL" "Drop.MDEP"]
                testCase.verifyTrue( ...
                    ismember("Solvers.ThreeField." + name, exported), char(name));
            end
            testCase.verifyFalse(ismember("Solvers.ThreeField.Film.YPLUS2THICK", exported));
            testCase.verifyFalse(any(endsWith(exported, "." + ...
                ["ENTNUM" "OKAWAMENT" "OKAWACOEFS"])));
            testCase.verifyTrue(isfield(derived.drop.variants.values, 'FTOT_opt_1'));
            testCase.verifyTrue(isfield(derived.drop.variants.values, 'MDEP_enhanced_0'));
            testCase.verifyTrue(isfield(derived.film.perNode.values, 'MENT'));
        end

    end

end
