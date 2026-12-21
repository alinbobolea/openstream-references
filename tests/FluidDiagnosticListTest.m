classdef FluidDiagnosticListTest < matlab.unittest.TestCase
    %FLUIDDIAGNOSTICLISTTEST Checks of the case list of the target
    % fluid-diagnostic (cases/fluid-diagnostic.json): that it names 17
    % different cases, that each is a fluidmethods case of the semantics
    % fixture, that the pressures of the cases are the ones the Python part
    % (support/processDiagnostics.py) lists, and that the Python file holds the
    % calls the function relies on. runFluidDiagnostic itself needs Python with
    % CoolProp and is not executed by the unit tests.

    properties
        names
        entries
        root
    end

    methods (TestClassSetup)

        function readFiles(testCase)
            here = fileparts(mfilename('fullpath'));
            testCase.root = fullfile(here, '..');
            testCase.names = string(jsondecode(fileread( ...
                fullfile(testCase.root, 'cases', 'fluid-diagnostic.json'))));
            raw = jsondecode(fileread( ...
                fullfile(testCase.root, 'cases', 'semantics-fixture.json')));
            if iscell(raw)
                testCase.entries = reshape(raw, 1, []);
            else
                testCase.entries = num2cell(reshape(raw, 1, []));
            end
        end

    end

    methods (Test)

        function testListHasSeventeenDifferentNames(testCase)
            testCase.verifyEqual(numel(testCase.names), 17);
            testCase.verifyEqual(numel(unique(testCase.names)), 17);
        end

        function testEveryNameIsAFluidMethodsCaseOfTheFixture(testCase)
            fixtureNames = strings(1, numel(testCase.entries));
            kinds = strings(1, numel(testCase.entries));
            for k = 1:numel(testCase.entries)
                fixtureNames(k) = string(testCase.entries{k}.name);
                kinds(k) = string(testCase.entries{k}.kind);
            end
            for name = testCase.names(:).'
                at = find(fixtureNames == name);
                testCase.verifyEqual(numel(at), 1, char(name));
                testCase.verifyEqual(kinds(at), "fluidmethods", char(name));
            end
        end

        function testEveryPressureIsListedByThePythonPart(testCase)
            text = fileread(fullfile(testCase.root, 'support', 'processDiagnostics.py'));
            pressures = zeros(1, 0);
            for k = 1:numel(testCase.entries)
                e = testCase.entries{k};
                if any(testCase.names == string(e.name))
                    pressures(end+1) = str2double(char(e.pressure)); %#ok<AGROW>
                end
            end
            for pressure = unique(pressures)
                testCase.verifyTrue(contains(text, sprintf('%.1f', pressure)), ...
                    sprintf('pressure %g is not in processDiagnostics.py', pressure));
            end
        end

        function testThePythonPartIsCalledByTheFunction(testCase)
            code = fileread(fullfile(testCase.root, 'matlab', 'runFluidDiagnostic.m'));
            testCase.verifyTrue(contains(code, "importlib.import_module('processDiagnostics')"));
            testCase.verifyTrue(contains(code, "module.run("));
            python = fileread(fullfile(testCase.root, 'support', 'processDiagnostics.py'));
            testCase.verifyTrue(contains(python, "def run(target: str, home: str, tables_out: str)"));
        end

    end

end
