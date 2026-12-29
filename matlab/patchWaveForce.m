function patchWaveForce(solveFile)
%PATCHWAVEFORCE Add the calls of waveForceLog to a copy of the four-field solve.m.
%
%   PATCHWAVEFORCE(SOLVEFILE) writes three lines into SOLVEFILE: one at the
%   start of a point iteration, one after the wave force is computed and one
%   after the wave velocity is set. Each runs in the time steps only, at the
%   first five nodes. No other line changes. Each of the three places must be
%   found exactly once.

arguments
    solveFile (1,1) string
end

guard = 'if ~solveINIT && zIdx <= 5, ';
position = '[tIdx zIdx itr], wave(tIdx), base(tIdx), drop(tIdx), mix(tIdx)';
text = fileread(solveFile);
text = insertAfterLine(text, 'for itr = 1:options.MAXITER', ...
    [guard 'waveForceLog(''start'', ' position '); end']);
text = insertAfterLine(text, 'Fwtot = wave(tIdx).FTOT(drop(tIdx),zIdx);', ...
    [guard 'waveForceLog(''force'', ' position ...
    ', [Uwups(1) Uwiter(1) Uwold(1) thick(1) Fwtot(1) DZ DT RHOF]); end']);
text = insertAfterLine(text, ...
    'wave(tIdx).U(zIdx,:) = mix(tIdx).AFDISTR(mix(tIdx).liquid.U(zIdx),wave(tIdx).U(zIdx,:),zIdx);', ...
    [guard 'waveForceLog(''velocity'', ' position '); end']);

fid = fopen(solveFile, 'w', 'n', 'UTF-8');
closeFile = onCleanup(@() fclose(fid));
fprintf(fid, '%s', text);

end

function text = insertAfterLine(text, anchor, added)
found = strfind(text, anchor);
if ~isscalar(found)
    error('References:PatchAnchor', 'Found %d times, not once: %s', ...
        numel(found), anchor);
end
lineEnd = found - 1 + find(text(found:end) == newline, 1);
text = [text(1:lineEnd) added newline text(lineEnd+1:end)];
end
