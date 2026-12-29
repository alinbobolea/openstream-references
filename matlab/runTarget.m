function runTarget(target)
%RUNTARGET Run one named set of reference cases.
%
%   RUNTARGET(TARGET) runs, from the repository root:
%
%   - "tutorial1": the TUTORIAL1 case list (runCases, exportReferences and
%     writeFormatFixture);
%   - "nuthos15-bartolomey": the dataset-driven Bartolomey cases
%     (runDatasetCases);
%   - "input-fixture": the input-parsing cases of cases/input-fixture.json
%     (exportInputFixture);
%   - "semantics-fixture": the function-behaviour and fluid-property cases of
%     cases/semantics-fixture.json (exportSemanticsFixture);
%   - "extension": "semantics-fixture" and then "input-fixture" in one MATLAB
%     session. If the first fails the second still runs, so that its results
%     are saved; the target then errors with References:ExtensionFailed,
%     naming each one that failed and why;
%   - "input-fixture-windows": the cases of cases/input-fixture-windows.json
%     (exportInputFixture), to be run on Windows by the Windows job of the
%     workflow; it is not a choice of the workflow input;
%   - "mixture-options": the input-file cases of cases/mixture-options.json
%     for the Mixture solver (upstream's tutorial models, an option sweep,
%     two walls, transient runs), run with ContinueOnError;
%   - "bennett1967": the dataset cases of cases/bennett1967.json (post-dryout
%     runs with each post-transition heat transfer model), run with
%     ContinueOnError;
%   - "groeneveld2019": the dataset cases of cases/groeneveld2019.json
%     (critical heat flux points with the BIASI and BEZRUKOV correlations),
%     run with ContinueOnError;
%   - "mixture-options-2": the cases of cases/mixture-options-2.json, a second
%     round for the Mixture solver (EPRI friction at a low pressure, the
%     Saha-Zuber vapor quality at low powers, two walls past the boiling
%     transition with each post-transition model), run with ContinueOnError;
%   - "edge-cases": the cases of cases/edge-cases.json, six Mixture cases at
%     the edge of what the solver is expected to run (an inlet enthalpy at and
%     above the saturated vapor enthalpy, steady and transient, and two walls
%     with the DOUGALL post-transition model while the second wall is never
%     past the boiling transition, with a VAPOR case and a one-wall DOUGALL
%     case as controls), run with ContinueOnError because a failure is an
%     expected answer there;
%   - "two-fluid-options": the cases of cases/two-fluid-options.json for the
%     two-fluid solver (every member of every model switch it reads, a
%     pairwise cover of those switches, numeric sweeps of the model and the
%     options, operating conditions, several walls, flow regimes and the
%     critical boiling transition, the SATURATED and PSYSTEM property models,
%     runs that do not converge, and transient runs), run with
%     ContinueOnError because a failure is an expected answer there;
%   - "two-fluid-walls": the cases of cases/two-fluid-walls.json for the
%     two-fluid solver with one to ten walls: the momentum models that do
%     not form the wall force (MIXTURE and SLIP, in every combination) over
%     equal and unequal walls, heat on one wall or split, unequal perimeters,
%     the interfacial and boiling-transition models, operating conditions
%     and transients, each with the one-wall run of the same total perimeter,
%     and full-momentum runs as the control; run with ContinueOnError because
%     a failure is an expected answer there;
%   - "three-field": the cases of cases/three-field.json for the three-field
%     solver (the tutorial's model sets, the momentum, entrainment,
%     deposition, friction, drag and onset switches, convergence limits,
%     operating conditions, several walls and transient runs), run with
%     ContinueOnError because a failure is an expected answer there, and with
%     ThreeFieldExports (see threeFieldDerivedOptions);
%   - "three-field-2": the cases of cases/three-field-2.json, a second round
%     for the three-field solver (switch values and onset-search lines that no
%     converged case of "three-field" reached, longer marches, and several
%     walls and transients without complete dryout or evaporation), run the
%     same way as "three-field";
%   - "four-field": the cases of cases/four-field.json for the four-field
%     solver (the tutorial's model sets, the base film, wave and drop momentum,
%     onset, thickness, frequency, entrainment, deposition and friction
%     switches), run with ContinueOnError and FourFieldExports (see
%     fourFieldDerivedOptions);
%   - "four-field-2", "four-field-wallisthick",
%     "four-field-wallisthick-full", the "four-field-tr-..." targets and the
%     "four-field-walls-..." targets:
%     the rest of the request of "four-field", run the same way and split so
%     that each run stays inside the time limit of a job: the steady cases from
%     the drag switches to several walls that are all heated, each transient
%     case alone, the case with the vapor friction WALLISTHICK stopped after three
%     pseudo-time steps, that case run to its end, which in a run of all cases
%     had not finished after more than three hours, four cases with an unheated
%     wall stopped after three pseudo-time steps ("four-field-walls-short"),
%     and each case with an unheated wall run to its end, alone;
%   - "four-field-settling": two more cases of the solver of "four-field", the Govan
%     entrainment at a higher mass flow rate and the vapor friction WALLIS
%     with smaller momentum steps, meant to let the velocity searches settle;
%   - "four-field-spread": the one case of cases/four-field-spread.json, the
%     standard four-field run, run the same way; each run of the target saves
%     to results/four-field-spread/run-<GITHUB_RUN_ID>, so that runs on
%     different machines are kept side by side.
%     The twenty-six last targets above record a failing case in
%     failures.json and go on (see runCases).
%   - "four-field-wave-diagnostic": the case of
%     cases/four-field-tr-flow-ramp.json again, on a copy of upstream that
%     logs the wave momentum equation of the first nodes in every point
%     iteration (runWaveForceDiagnostic).
%
%   The accepted names are listed by knownTargets, and every one of them has
%   a case below. Any other target errors with References:UnknownTarget,
%   whose message lists the known targets.

