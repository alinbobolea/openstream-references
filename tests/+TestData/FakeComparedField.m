classdef FakeComparedField < handle
    %FAKECOMPAREDFIELD A field with W, U and H, and optionally a child base.

    properties
        W
        U
        H
        base
    end

    methods

        function field = FakeComparedField(value, base)
            if nargin == 0
                return
            end
            field.W = value;
            field.U = value;
            field.H = value;
            if nargin > 1
                field.base = base;
            end
        end

    end

end
