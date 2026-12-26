classdef FakeComparedSolver < handle
    %FAKECOMPAREDSOLVER A solved solver with two pseudo-time states in filmInit,
    % each with a child base, for the compared paths of exportSolver.

    properties
        STATE = TestData.FakeState.DONE
        filmInit
    end

    methods

        function solver = FakeComparedSolver()
            for k = 1:2
                base = TestData.FakeComparedField(10 * k);
                states(k) = TestData.FakeComparedField(k, base); %#ok<AGROW>
            end
            solver.filmInit = states;
        end

    end

end
