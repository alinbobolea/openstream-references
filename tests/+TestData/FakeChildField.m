classdef FakeChildField < matlab.mixin.Copyable
    %FAKECHILDFIELD Stands for the base film of the four-field solver. SEARCH
    % leaves its iterate in U, as a velocity search does, and returns what its
    % parent then reads; MTOT takes the drop.

    properties
        NZ = 3
        U = [1; 2; 3]
        film
    end

    methods

        function child = FakeChildField(offset)
            if nargin > 0
                child.U = offset + (1:3).';
            end
        end

        function v = SEARCH(child, zIdx)
            if nargin < 2, zIdx = (1:child.NZ).'; end
            child.U(zIdx) = child.U(zIdx) + 100;
            v = child.film.base.U(zIdx);
        end

        function v = MTOT(child, drop, zIdx)
            if nargin < 3, zIdx = (1:child.NZ).'; end
            v = child.U(zIdx) + drop.D(zIdx);
        end

    end

end
