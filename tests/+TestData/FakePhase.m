classdef FakePhase < handle
    %FAKEPHASE A phase with one number and methods that take the other phase,
    % like Liquid.INTAREA(liquid, vapor) and Vapor.XTR_SUB(vapor, liquid).

    properties
        X = 0
    end

    methods

        function phase = FakePhase(x)
            if nargin > 0
                phase.X = x;
            end
        end

        function value = OWN(phase)
            value = phase.X;
        end

        function value = WITHVAPOR(phase, vapor)
            value = phase.X + vapor.X;
        end

        function value = WITHLIQUID(phase, liquid)
            value = phase.X - liquid.X;
        end

    end

end
