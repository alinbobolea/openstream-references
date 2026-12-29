classdef WaveForceDiagnosticTest < matlab.unittest.TestCase
    %WAVEFORCEDIAGNOSTICTEST Checks of the parts of the target
    % four-field-wave-diagnostic that need no solve: that patchWaveForce adds
    % three lines to a copy of upstream's four-field solve.m and changes no
    % other, that the patched file parses, that a missing place is an error,
    % and the line waveForceLog writes at the start of an iteration.

    properties
        folder
        original
    end

    methods (TestClassSetup)

        function addPaths(testCase)
            import matlab.unittest.fixtures.PathFixture
            here = fileparts(mfilename('fullpath'));
            testCase.applyFixture(PathFixture(fullfile(here, '..', 'matlab')));
            testCase.original = fullfile(here, '..', 'upstream', 'openstream', ...
                '+Solvers', '+FourField', '@FourFieldSolver', 'solve.m');
            testCase.assertTrue(isfile(testCase.original));
        end

    end

    methods (TestMethodSetup)

        function temporaryFolder(testCase)
            import matlab.unittest.fixtures.TemporaryFolderFixture
            fixture = testCase.applyFixture(TemporaryFolderFixture);
            testCase.folder = fixture.Folder;
        end

    end

    methods (Test)

        function testThreeLinesAreAddedAndNoOtherChanges(testCase)
            copy = fullfile(testCase.folder, 'solve.m');
            copyfile(testCase.original, copy);
            patchWaveForce(copy);
            lines = splitlines(string(fileread(copy)));
            added = contains(lines, "waveForceLog");
            testCase.verifyEqual(nnz(added), 3);
            testCase.verifyEqual(lines(~added), ...
                splitlines(string(fileread(testCase.original))));
            tree = mtree(copy, '-file');
            testCase.verifyEqual(count(mtfind(tree, 'Kind', 'ERR')), 0);
        end

        function testAMissingPlaceIsAnError(testCase)
            other = fullfile(testCase.folder, 'other.m');
            fid = fopen(other, 'w');
            fprintf(fid, 'x = 1;\n');
            fclose(fid);
            testCase.verifyError(@() patchWaveForce(other), ...
                'References:PatchAnchor');
        end

        function testTheLineOfAStartHoldsTheValuesOfTheNode(testCase)
            logFile = fullfile(testCase.folder, 'log.txt');
            setappdata(0, 'waveForceLogFile', logFile);
            testCase.addTeardown(@() rmappdata(0, 'waveForceLogFile'));
            wave = struct('U', [1; 2], 'W', [3; 4], 'FREQUENCY', [5; 6]);
            wave.film.base.U = [7; 8 + 1i];
            waveForceLog('start', [4 2 9], wave, [], []);
            testCase.verifyEqual(strtrim(string(fileread(logFile))), ...
                "start step=4 node=2 iteration=9 U=2 W=4 FREQUENCY=6 baseU=8+1i");
        end

    end

end
