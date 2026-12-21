function runFluidDiagnostic(listFile, manifestFile, openstreamRoot, outputDir)
%RUNFLUIDDIAGNOSTIC Record how the fluid properties are computed in this process.
%
%   RUNFLUIDDIAGNOSTIC(LISTFILE, MANIFESTFILE, OPENSTREAMROOT, OUTPUTDIR)
%   reads the names in LISTFILE (a JSON array of case names), takes those
%   cases of the semantics fixture MANIFESTFILE (each a fluidmethods case),
%   and writes into OUTPUTDIR:
%
%   - values.txt:               every value of every method of every case,
%                               one line each, as the 16 hexadecimal digits
%                               of the IEEE double (num2hex), for two passes
%                               over the cases in this one process, and the
%                               line that says whether the second pass equals
%                               the first;
%   - process-diagnostics.txt:  facts of this process and of its CoolProp (see
%                               support/processDiagnostics.py), written
%                               after the passes, so that the interpolation
%                               tables listed are those the passes built;
%   - tables/:                  the interpolation table files this process
%                               built (the home folder of the process is empty
%                               when it starts);
%   - environment.json:         environmentRecord.
%
%   The home folder of the process is set to a new empty folder before Python
%   is loaded, so that the tables are built here and not read from a cache. When
%   Python is loaded already, the file says so (pythonLoadedBefore) and the
%   tables listed are those of the home folder the process has.
%
%   The semantic cases are run with runSemanticsCase, the function of the
%   semantics fixture, so a value here is the value that fixture records for
%   the same case.

arguments
    listFile (1,1) string
    manifestFile (1,1) string
    openstreamRoot (1,1) string
    outputDir (1,1) string
end

if ~isfolder(outputDir)
    mkdir(outputDir);
end
home = tempname;
mkdir(home);
loadedBefore = pyenv().Status ~= "NotLoaded";
setenv('HOME', home);
setenv('USERPROFILE', home);
setupOpenstream(openstreamRoot);

names = string(jsondecode(fileread(listFile)));
entries = jsondecode(fileread(manifestFile));
validateSemanticsList(entries, true);
entries = FixtureArguments.list(entries);
chosen = pickCases(entries, names);

previousWarnings = warning;
restoreWarnings = onCleanup(@() warning(previousWarnings));
warning('off', 'backtrace');

lines = strings(0, 1);
lines(end+1, 1) = "fluid diagnostic (inside the MATLAB process)";
lines(end+1, 1) = "pythonLoadedBefore: " + string(loadedBefore);
lines(end+1, 1) = "HOME: " + string(getenv('HOME'));
first = cell(1, numel(chosen));
second = cell(1, numel(chosen));
for pass = 1:2
    for k = 1:numel(chosen)
        result = runSemanticsCase(chosen{k});
        if pass == 1
            first{k} = result;
        else
            second{k} = result;
        end
        lines = [lines; valueLines(pass, chosen{k}.name, result)]; %#ok<AGROW>
    end
end
lines(end+1, 1) = "pass 2 equals pass 1 (isequaln, every case): " ...
    + string(isequaln(first, second));
clear restoreWarnings

fid = fopen(fullfile(outputDir, "values.txt"), 'w');
fprintf(fid, '%s', join(lines, newline) + newline);
fclose(fid);

py.sys.path().insert(int32(0),char(fullfile(pwd, 'support')));
module = py.importlib.import_module('processDiagnostics');
module.run(char(fullfile(outputDir, "process-diagnostics.txt")), char(home), ...
    char(fullfile(outputDir, "tables")));

environmentRecord(fullfile(outputDir, "environment.json"));

end

function chosen = pickCases(entries, names)
% The entries called NAMES, in the order of NAMES; an error for a name that is
% not in the manifest or is not a fluidmethods case.
chosen = cell(1, numel(names));
for k = 1:numel(names)
    found = 0;
    for j = 1:numel(entries)
        if string(entries{j}.name) == names(k)
            found = j;
        end
    end
    if found == 0
        error('References:UnknownDiagnosticCase', ...
            'The case %s is not in the manifest', names(k));
    end
    if ~strcmp(char(entries{found}.kind), 'fluidmethods')
        error('References:UnknownDiagnosticCase', ...
            'The case %s is not a fluidmethods case', names(k));
    end
    chosen{k} = entries{found};
end
end

function lines = valueLines(pass, caseName, result)
% One line for each value of the grid and of each method: pass, case, name,
% index, hexadecimal digits of the double (the text ERROR for a method that
% failed).
lines = strings(0, 1);
grid = result.grid.value;
lines = [lines; arrayLines(pass, caseName, "grid", grid)];
methodNames = fieldnames(result.methods);
for k = 1:numel(methodNames)
    outcome = result.methods.(methodNames{k});
    if outcome.ok
        lines = [lines; arrayLines(pass, caseName, string(methodNames{k}), ...
            outcome.value.value)]; %#ok<AGROW>
    else
        lines(end+1, 1) = sprintf('%d %s %s ERROR %s', pass, caseName, ...
            methodNames{k}, outcome.errorId); %#ok<AGROW>
    end
end
end

function lines = arrayLines(pass, caseName, name, values)
values = reshape(double(values), [], 1);
lines = strings(numel(values), 1);
for k = 1:numel(values)
    lines(k) = sprintf('%d %s %s %d %s', pass, caseName, name, k, ...
        num2hex(values(k)));
end
end