arguments
    target (1,1) string
end

if ~ismember(target, knownTargets())
    error('References:UnknownTarget', 'Unknown target: %s (known targets: %s)', ...
        target, strjoin(knownTargets(), ', '));
end

switch target
    case "tutorial1"
        runCases("cases/tutorial1.json", "upstream/openstream", ...
            "results/tutorial1");
        exportReferences("cases/tutorial1.json", "upstream/openstream", ...
            "results/tutorial1-upstream");
        writeFormatFixture("fixtures/format_fixture.mat");
    case "nuthos15-bartolomey"
        runDatasetCases("cases/nuthos15-bartolomey.json", ...
            "upstream/openstream", "upstream/openstream-database", ...
            "results/nuthos15-bartolomey");
    case "input-fixture"
        exportInputFixture("cases/input-fixture.json", "upstream/openstream", ...
            "results/input-fixture");
    case "semantics-fixture"
        exportSemanticsFixture("cases/semantics-fixture.json", ...
            "upstream/openstream", "results/semantics-fixture");
    case "extension"
        runExtension();
    case "input-fixture-windows"
        exportInputFixture("cases/input-fixture-windows.json", ...
            "upstream/openstream", "results/input-fixture-windows");
    case "mixture-options"
        runCases("cases/mixture-options.json", "upstream/openstream", ...
            "results/mixture-options", ContinueOnError = true);
    case "bennett1967"
        runDatasetCases("cases/bennett1967.json", "upstream/openstream", ...
            "upstream/openstream-database", "results/bennett1967", ...
            ContinueOnError = true);
    case "groeneveld2019"
        runDatasetCases("cases/groeneveld2019.json", "upstream/openstream", ...
            "upstream/openstream-database", "results/groeneveld2019", ...
            ContinueOnError = true);
    case "mixture-options-2"
        runCases("cases/mixture-options-2.json", "upstream/openstream", ...
            "results/mixture-options-2", ContinueOnError = true);
    case "edge-cases"
        runCases("cases/edge-cases.json", "upstream/openstream", ...
            "results/edge-cases", ContinueOnError = true);
    case "two-fluid-options"
        runCases("cases/two-fluid-options.json", "upstream/openstream", ...
            "results/two-fluid-options", ContinueOnError = true);
    case "two-fluid-walls"
        runCases("cases/two-fluid-walls.json", "upstream/openstream", ...
            "results/two-fluid-walls", ContinueOnError = true);
    case "three-field"
        runCases("cases/three-field.json", "upstream/openstream", ...
            "results/three-field", ContinueOnError = true, ...
            ThreeFieldExports = true);
    case "three-field-2"
        runCases("cases/three-field-2.json", "upstream/openstream", ...
            "results/three-field-2", ContinueOnError = true, ...
            ThreeFieldExports = true);
    case "four-field"
        runCases("cases/four-field.json", "upstream/openstream", ...
            "results/four-field", ContinueOnError = true, ...
            FourFieldExports = true);
    case "four-field-2"
        runCases("cases/four-field-2.json", "upstream/openstream", ...
            "results/four-field-2", ContinueOnError = true, ...
            FourFieldExports = true);
    case "four-field-tr-tutorial"
        runCases("cases/four-field-tr-tutorial.json", "upstream/openstream", ...
            "results/four-field-tr-tutorial", ContinueOnError = true, ...
            FourFieldExports = true);
    case "four-field-tr-power-step"
        runCases("cases/four-field-tr-power-step.json", "upstream/openstream", ...
            "results/four-field-tr-power-step", ContinueOnError = true, ...
            FourFieldExports = true);
    case "four-field-tr-flow-ramp"
        runCases("cases/four-field-tr-flow-ramp.json", "upstream/openstream", ...
            "results/four-field-tr-flow-ramp", ContinueOnError = true, ...
            FourFieldExports = true);
    case "four-field-tr-power-step-defaults"
        runCases("cases/four-field-tr-power-step-defaults.json", "upstream/openstream", ...
            "results/four-field-tr-power-step-defaults", ContinueOnError = true, ...
            FourFieldExports = true);
    case "four-field-tr-walls-2-power-step"
        runCases("cases/four-field-tr-walls-2-power-step.json", "upstream/openstream", ...
            "results/four-field-tr-walls-2-power-step", ContinueOnError = true, ...
            FourFieldExports = true);
    case "four-field-wallisthick"
        runCases("cases/four-field-wallisthick.json", "upstream/openstream", ...
            "results/four-field-wallisthick", ContinueOnError = true, ...
            FourFieldExports = true);
    case "four-field-wallisthick-full"
        runCases("cases/four-field-wallisthick-full.json", "upstream/openstream", ...
            "results/four-field-wallisthick-full", ContinueOnError = true, ...
            FourFieldExports = true);
    case "four-field-walls-short"
        runCases("cases/four-field-walls-short.json", "upstream/openstream", ...
            "results/four-field-walls-short", ContinueOnError = true, ...
            FourFieldExports = true);
    case "four-field-walls-heat-on-2"
        runCases("cases/four-field-walls-heat-on-2.json", "upstream/openstream", ...
            "results/four-field-walls-heat-on-2", ContinueOnError = true, ...
            FourFieldExports = true);
    case "four-field-walls-one-adiabatic"
        runCases("cases/four-field-walls-one-adiabatic.json", "upstream/openstream", ...
            "results/four-field-walls-one-adiabatic", ContinueOnError = true, ...
            FourFieldExports = true);
    case "four-field-walls-heat-on-1"
        runCases("cases/four-field-walls-heat-on-1.json", "upstream/openstream", ...
            "results/four-field-walls-heat-on-1", ContinueOnError = true, ...
            FourFieldExports = true);
    case "four-field-walls-equilibrium-base"
        runCases("cases/four-field-walls-equilibrium-base.json", "upstream/openstream", ...
            "results/four-field-walls-equilibrium-base", ContinueOnError = true, ...
            FourFieldExports = true);
    case "four-field-walls-posfilm-off"
        runCases("cases/four-field-walls-posfilm-off.json", "upstream/openstream", ...
            "results/four-field-walls-posfilm-off", ContinueOnError = true, ...
            FourFieldExports = true);
    case "four-field-settling"
        runCases("cases/four-field-settling.json", "upstream/openstream", ...
            "results/four-field-settling", ContinueOnError = true, ...
            FourFieldExports = true);
    case "four-field-spread"
        runCases("cases/four-field-spread.json", "upstream/openstream", ...
            "results/four-field-spread/run-" + runLabel(), ...
            ContinueOnError = true, FourFieldExports = true);
    case "fluid-diagnostic"
        runFluidDiagnostic("cases/fluid-diagnostic.json", ...
            "cases/semantics-fixture.json", "upstream/openstream", ...
            "results/fluid-diagnostic");
    case "four-field-wave-diagnostic"
        runWaveForceDiagnostic("cases/four-field-tr-flow-ramp.json", ...
            "upstream/openstream", "results/four-field-wave-diagnostic");
end

end

function label = runLabel()
% The identifier of the workflow run, or "local" outside the workflow.
label = string(getenv('GITHUB_RUN_ID'));
if label == ""
    label = "local";
end
end

function runExtension()
% The semantics fixture and then the input fixture, each with the calls of
% its own target. An error of one is kept until the other has run, then
% reported with the errors of both.
steps = { ...
    "semantics-fixture", @() exportSemanticsFixture("cases/semantics-fixture.json", ...
        "upstream/openstream", "results/semantics-fixture"); ...
    "input-fixture", @() exportInputFixture("cases/input-fixture.json", ...
        "upstream/openstream", "results/input-fixture")};
failures = strings(1, 0);
for k = 1:size(steps, 1)
    try
        steps{k, 2}();
    catch err
        failures(end+1) = sprintf('%s failed: %s', steps{k, 1}, err.message); %#ok<AGROW>
    end
end
if ~isempty(failures)
    error('References:ExtensionFailed', 'extension: %s', strjoin(failures, '; '));
end
end
