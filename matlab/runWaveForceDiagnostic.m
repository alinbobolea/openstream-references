function runWaveForceDiagnostic(caseListFile, openstreamRoot, outputDir)
%RUNWAVEFORCEDIAGNOSTIC Log the wave momentum equation of the first nodes.
%
%   RUNWAVEFORCEDIAGNOSTIC(CASELISTFILE, OPENSTREAMROOT, OUTPUTDIR) copies
%   the OpenSTREAM checkout to a new temporary folder, adds three calls of
%   waveForceLog to the four-field solve.m of the copy (patchWaveForce), runs
%   the one case of CASELISTFILE with the copy, and writes into OUTPUTDIR:
%
%   - wave-force.txt:    one line for each point iteration of the time steps at
%                        the first five nodes, at its start, at the wave
%                        force and after the wave velocity was set;
%   - final-values.txt:  the wave velocity and the number of point iterations
%                        at those nodes in every stored time step, to compare
%                        with the recorded results of the same case;
%   - environment.json:  environmentRecord.
%
%   The checkout is not changed and is not put on the path.

arguments
    caseListFile (1,1) string
    openstreamRoot (1,1) string
    outputDir (1,1) string
end

copy = tempname;
copyfile(openstreamRoot, copy);
patchWaveForce(fullfile(copy, "+Solvers", "+FourField", ...
    "@FourFieldSolver", "solve.m"));
root = setupOpenstream(copy);

c = jsondecode(fileread(caseListFile));
validateCaseList(c, root);
if ~isscalar(c)
    error('References:DiagnosticCases', 'The list %s must hold one case', ...
        caseListFile);
end
if iscell(c)
    c = c{1};
end

if ~isfolder(outputDir)
    mkdir(outputDir);
end
logFile = fullfile(outputDir, "wave-force.txt");
if isfile(logFile)
    delete(logFile);
end
setappdata(0, 'waveForceLogFile', char(logFile));
forgetLogFile = onCleanup(@() rmappdata(0, 'waveForceLogFile'));

workDir = tempname;
mkdir(workDir);
prepared = prepareCaseInputs(c, fullfile(root, 'inputs'), ...
    fullfile(workDir, "inputs-" + c.name));
warningState = warning;
warning('off', 'all');
inputSet = Inputs.InputSet( ...
    modelFilePath         = prepared.modelFilePath, ...
    modelID               = prepared.modelID, ...
    optionsFilePath       = prepared.optionsFilePath, ...
    optionsID             = prepared.optionsID, ...
    geometryFilePath      = prepared.geometryFilePath, ...
    geometryID            = prepared.geometryID, ...
    bcFilePath            = prepared.bcFilePath, ...
    sessionParentDir      = workDir, ...
    overwriteSessionFiles = true, ...
    LOGMODE               = 'BOTH');
warning(warningState);
requireOverridesUsed(inputSet, prepared.overrides);

solver = feval(c.solver, inputSet);
solver.solve();

fid = fopen(fullfile(outputDir, "final-values.txt"), 'w');
closeFile = onCleanup(@() fclose(fid));
for t = 1:numel(solver.film)
    wave = solver.film(t).wave;
    for z = 1:5
        fprintf(fid, 'step=%d node=%d U=%.17g iterations=%d\n', ...
            t, z, wave.U(z, 1), wave.ITR.N(z));
    end
end

environmentRecord(fullfile(outputDir, "environment.json"));

end
