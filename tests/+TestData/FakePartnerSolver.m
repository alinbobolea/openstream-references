classdef FakePartnerSolver < handle
    %FAKEPARTNERSOLVER A solver with two roots of phases of the same length, like
    % the two-fluid solver's liquidInit and vaporInit: element k of one belongs
    % with element k of the other.

    properties
        liquidInit
        vaporInit
    end

    methods

        function solver = FakePartnerSolver(count)
            for k = 1:count
                liquids(k) = TestData.FakePhase(10 * k); %#ok<AGROW>
                vapors(k) = TestData.FakePhase(k); %#ok<AGROW>
            end
            solver.liquidInit = liquids;
            solver.vaporInit = vapors;
        end

    end

end
