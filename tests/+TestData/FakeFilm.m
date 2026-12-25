classdef FakeFilm < matlab.mixin.Copyable
    %FAKEFILM Stands for a film field in the tests of the export of fields that
    % change in a call: UEQUILS leaves its iterate in U, as upstream's velocity
    % searches do, and MTOT takes the other field, like Film.MTOT(drop).
    %
    % NZ = 3 nodes, U = OFFSET + node index. The values of MENT and UEQUILS
    % depend on the number of nodes asked for, so that a call for one node
    % differs from the call for all of them.

    properties
        NZ = 3
        U = [1; 2; 3]
    end

    methods

        function film = FakeFilm(offset)
            if nargin > 0
                film.U = offset + (1:3).';
            end
        end

        function v = UREAD(film, zIdx)
            if nargin < 2, zIdx = (1:film.NZ).'; end
            v = film.U(zIdx);
        end

        function v = MENT(film, zIdx)
            if nargin < 2, zIdx = (1:film.NZ).'; end
            v = film.U(zIdx) + 1000 * numel(zIdx);
        end

        function v = UEQUILS(film, zIdx)
            if nargin < 2, zIdx = (1:film.NZ).'; end
            film.U(zIdx) = film.U(zIdx) + 100;
            v = film.U(zIdx) + 1000 * numel(zIdx);
        end

        function v = MTOT(film, drop, zIdx)
            if nargin < 3, zIdx = (1:film.NZ).'; end
            v = film.U(zIdx) + drop.D(zIdx);
        end

        function v = BROKEN(film, zIdx) %#ok<STOUT,INUSD>
            error('Fake:broken', 'this method always fails');
        end

    end

end
