function calibration = calibrateProfiler()
%CALIBRATEPROFILER Record which source lines MATLAB's profiler reports.
%
%   CALIBRATION = CALIBRATEPROFILER() runs the class Calibration.ProfilerSample
%   under the profiler (runProfiled), with calls that are known to execute some
%   of its lines and not others, and returns a struct with the fields
%
%   - sourceFile:    the path of the class file, relative to the folder matlab;
%   - matlabVersion: the output of version;
%   - sourceLines:   the number of lines of the file;
%   - reportedLines: the line numbers the profiler reported for the file (a
%                    column; empty when the file is not in the profile);
%   - functions:     the names of the profile entries of the file;
%   - entries:       one element for every line of the file that has a tag in
%                    a trailing comment (see Calibration.ProfilerSample):
%                    line, text, expected ('ran', 'never' or 'label'), kind,
%                    and reported (true when the profiler reported the line).
%
%   The result states what the profiler reports for classdef methods, for the
%   statement lines of an if, a switch, a for loop and a try, for the lines of
%   a statement continued with "...", and for signature, import, else, case, otherwise,
%   catch and end lines, so that the lines an upstream file requires of a case
%   are decided from MATLAB's own output.
%
%   The elseif lines are in a second class, Calibration.ProfilerSampleElseif,
%   run in the same way; its record is in the fields elseifSourceFile,
%   elseifSourceLines, elseifReportedLines, elseifFunctions and elseifEntries,
%   which mean what the fields without the prefix mean for the first class.

sourceFile = which('Calibration.ProfilerSample');
if isempty(sourceFile)
    error('References:CalibrationSampleMissing', ...
        'Calibration.ProfilerSample is not on the path');
end
elseifFile = which('Calibration.ProfilerSampleElseif');
if isempty(elseifFile)
    error('References:CalibrationSampleMissing', ...
        'Calibration.ProfilerSampleElseif is not on the path');
end
matlabFolder = fileparts(fileparts(sourceFile));

[~, coverage] = runProfiled(@runSample, matlabFolder);

first = sampleRecord(coverage, "+Calibration/ProfilerSample.m", sourceFile);
second = sampleRecord(coverage, "+Calibration/ProfilerSampleElseif.m", elseifFile);

calibration = struct();
calibration.sourceFile = first.sourceFile;
calibration.matlabVersion = version;
calibration.sourceLines = first.sourceLines;
calibration.reportedLines = first.reportedLines;
calibration.functions = first.functions;
calibration.entries = first.entries;
calibration.elseifSourceFile = second.sourceFile;
calibration.elseifSourceLines = second.sourceLines;
calibration.elseifReportedLines = second.reportedLines;
calibration.elseifFunctions = second.functions;
calibration.elseifEntries = second.entries;

end

function record = sampleRecord(coverage, relative, sourceFile)
% What the profiler reported for one sample file, with its tagged lines.
index = find(strcmp({coverage.file}, char(relative)), 1);
reported = zeros(0, 1);
functions = cell(0, 1);
if ~isempty(index)
    reported = coverage(index).lines;
    functions = coverage(index).functions;
end

lines = readlines(sourceFile);

record = struct('sourceFile', char(relative), 'sourceLines', numel(lines), ...
    'reportedLines', reported, 'functions', {functions}, ...
    'entries', taggedLines(lines, reported));
end

function ok = runSample()
% The calls whose executed lines are known: see the tags in the classes. The value only
% gives runProfiled something to return.
ok = true;
sample = Calibration.ProfilerSample(5);
sample.branches(1);
sample.branches(3);
sample.twoWay(true);
sample.continued();
sample.looped();
sample.guarded();
sample.withLocalCall();
second = Calibration.ProfilerSampleElseif();
second.taken(2);
second.notTaken(3);
second.notReached(1);
end

function entries = taggedLines(lines, reported)
% One element for each line that has a tag in a trailing comment. A line
% whose first non-blank character is % is documentation, not a tagged line.
entries = struct('line', {}, 'text', {}, 'expected', {}, 'kind', {}, 'reported', {});
for k = 1:numel(lines)
    text = char(lines(k));
    if startsWith(strtrim(text), '%')
        continue
    end
    tokens = regexp(text, '\[(ran|never|label):([A-Za-z0-9-]+)\]', 'tokens', 'once');
    if isempty(tokens)
        continue
    end
    entries(end+1) = struct('line', k, 'text', strtrim(text), ... %#ok<AGROW>
        'expected', tokens{1}, 'kind', tokens{2}, ...
        'reported', any(reported == k));
end
end
