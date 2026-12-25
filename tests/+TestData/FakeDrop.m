classdef FakeDrop < matlab.mixin.Copyable
    %FAKEDROP Stands for a drop field in the tests of the export of fields that
    % change in a call. MDEP, FTOT and UEQUIL have an input after the node
    % index, like the upstream methods with 'enhanced' and 'opt'; FTOT and
    % UEQUIL take the other field; UEQUIL leaves its iterate in D; SPOIL
    % changes the other field.
    %
    % NZ = 3 nodes, D = OFFSET + 10 * node index. The values of MDEP and
    % UEQUIL depend on the number of nodes asked for.

    properties
        NZ = 3
        D = [10; 20; 30]
    end

    methods

        function drop = FakeDrop(offset)
            if nargin > 0
                drop.D = offset + 10 * (1:3).';
            end
        end

        function v = DREAD(drop, zIdx)
            if nargin < 2, zIdx = (1:drop.NZ).'; end
            v = drop.D(zIdx);
        end

        function v = MDEP(drop, zIdx, enhanced)
            if nargin < 2, zIdx = (1:drop.NZ).'; end
            if nargin < 3, enhanced = true; end
            v = drop.D(zIdx) .* (1 + enhanced) + 1000 * numel(zIdx);
        end

        function v = FTOT(drop, film, zIdx, opt)
            if nargin < 3, zIdx = (1:drop.NZ).'; end
            if nargin < 4, opt = 0; end
            v = film.U(zIdx) + drop.D(zIdx) + 10000 * opt;
        end

        function v = UEQUIL(drop, film, zIdx, opt) %#ok<INUSL>
            if nargin < 3, zIdx = (1:drop.NZ).'; end
            if nargin < 4, opt = 0; end
            drop.D(zIdx) = drop.D(zIdx) + 1;
            v = drop.D(zIdx) + 10000 * opt + 1000 * numel(zIdx);
        end

        function v = SPOIL(drop, film, zIdx)
            if nargin < 3, zIdx = (1:drop.NZ).'; end
            film.U(zIdx) = 0;
            v = drop.D(zIdx);
        end

    end

end
