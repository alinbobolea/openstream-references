classdef FakeFieldSolver < handle
    %FAKEFIELDSOLVER A solver with the four roots of the three-field solver:
    % filmInit and dropInit (the steady iteration states) and film and drop (the
    % time steps), element k of a film root belonging with element k of the drop
    % root. FakeFieldSolver(COUNT) fills them with fake fields; without an
    % argument they are empty, for a test that puts its own objects in.

    properties
        filmInit
        dropInit
        film
        drop
    end

    methods

        function solver = FakeFieldSolver(count)
            if nargin == 0
                return
            end
            for k = 1:count
                films(k) = TestData.FakeFilm(100 * k); %#ok<AGROW>
                drops(k) = TestData.FakeDrop(100 * k); %#ok<AGROW>
            end
            solver.filmInit = films;
            solver.dropInit = drops;
            solver.film = TestData.FakeFilm(500);
            solver.drop = TestData.FakeDrop(500);
        end

    end

end
