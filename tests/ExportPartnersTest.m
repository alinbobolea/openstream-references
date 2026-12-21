classdef ExportPartnersTest < matlab.unittest.TestCase
    %EXPORTPARTNERSTEST The option partners of exportDerived: a method of one
    % phase that takes the other phase is called with the element of the
    % partner root that has the same index, and, without the option, is listed
    % and not called.

    methods (TestClassSetup)

        function addPaths(testCase)
            import matlab.unittest.fixtures.PathFixture
            here = fileparts(mfilename('fullpath'));
            testCase.applyFixture(PathFixture(fullfile(here, '..', 'matlab')));
        end

    end

    methods (Static)

        function derived = exportFake(count, varargin)
            solver = TestData.FakePartnerSolver(count);
            derived = [];
            evalc(['derived = exportDerived(solver, ''includePrefixes'', "TestData.", ' ...
                '''excludedClasses'', "TestData.NoSuchBase", ' ...
                '''objectClasses'', "TestData.FakePhase", varargin{:});']);
        end

    end

    methods (Test)

        function testPartnersGiveTheOtherPhaseOfTheSameIndex(testCase)
            derived = ExportPartnersTest.exportFake(3, ...
                'partners', ["liquidInit" "vaporInit"]);
            for k = 1:3
                liquid = derived.liquidInit(k);
                vapor = derived.vaporInit(k);
                testCase.verifyEqual(liquid.values.WITHVAPOR, 10 * k + k);
                testCase.verifyEqual(vapor.values.WITHLIQUID, k - 10 * k);
                testCase.verifyEqual(liquid.values.OWN, 10 * k);
                testCase.verifyEmpty(liquid.errorId.WITHVAPOR);
                testCase.verifyEmpty(vapor.errorId.WITHLIQUID);
            end
        end

        function testWithoutPartnersTheMethodIsListedAndNotCalled(testCase)
            derived = ExportPartnersTest.exportFake(2);
            list = derived.methods;
            row = list(strcmp({list.name}, 'WITHVAPOR'));
            testCase.verifyFalse(row.exported);
            testCase.verifyEqual(row.reason, 'the method needs the input vapor');
            testCase.verifyFalse(isfield(derived.liquidInit(1).values, 'WITHVAPOR'));
            testCase.verifyTrue(isfield(derived.liquidInit(1).values, 'OWN'));
        end

        function testARootWithoutAPartnerGivesAnErrorIdentifier(testCase)
            % The pair names the roots; a pair that names no root of this solver
            % leaves the call without a partner.
            derived = ExportPartnersTest.exportFake(2, ...
                'partners', ["noSuchRoot" "otherRoot"]);
            testCase.verifyEqual(derived.liquidInit(1).errorId.WITHVAPOR, ...
                'References:NoPartner');
            testCase.verifyEmpty(derived.liquidInit(1).values.WITHVAPOR);
        end

    end

end
