classdef RealCaseListsTest < matlab.unittest.TestCase
    %REALCASELISTSTEST Checks of the case lists of the targets mixture-options,
    % mixture-options-2, edge-cases, bennett1967 and groeneveld2019
    % (cases/*.json): their structure, that every
    % dataset record is run with every model it is chosen for, and, where
    % upstream's code is on the path (the tests job checks it out), that the
    % option sweep names every member of every option kind.
    %
    % Each check is a function of a list, run on the real list and on the same
    % list with one fault, so that the check is seen to fail.

    properties
        mixture
        mixture2
        edge
        bennett
        groeneveld
    end

    properties (Constant)
        % The saturated vapor enthalpy at 6 MPa [J/kg], the limit that the
        % superheated cases of the target edge-cases are placed against.
        % Measured with CoolProp on the machine where the cases were designed
        % (2784589.4972654097); the runner's CoolProp may differ in the last
        % digits, so the checks below keep a margin much wider than that.
        SatVaporEnthalpy6MPa = 2784589.497
    end

    methods (TestClassSetup)

        function addPaths(testCase)
            import matlab.unittest.fixtures.PathFixture
            here = fileparts(mfilename('fullpath'));
            testCase.applyFixture(PathFixture(fullfile(here, '..', 'matlab')));
        end

        function readLists(testCase)
            here = fileparts(mfilename('fullpath'));
            read = @(file) RealCaseListsTest.asCells(jsondecode( ...
                fileread(fullfile(here, '..', 'cases', file))));
            testCase.mixture = read('mixture-options.json');
            testCase.mixture2 = read('mixture-options-2.json');
            testCase.edge = read('edge-cases.json');
            testCase.bennett = read('bennett1967.json');
            testCase.groeneveld = read('groeneveld2019.json');
        end

    end

    methods (Static)

        function cells = asCells(list)
            if iscell(list)
                cells = reshape(list, 1, []);
            else
                cells = num2cell(reshape(list, 1, []));
            end
        end

        function names = namesOf(list)
            names = strings(1, numel(list));
            for k = 1:numel(list)
                names(k) = string(list{k}.name);
            end
        end

        function problems = nameProblems(list)
            % What is wrong with the names of LIST (a string row, empty when
            % nothing): each is a lower-case word with digits and underscores,
            % and none repeats.
            names = RealCaseListsTest.namesOf(list);
            problems = strings(1, 0);
            if numel(unique(names)) < numel(names)
                problems(end+1) = "a name repeats";
            end
            bad = names(cellfun(@isempty, regexp(cellstr(names), '^[a-z][a-z0-9_]*$', 'once')));
            if ~isempty(bad)
                problems(end+1) = "names that are not lower-case words: " + strjoin(bad, ", ");
            end
        end

        function problems = recordProblems(list, field, expected)
            % What is wrong with the way LIST runs each record (a testID): the
            % value of model.FIELD must take every one of the strings EXPECTED
            % for each testID, once.
            problems = strings(1, 0);
            ids = cellfun(@(c) c.testID, list);
            for id = unique(ids)
                values = strings(1, 0);
                for k = find(ids == id)
                    values(end+1) = string(list{k}.model.(field)); %#ok<AGROW>
                end
                if ~isequal(sort(values), sort(string(expected)))
                    problems(end+1) = sprintf('testID %d runs %s, not %s', id, ...
                        strjoin(values, '/'), strjoin(string(expected), '/')); %#ok<AGROW>
                end
            end
        end

        function c = namedCase(list, name)
            names = RealCaseListsTest.namesOf(list);
            index = find(names == string(name));
            assert(isscalar(index), 'no case named %s', char(string(name)));
            c = list{index};
        end

        function values = valuesOfKind(list, kind)
            % The strings that LIST gives the key KIND, in the model or in the
            % options of any case.
            values = strings(1, 0);
            for k = 1:numel(list)
                for part = ["model" "options"]
                    if isfield(list{k}, part) && isfield(list{k}.(part), kind)
                        values(end+1) = string(list{k}.(part).(kind)); %#ok<AGROW>
                    end
                end
            end
            values = unique(values);
        end

        function list = changed(list, name, varargin)
            % LIST with one value of the case NAME changed: VARARGIN are the
            % arguments of setfield after the structure (the path of the
            % field, then the new value), for the faults of the controls.
            k = find(RealCaseListsTest.namesOf(list) == string(name));
            assert(isscalar(k), 'no case named %s', char(string(name)));
            list{k} = setfield(list{k}, varargin{:});
        end

        function list = without(list, name, field)
            % LIST with the field FIELD of the case NAME removed.
            k = find(RealCaseListsTest.namesOf(list) == string(name));
            assert(isscalar(k), 'no case named %s', char(string(name)));
            list{k} = rmfield(list{k}, field);
        end

        function entry = rowOrientation(entry)
            % The entry of a boundary-condition table with its mesh and its
            % weights as rows (jsondecode gives columns).
            for field = ["WMESH" "WPOWER"]
                if isfield(entry, field)
                    entry.(field) = entry.(field)(:).';
                end
            end
        end

        function problems = fileProblems(c, modelID, extra)
            % What is wrong with the input files and the field names of the
            % case C of the target edge-cases (a string row, empty when
            % nothing): the base files and IDs of upstream's inputs, MODELID
            % for the model, and no top-level field but those and EXTRA.
            problems = strings(1, 0);
            files = struct('solver', 'Solvers.Mixture.MixtureSolver', ...
                'modelFile', 'models.inp', 'modelID', modelID, ...
                'optionsFile', 'options.inp', 'optionsID', 'DEFAULT', ...
                'geometryFile', 'geom.inp', 'geometryID', 'TUTORIAL1', ...
                'bcFile', 'tutorial1.inp');
            for field = reshape(string(fieldnames(files)), 1, [])
                if ~isfield(c, field) || ~isequal(c.(field), files.(field))
                    problems(end+1) = sprintf('%s: %s is not %s', c.name, field, ...
                        files.(field)); %#ok<AGROW>
                end
            end
            expected = [string(fieldnames(files)).', "name", extra];
            if ~isequal(sort(reshape(string(fieldnames(c)), 1, [])), sort(expected))
                problems(end+1) = sprintf('%s: its fields are not %s', c.name, ...
                    strjoin(sort(expected), ', ')); %#ok<AGROW>
            end
        end

        function problems = wallEntryProblems(c, perimeters, weights)
            % What is wrong with the one boundary-condition entry of a
            % two-wall or one-wall case C of the target edge-cases: 6 MPa,
            % 0.07 kg/s, 110 kW, the inlet enthalpy of upstream's tutorial,
            % the power mesh of two nodes, and WEIGHTS (the weights of the
            % power per metre of mesh, node by node for wall 1, then for
            % wall 2: one for each node and wall).
            problems = strings(1, 0);
            if ~isfield(c, 'boundaryConditions') || ~isscalar(c.boundaryConditions)
                problems = string(sprintf( ...
                    '%s: not exactly one boundary-condition entry', c.name));
                return
            end
            entry = RealCaseListsTest.rowOrientation(c.boundaryConditions);
            expected = struct('TIME', 0, 'PRESSURE', 6e6, 'HIN', 1139400, ...
                'MFLOW', 0.07, 'POWER', 110000, 'WMESH', [3.5 2.0], ...
                'WPOWER', weights);
            if ~isequal(entry, expected)
                problems(end+1) = sprintf('%s: the boundary-condition entry is not the agreed one', ...
                    c.name);
            end
            if isfield(entry, 'WPOWER') && isfield(entry, 'WMESH') ...
                    && numel(entry.WPOWER) ~= numel(entry.WMESH) * numel(perimeters)
                problems(end+1) = sprintf('%s: WPOWER has not one weight for each node and wall', ...
                    c.name); %#ok<AGROW>
            end
        end

        function problems = edgeCaseProblems(list)
            % What is wrong with the structure of the list of the target
            % edge-cases (a string row, empty when nothing): the six agreed
            % names; for the three cases of two and one walls (BIASI, 110 kW)
            % the files, the model, option and geometry overrides and the
            % power table; for the three superheated cases the files, the
            % options and the entries of upstream's tutorial (the inlet
            % enthalpy has its own check, superheatProblems).
            problems = strings(1, 0);
            wallNames = ["edge_two_walls_vapor_wall1_only" ...
                "edge_two_walls_dougall_wall1_only" "edge_one_wall_dougall"];
            heatNames = ["edge_superheated_steady_at_hg" ...
                "edge_superheated_steady_above" "edge_superheated_transient"];
            if ~isequal(sort(RealCaseListsTest.namesOf(list)), sort([wallNames heatNames]))
                problems = "the names are not the six agreed ones";
                return
            end
            commonModel = struct('PROPERTIES', 'PSYSTEM', 'WBOILINGN', 1, ...
                'WBOILINGXSUB', -0.2, 'VOID', 'BESTION', 'THERMALNONEQ', 'MRM', ...
                'THERMALRELAX', 'HOMOGENEOUS', 'CBT', 'BIASI', 'CBTELEVATION', 2.5);
            bthtm = ["VAPOR" "DOUGALL" "DOUGALL"];
            perimeters = {[0.0138 0.0138], [0.0138 0.0138], 0.0276};
            weights = {[8.0 20.3 0.2 0.35], [8.0 20.3 0.2 0.35], [8.0 21.0]};
            for k = 1:3
                c = RealCaseListsTest.namedCase(list, wallNames(k));
                problems = [problems, RealCaseListsTest.fileProblems(c, 'TUTORIAL2E', ...
                    ["model" "options" "geometry" "boundaryConditions"])]; %#ok<AGROW>
                model = commonModel;
                model.BTHTM = char(bthtm(k));
                if ~isfield(c, 'model') || ~isequal(c.model, model)
                    problems(end+1) = sprintf('%s: the model overrides are not the agreed ones', ...
                        c.name); %#ok<AGROW>
                end
                if ~isfield(c, 'options') || ~isequal(c.options, ...
                        struct('SSCONVP', 10, 'RELAXPM', 0.8, 'RELAXHM', 0.8))
                    problems(end+1) = sprintf('%s: the option overrides are not the agreed ones', ...
                        c.name); %#ok<AGROW>
                end
                if ~isfield(c, 'geometry') || ~isequal(string(fieldnames(c.geometry)), "PERIM") ...
                        || ~isequal(c.geometry.PERIM(:).', perimeters{k})
                    problems(end+1) = sprintf('%s: the perimeters are not %s', c.name, ...
                        mat2str(perimeters{k})); %#ok<AGROW>
                end
                problems = [problems, RealCaseListsTest.wallEntryProblems(c, ...
                    perimeters{k}, weights{k})]; %#ok<AGROW>
            end
            times = {0, 0, [0 1]};
            for k = 1:3
                c = RealCaseListsTest.namedCase(list, heatNames(k));
                extra = "boundaryConditions";
                if k == 3
                    extra = ["options" extra];
                    if ~isfield(c, 'options') || ~isequal(c.options, struct('TSTEP', 0.5))
                        problems(end+1) = sprintf('%s: the option override is not TSTEP = 0.5', ...
                            c.name); %#ok<AGROW>
                    end
                end
                problems = [problems, RealCaseListsTest.fileProblems(c, 'TUTORIAL1', ...
                    extra)]; %#ok<AGROW>
                if ~isfield(c, 'boundaryConditions') || ~isfield(c.boundaryConditions, 'TIME')
                    problems(end+1) = sprintf('%s: no boundary-condition times', c.name); %#ok<AGROW>
                    continue
                end
                entries = c.boundaryConditions;
                if ~isequal([entries.TIME], times{k})
                    problems(end+1) = sprintf('%s: the times are not %s', c.name, ...
                        mat2str(times{k})); %#ok<AGROW>
                end
                % The values of upstream's inputs/tutorial1.inp, but the time
                % and the inlet enthalpy.
                expected = struct('PRESSURE', 6e6, 'MFLOW', 0.07, 'POWER', 87500, ...
                    'WMESH', [3.5 2.0], 'WPOWER', [1.0 0.0]);
                for j = 1:numel(entries)
                    entry = entries(j);
                    for field = ["TIME" "HIN"]
                        if isfield(entry, field)
                            entry = rmfield(entry, field);
                        end
                    end
                    if ~isequal(RealCaseListsTest.rowOrientation(entry), expected)
                        problems(end+1) = sprintf('%s: entry %d is not the tutorial entry', ...
                            c.name, j); %#ok<AGROW>
                    end
                end
            end
        end

        function problems = pairProblems(list)
            % What is wrong with the pair of the target edge-cases that
            % isolates the post-transition model (a string row, empty when
            % nothing): the two cases use VAPOR and DOUGALL, and are the same
            % in everything else (the same fluid state is then expected).
            problems = strings(1, 0);
            vapor = RealCaseListsTest.namedCase(list, 'edge_two_walls_vapor_wall1_only');
            dougall = RealCaseListsTest.namedCase(list, 'edge_two_walls_dougall_wall1_only');
            if ~isequal(string(vapor.model.BTHTM), "VAPOR") ...
                    || ~isequal(string(dougall.model.BTHTM), "DOUGALL")
                problems(end+1) = "the pair does not run VAPOR and DOUGALL";
            end
            vapor.model = rmfield(vapor.model, 'BTHTM');
            dougall.model = rmfield(dougall.model, 'BTHTM');
            vapor = rmfield(vapor, 'name');
            dougall = rmfield(dougall, 'name');
            if ~isequal(vapor, dougall)
                problems(end+1) = "the pair differs in more than BTHTM";
            end
        end

        function problems = superheatProblems(list)
            % What is wrong with the inlet enthalpies of the three
            % superheated cases of the target edge-cases against the
            % saturated vapor enthalpy at 6 MPa (a string row, empty when
            % nothing): at the limit the inlet is below it by less than 1
            % J/kg (a decimal cannot equal the enthalpy to the last bit, and
            % the runner's CoolProp may differ in the last digits); above it
            % by more than 1e4 J/kg; the transient starts below and ends
            % above it. Every entry is at 6 MPa, the pressure of the limit.
            hg = RealCaseListsTest.SatVaporEnthalpy6MPa;
            problems = strings(1, 0);
            hin = struct();
            for name = ["edge_superheated_steady_at_hg" ...
                    "edge_superheated_steady_above" "edge_superheated_transient"]
                c = RealCaseListsTest.namedCase(list, name);
                entries = c.boundaryConditions;
                if any([entries.PRESSURE] ~= 6e6)
                    problems(end+1) = sprintf('%s: the pressure is not 6 MPa', name); %#ok<AGROW>
                end
                hin.(name) = [entries.HIN];
            end
            atLimit = hin.edge_superheated_steady_at_hg;
            if ~isscalar(atLimit) || ~(hg - atLimit > 0 && hg - atLimit < 1)
                problems(end+1) = "the limit case is not below the vapor enthalpy by less than 1 J/kg";
            end
            above = hin.edge_superheated_steady_above;
            if ~isscalar(above) || ~(above > hg + 1e4)
                problems(end+1) = "the case above is not above the vapor enthalpy by more than 1e4 J/kg";
            end
            ramp = hin.edge_superheated_transient;
            if numel(ramp) ~= 2 || ~(ramp(1) < hg && ramp(2) > hg)
                problems(end+1) = "the transient does not start below and end above the vapor enthalpy";
            end
        end

    end

    methods (Test)

        function testNamesAreValidAndUnique(testCase)
            for list = {testCase.mixture, testCase.mixture2, testCase.edge, ...
                    testCase.bennett, testCase.groeneveld}
                testCase.verifyEmpty(RealCaseListsTest.nameProblems(list{1}));
            end
        end

        function testNoNameIsInTwoOfTheMixtureLists(testCase)
            % The cases of the three lists are frozen under their names: one
            % name, one case.
            names = [RealCaseListsTest.namesOf(testCase.mixture), ...
                RealCaseListsTest.namesOf(testCase.mixture2), ...
                RealCaseListsTest.namesOf(testCase.edge)];
            testCase.verifyEqual(numel(unique(names)), numel(names));
        end

        function testNameCheckSeesARepeatedAndABadName(testCase)
            list = testCase.mixture;
            repeated = [list, list(1)];
            testCase.verifyNotEmpty(RealCaseListsTest.nameProblems(repeated));
            bad = list;
            bad{1}.name = 'Bad-Name';
            testCase.verifyNotEmpty(RealCaseListsTest.nameProblems(bad));
        end

        function testDatasetListsPassTheDatasetValidator(testCase)
            import matlab.unittest.fixtures.TemporaryFolderFixture
            root = testCase.applyFixture(TemporaryFolderFixture).Folder;
            mkdir(fullfile(root, '+Bennett1967'));
            mkdir(fullfile(root, '+Groeneveld2019'));
            validateDatasetCaseList(testCase.bennett, root);
            validateDatasetCaseList(testCase.groeneveld, root);
        end

        function testInputFileListPassesTheOverrideRules(testCase)
            % The structure of every case, without upstream's files: the
            % required fields and the override rules of validateCaseList are
            % applied by the runner; here the overrides are written out.
            required = {'name', 'solver', 'modelFile', 'modelID', 'optionsFile', ...
                'optionsID', 'geometryFile', 'geometryID', 'bcFile'};
            for list = {testCase.mixture, testCase.mixture2, testCase.edge}
                for k = 1:numel(list{1})
                    c = list{1}{k};
                    testCase.verifyTrue(all(isfield(c, required)), c.name);
                    if isfield(c, 'boundaryConditions')
                        boundaryConditionLines(c.boundaryConditions);
                    end
                end
            end
        end

        function testTheSecondTargetHasTheTwentySixAgreedCases(testCase)
            names = RealCaseListsTest.namesOf(testCase.mixture2);
            expected = ["round2_tpfm_epri_3mpa" "round2_tpfm_epri_2mpa" ...
                "round2_sahazuber_20kw" "round2_sahazuber_40kw" ...
                "round2_sahazuber_60kw" "round2_two_walls_vapor" ...
                "round2_two_walls_dougall" "round2_two_walls_bishop" ...
                "round2_two_walls_moeck" "round2_two_walls_delorme" ...
                "round2_two_walls_condieiv" ...
                "round2_thermalnoneq_epri_2kw" "round2_thermalnoneq_epri_4kw" ...
                "round2_two_walls_biasi_vapor" "round2_two_walls_biasi_dougall" ...
                "round2_two_walls_biasi_bishop" "round2_two_walls_biasi_moeck" ...
                "round2_two_walls_biasi_delorme" "round2_two_walls_biasi_condieiv" ...
                "round3_euler_relax_0p25" "round3_euler_relax_0p2" ...
                "round3_fourier_coefficients" "round3_void_quality_exponent" ...
                "round3_fourierx_table" "round3_nearwallh_film_low_flux" ...
                "round3_romie_dry_outlet"];
            testCase.verifyEqual(sort(names), sort(expected));
        end

        function testTheEulerCasesRelaxTheVaporMoreThanTheDefault(testCase)
            % The Euler integration does not converge with the default vapor
            % relaxation of 0.7 (the first Euler case stopped not converged);
            % these two converge.
            for relax = [0.25 0.2]
                name = "round3_euler_relax_" + strrep(num2str(relax), '.', 'p');
                c = RealCaseListsTest.namedCase(testCase.mixture2, name);
                testCase.verifyEqual(string(c.options.MRMTIMEINT), "EULER", char(name));
                testCase.verifyEqual(c.options.RELAXWV, relax, char(name));
                testCase.verifyEqual(c.options.RELAXHV, relax, char(name));
            end
        end

        function testTheFourierCasesUseCoefficientsThatTheDefaultsHide(testCase)
            c = RealCaseListsTest.namedCase(testCase.mixture2, ...
                "round3_fourier_coefficients");
            testCase.verifyEqual(string(c.model.THERMALRELAX), "FOURIER");
            condCoef = c.model.RELAXCONDFOCOEF;
            evapCoef = c.model.RELAXEVAPFOCOEF;
            testCase.verifyNotEqual(condCoef(3), condCoef(4), 'the exponents differ');
            testCase.verifyNotEqual(evapCoef(3), evapCoef(4), 'the exponents differ');
            testCase.verifyGreaterThan(condCoef(3), 0);
            testCase.verifyLessThan(evapCoef(5), 0.00881463768115942, ...
                'the reference diameter is below the hydraulic diameter');
            v = RealCaseListsTest.namedCase(testCase.mixture2, ...
                "round3_void_quality_exponent");
            testCase.verifyEqual(string(v.model.THERMALRELAX), "VOID");
            testCase.verifyEqual(v.model.RELAXCONDCOEF(4), 0.5);
            testCase.verifyEqual(v.model.RELAXEVAPCOEF(4), 0.5);
            x = RealCaseListsTest.namedCase(testCase.mixture2, ...
                "round3_fourierx_table");
            testCase.verifyEqual(string(x.model.THERMALRELAX), "FOURIERX");
            testCase.verifyGreaterThan(numel(unique(x.model.RELAXCONDFO)), 1);
            testCase.verifyGreaterThan(numel(unique(x.model.RELAXEVAPFO)), 1);
        end

        function testTheLowFluxAndTheDryOutletCasesReachTheirBounds(testCase)
            % The film enthalpy ratio is 1 up to a mass flux of 900 kg/m2/s; the flow
            % area of the tutorial channel is about 6.1e-5 m2, so 0.045 kg/s is
            % about 740.
            c = RealCaseListsTest.namedCase(testCase.mixture2, ...
                "round3_nearwallh_film_low_flux");
            testCase.verifyEqual(string(c.model.NEARWALLH), "FILM");
            testCase.verifyEqual(c.boundaryConditions(1).MFLOW, 0.045);
            d = RealCaseListsTest.namedCase(testCase.mixture2, ...
                "round3_romie_dry_outlet");
            testCase.verifyEqual(string(d.model.TPKM), "ROMIE");
            testCase.verifyEqual(string(d.model.VOID), "HOMOGENEOUS");
            testCase.verifyEqual(string(d.model.THERMALNONEQ), "EQUILIBRIUM");
            testCase.verifyEqual(d.boundaryConditions(1).POWER, 400000);
        end

        function testTheEpriVaporQualityCasesKeepTheOutletSubcooled(testCase)
            % The EPRI vapor quality (THERMALNONEQ = EPRI) has a branch for a
            % channel in which no node passes the bubble-departure quality; it
            % needs a power below about 5 kW at this flow and inlet enthalpy.
            for kilowatts = [2 4]
                name = sprintf('round2_thermalnoneq_epri_%dkw', kilowatts);
                c = RealCaseListsTest.namedCase(testCase.mixture2, name);
                testCase.verifyEqual(string(c.model.THERMALNONEQ), "EPRI", name);
                testCase.verifyEqual(c.boundaryConditions(1).POWER, kilowatts * 1000, name);
            end
        end

        function testTheTwoWallBiasiCasesFlagTheTransitionFromTheHeatFlux(testCase)
            % CBT = ELEVATION fails with two walls in upstream (CBT_CALC builds
            % one column), so these cases use the heat-flux flag.
            members = ["VAPOR" "DOUGALL" "BISHOP" "MOECK" "DELORME" "CONDIEIV"];
            for member = members
                c = RealCaseListsTest.namedCase(testCase.mixture2, ...
                    "round2_two_walls_biasi_" + lower(member));
                testCase.verifyEqual(string(c.model.BTHTM), member);
                testCase.verifyEqual(string(c.model.CBT), "BIASI", char(member));
                testCase.verifyNumElements(c.geometry.PERIM, 2, char(member));
                testCase.verifyEqual(c.boundaryConditions(1).WPOWER(:).', ...
                    [0.6 0.1 0.2 0.1], 'AbsTol', 1e-15);
            end
        end

        function testTheEpriCasesAreBelowTheLowPressureLimitOfTheCorrelation(testCase)
            % Upstream's EPRI multiplier changes below 4.137 MPa.
            for name = ["round2_tpfm_epri_3mpa" "round2_tpfm_epri_2mpa"]
                c = RealCaseListsTest.namedCase(testCase.mixture2, name);
                testCase.verifyEqual(string(c.model.TPFM), "EPRI", char(name));
                testCase.verifyLessThan(c.boundaryConditions(1).PRESSURE, 4.137e6, ...
                    char(name));
            end
        end

        function testTheSahaZuberCasesHaveLowPowers(testCase)
            powers = [20 40 60] * 1000;
            for k = 1:3
                name = sprintf('round2_sahazuber_%dkw', powers(k) / 1000);
                c = RealCaseListsTest.namedCase(testCase.mixture2, name);
                testCase.verifyEqual(string(c.model.THERMALNONEQ), "SAHAZUBER", name);
                testCase.verifyEqual(c.boundaryConditions(1).POWER, powers(k), name);
            end
        end

        function testTheTwoWallCasesRunEveryPostTransitionModelOnTwoWalls(testCase)
            members = ["VAPOR" "DOUGALL" "BISHOP" "MOECK" "DELORME" "CONDIEIV"];
            for member = members
                c = RealCaseListsTest.namedCase(testCase.mixture2, ...
                    "round2_two_walls_" + lower(member));
                testCase.verifyEqual(string(c.model.BTHTM), member);
                testCase.verifyEqual(string(c.model.CBT), "ELEVATION", char(member));
                testCase.verifyNumElements(c.geometry.PERIM, 2, char(member));
                testCase.verifyEqual(c.boundaryConditions(1).WPOWER(:).', ...
                    [0.6 0.1 0.2 0.1], 'AbsTol', 1e-15);
            end
        end

        function testTheEdgeTargetHasTheSixAgreedCases(testCase)
            % Two walls with VAPOR and with DOUGALL, one wall with DOUGALL,
            % and three superheated inlets: the files, the overrides, the
            % power tables (one weight for each node and wall) and the
            % entries are the agreed ones.
            testCase.verifyEmpty(RealCaseListsTest.edgeCaseProblems(testCase.edge));
        end

        function testEdgeCaseCheckSeesEachFault(testCase)
            % The control of the test above: the same check on the list with
            % one fault each must report a problem.
            list = testCase.edge;
            dougall = "edge_two_walls_dougall_wall1_only";
            faults = { ...
                list(2:end), ...
                RealCaseListsTest.changed(list, dougall, 'model', 'CBT', 'ELEVATION'), ...
                RealCaseListsTest.changed(list, dougall, 'options', 'RELAXPM', 0.7), ...
                RealCaseListsTest.changed(list, dougall, 'geometry', 'PERIM', [0.0138; 0.02]), ...
                RealCaseListsTest.changed(list, dougall, 'boundaryConditions', {1}, ...
                    'WPOWER', [8.0; 20.3; 0.2]), ...
                RealCaseListsTest.changed(list, dougall, 'boundaryConditions', {1}, ...
                    'POWER', 150000), ...
                RealCaseListsTest.changed(list, 'edge_superheated_transient', ...
                    'options', 'TSTEP', 0.25), ...
                RealCaseListsTest.changed(list, 'edge_superheated_steady_above', ...
                    'modelID', 'TUTORIAL2E'), ...
                RealCaseListsTest.changed(list, 'edge_superheated_steady_at_hg', ...
                    'upstreamReference', 'x.mat'), ...
                RealCaseListsTest.changed(list, 'edge_superheated_transient', ...
                    'boundaryConditions', {2}, 'TIME', 2), ...
                RealCaseListsTest.changed(list, 'edge_superheated_steady_above', ...
                    'boundaryConditions', {1}, 'WPOWER', [0.5; 0.5]), ...
                RealCaseListsTest.without(list, 'edge_two_walls_vapor_wall1_only', ...
                    'geometry')};
            for k = 1:numel(faults)
                testCase.verifyNotEmpty(RealCaseListsTest.edgeCaseProblems(faults{k}), ...
                    sprintf('fault %d is not seen', k));
            end
        end

        function testTheDougallAndVaporCasesOfTwoWallsDifferInTheModelOnly(testCase)
            % The same fluid state is then expected from both runs, and the
            % heat transfer after the boiling transition is the one thing
            % that differs.
            testCase.verifyEmpty(RealCaseListsTest.pairProblems(testCase.edge));
        end

        function testPairCheckSeesEachFault(testCase)
            % The control of the test above.
            list = testCase.edge;
            dougall = "edge_two_walls_dougall_wall1_only";
            faults = { ...
                RealCaseListsTest.changed(list, dougall, 'boundaryConditions', {1}, ...
                    'POWER', 150000), ...
                RealCaseListsTest.changed(list, dougall, 'model', 'BTHTM', 'VAPOR'), ...
                RealCaseListsTest.changed(list, dougall, 'model', 'CBT', 'ELEVATION'), ...
                RealCaseListsTest.changed(list, dougall, 'geometry', 'PERIM', ...
                    [0.0138; 0.0276])};
            for k = 1:numel(faults)
                testCase.verifyNotEmpty(RealCaseListsTest.pairProblems(faults{k}), ...
                    sprintf('fault %d is not seen', k));
            end
        end

        function testTheSuperheatedCasesLieOnBothSidesOfTheVaporEnthalpy(testCase)
            % The limit case is 0.497 J/kg below the saturated vapor
            % enthalpy at 6 MPa, the second case 1e5 J/kg above it, and the
            % transient crosses it.
            testCase.verifyEmpty(RealCaseListsTest.superheatProblems(testCase.edge));
        end

        function testSuperheatCheckSeesEachFault(testCase)
            % The control of the test above.
            list = testCase.edge;
            hg = RealCaseListsTest.SatVaporEnthalpy6MPa;
            faults = { ...
                RealCaseListsTest.changed(list, 'edge_superheated_steady_at_hg', ...
                    'boundaryConditions', {1}, 'HIN', hg + 1), ...
                RealCaseListsTest.changed(list, 'edge_superheated_steady_at_hg', ...
                    'boundaryConditions', {1}, 'HIN', hg - 2), ...
                RealCaseListsTest.changed(list, 'edge_superheated_steady_above', ...
                    'boundaryConditions', {1}, 'HIN', hg - 1), ...
                RealCaseListsTest.changed(list, 'edge_superheated_steady_above', ...
                    'boundaryConditions', {1}, 'HIN', hg + 10), ...
                RealCaseListsTest.changed(list, 'edge_superheated_transient', ...
                    'boundaryConditions', {2}, 'HIN', 2.0e6), ...
                RealCaseListsTest.changed(list, 'edge_superheated_transient', ...
                    'boundaryConditions', {1}, 'HIN', 3.0e6), ...
                RealCaseListsTest.changed(list, 'edge_superheated_steady_at_hg', ...
                    'boundaryConditions', {1}, 'PRESSURE', 5e6)};
            for k = 1:numel(faults)
                testCase.verifyNotEmpty(RealCaseListsTest.superheatProblems(faults{k}), ...
                    sprintf('fault %d is not seen', k));
            end
        end

        function testEveryBennettRecordRunsWithEveryPostTransitionModel(testCase)
            expected = ["VAPOR" "DOUGALL" "BISHOP" "MOECK" "DELORME" "CONDIEIV"];
            testCase.verifyEmpty(RealCaseListsTest.recordProblems( ...
                testCase.bennett, 'BTHTM', expected));
            for k = 1:numel(testCase.bennett)
                c = testCase.bennett{k};
                testCase.verifyTrue(c.cbtElevationFromRecord, c.name);
                testCase.verifyEqual(string(c.model.CBT), "ELEVATION", c.name);
                testCase.verifyFalse(isfield(c.model, 'CBTELEVATION'), c.name);
            end
        end

        function testEveryGroeneveldRecordRunsWithBothCorrelations(testCase)
            testCase.verifyEmpty(RealCaseListsTest.recordProblems( ...
                testCase.groeneveld, 'CBT', ["BIASI" "BEZRUKOV"]));
        end

        function testRecordCheckSeesAModelThatIsLeftOut(testCase)
            % The control of the two tests above.
            shortened = testCase.bennett(2:end);
            testCase.verifyNotEmpty(RealCaseListsTest.recordProblems( ...
                shortened, 'BTHTM', ...
                ["VAPOR" "DOUGALL" "BISHOP" "MOECK" "DELORME" "CONDIEIV"]));
        end

        function testTheInterpolationCasesUseEachOfTheNineMethods(testCase)
            methods = ["linear" "nearest" "next" "previous" "pchip" "cubic" ...
                "v5cubic" "makima" "spline"];
            for shape = ["power_step" "flow_ramp"]
                names = "transient_" + shape + "_" + methods;
                for k = 1:numel(names)
                    index = find(RealCaseListsTest.namesOf(testCase.mixture) == names(k));
                    testCase.assertNumElements(index, 1, char(names(k)));
                    c = testCase.mixture{index};
                    testCase.verifyEqual(string(c.options.TIMEINTERP), methods(k));
                    times = [c.boundaryConditions.TIME];
                    testCase.verifyEqual(diff(times), repmat(diff(times(1:2)), 1, 3), ...
                        'the times are equally spaced (v5cubic needs that)');
                end
            end
        end

        function testTheSweepNamesEveryMemberOfEveryOptionKind(testCase)
            upstream = fullfile(fileparts(mfilename('fullpath')), '..', ...
                'upstream', 'openstream');
            testCase.assumeTrue(isfolder(fullfile(upstream, '+InputEnums')), ...
                'upstream OpenSTREAM is not checked out');
            import matlab.unittest.fixtures.PathFixture
            testCase.applyFixture(PathFixture(upstream));
            kinds = ["VOID" "THERMALNONEQ" "THERMALRELAX" "NEARWALLRELAX" ...
                "NEARWALLH" "OAF" "SPMTM" "TPFM" "TPKM" "BTMTM" "CBT" "MFBT" ...
                "SPHTM" "TPHTM" "BTHTM" "INTTRANSH" "MRMTIMEINT"];
            model = Inputs.Model();
            options = Inputs.Options();
            for kind = kinds
                members = string(enumeration("InputEnums." + kind));
                if kind == "MRMTIMEINT"
                    default = string(options.(kind));
                else
                    default = string(model.(kind));
                end
                named = RealCaseListsTest.valuesOfKind(testCase.mixture, kind);
                % A member is run when a case names it or when it is the default
                % that the cases that do not name the kind have.
                testCase.verifyEmpty(setdiff(setdiff(members, named), default), ...
                    sprintf('members of %s that no case runs', kind));
            end
        end

    end

end
