function tests = test_sheet
%TEST_SHEET Contratti del formato lamiera, senza aprire finestre.
tests = functiontests(localfunctions);
end

function testDefaultAndPureHardening(testCase)
sheet = normalizeSheet();
verifyEqual(testCase, sheet.Mat.Model, 'Linear');
verifySize(testCase, sheet.State.Sigma_Res, [51 1]);
verifyEqual(testCase, sheet.State.Sigma_Res([1 end]), [100; -100]);
sheet.Mat.H_iso = 0;
actual = normalizeSheet(sheet);
verifyEqual(testCase, actual.Mat.H_iso, 0);
sheet.Mat.H_iso = 1000;
sheet.Mat.H_kin = 0;
actual = normalizeSheet(sheet);
verifyEqual(testCase, actual.Mat.H_kin, 0);
sheet.Mat.H_iso = 0;
actual = normalizeSheet(sheet);
verifyEqual(testCase, actual.Mat.H_iso + actual.Mat.H_kin, 0);
end

function testLegacyImport(testCase)
sheet = normalizeSheet();
sheet.Mat.P1 = sheet.Mat.H_iso;
sheet.Mat = rmfield(sheet.Mat, {'H_iso', 'Rm'});
sheet.State.Sigma_Res = zeros(1, 51);
sheet.Defects.K_Trans_Geo = 0;
sheet.Defects.Sig_Trans = 0;
sheet.Defects.H_mm = 0;
sheet.Defects.I_Units = 0;
sheet.Defects.L_mm = 500;
sheet.Defects.WaveType = 'Edge Waves';
actual = normalizeSheet(sheet);
verifyEqual(testCase, actual.Mat.H_iso, 1000);
verifyEqual(testCase, actual.Mat.Rm, 450);
verifyEqual(testCase, actual.State.Sigma_Res(end), -100);
verifyFalse(testCase, isfield(actual.Mat, 'P1'));
verifyFalse(testCase, isfield(actual.Defects, 'L_mm'));
sheet = rmfield(sheet, 'State');
actual = normalizeSheet(sheet);
verifyEqual(testCase, actual.State.Sigma_Res(end), -100);
sheet.Defects = rmfield(sheet.Defects, 'Sig_Long');
actual = normalizeSheet(sheet);
verifyEqual(testCase, actual.State.Sigma_Res, zeros(51, 1));
end

function testPlasticMemoryIsPreserved(testCase)
sheet = normalizeSheet();
sheet.State.Sigma_Res = zeros(51, 1);
sheet.State.Eps_Pl_Final = 0.03 * ones(1, 51);
sheet.State.Alpha_Final = linspace(-40, 40, 51);
actual = normalizeSheet(sheet);
verifyEqual(testCase, actual.State.Sigma_Res, zeros(51, 1));
verifyEqual(testCase, actual.State.Eps_Pl_Final, sheet.State.Eps_Pl_Final(:));
verifyEqual(testCase, actual.State.Alpha_Final, sheet.State.Alpha_Final(:));
sheet.State.Eps_Pl_Final(:) = 0;
actual = normalizeSheet(sheet);
verifyEqual(testCase, actual.State.Sigma_Res, zeros(51, 1));
end

function testUnsupportedPhysicsAndInvalidInputs(testCase)
sheet = normalizeSheet();
sheet.Mat.Model = 'Voce';
verifyError(testCase, @() normalizeSheet(sheet), 'Coilset:UnsupportedModel');
for name = {'K_Trans_Geo', 'Sig_Trans', 'H_mm', 'I_Units'}
    sheet = normalizeSheet();
    sheet.Defects.(name{1}) = 0.1;
    verifyError(testCase, @() normalizeSheet(sheet), 'Coilset:UnsupportedDefect');
end
sheet = normalizeSheet();
sheet.State.Sigma_Res = zeros(50, 1);
verifyError(testCase, @() normalizeSheet(sheet), 'Coilset:InvalidSheet');
sheet = normalizeSheet();
sheet.Mat.H_iso = -1;
verifyError(testCase, @() normalizeSheet(sheet), 'Coilset:InvalidSheet');
sheet = normalizeSheet();
sheet.Geo.t = NaN;
verifyError(testCase, @() normalizeSheet(sheet), 'Coilset:InvalidSheet');
sheet = normalizeSheet();
sheet.State.Eps_Pl_Final(1) = -0.01;
verifyError(testCase, @() normalizeSheet(sheet), 'Coilset:InvalidSheet');
end

function testKernelParameterMapping(testCase)
sheet = normalizeSheet();
machine = struct('N', 11, 'P', 150, 'R', 80, 'I_in', 2, 'I_out', 0.2);
p = sheetToParameters(sheet, machine);
verifyEqual(testCase, p.N, machine.N);
verifyEqual(testCase, p.I_out, machine.I_out);
verifyEqual(testCase, p.H_iso, sheet.Mat.H_iso);
verifyEqual(testCase, p.K0, sheet.Defects.K0_Geo);
verifyEqual(testCase, p.Initial_Sigma, sheet.State.Sigma_Res);
verifyEqual(testCase, p.Initial_Eps_Pl, sheet.State.Eps_Pl_Final);
verifyEqual(testCase, p.Initial_Alpha, sheet.State.Alpha_Final);
verifyError(testCase, @() sheetToParameters(sheet, rmfield(machine, 'N')), ...
    'Coilset:InvalidMachine');
summary = formatSheetSummary(sheet);
verifyTrue(testCase, contains(summary, 'Loaded sheet: Linear'));
verifyFalse(testCase, contains(summary, 'Crossbow'));
verifyFalse(testCase, contains(summary, 'Wave'));
end

function testInitialYieldAdmissibility(testCase)
sheet = normalizeSheet();
sheet.State.Sigma_Res(end) = sheet.Mat.Sy + 1;
verifyError(testCase, @() normalizeSheet(sheet), 'Coilset:InvalidSheet');

% Anche il ripiego legacy deve essere verificato, dopo la ricostruzione.
sheet = normalizeSheet();
sheet = rmfield(sheet, 'State');
sheet.Defects.Sig_Long = sheet.Mat.Sy + 1;
verifyError(testCase, @() normalizeSheet(sheet), 'Coilset:InvalidSheet');

% Una tensione oltre Sy e' lecita se centro e raggio sono gia' incruditi.
sheet = normalizeSheet();
sheet.Mat.Rm = 800;
sheet.State.Eps_Pl_Final = 0.04 * ones(51, 1);
sheet.State.Alpha_Final = 200 * ones(51, 1);
sheet.State.Sigma_Res = 540 * ones(51, 1);
actual = normalizeSheet(sheet);
verifyEqual(testCase, actual.State, sheet.State);
sheet.State.Sigma_Res(end) = 541;
verifyError(testCase, @() normalizeSheet(sheet), 'Coilset:InvalidSheet');
end

function testGeneratorRoundtrip(testCase)
% Le finestre rimangono nascoste: controlliamo schema e grafici dell'app reale.
initial = normalizeSheet();
app = SheetSpecApp(initial, 'off');
filename = [tempname, '.sheet'];
cleanup = onCleanup(@() cleanGenerator(app, filename));
verifyEqual(testCase, char(app.ControlFigure.Visible), 'off');
verifyEqual(testCase, char(app.GraphFigure.Visible), 'off');
verifyEqual(testCase, app.getSheet(), initial);
verifyFalse(testCase, isempty(app.Ax_Mat.Children));
verifyFalse(testCase, isempty(app.Ax_Coilset.Children));

sheet = initial;
sheet.State.Sigma_Res = linspace(-50, 50, 51)';
sheet.State.Alpha_Final = linspace(-10, 10, 51)';
sheet.State.Eps_Pl_Final = 0.02 * ones(51, 1);
app.setSheet(sheet);
verifyEqual(testCase, app.getSheet(), sheet);
profile = findobj(app.Ax_SigL, 'Type', 'line');
verifyEqual(testCase, profile.XData(:), sheet.State.Sigma_Res);
app.saveSheet(filename);
exported = load(filename, '-mat');
verifyEqual(testCase, exported.Sheet, sheet);

% Una modifica materiale crea una lamiera vergine, come indicato nell'UI.
app.Edit_Hiso.Value = 0;
app.updatePlots();
edited = app.getSheet();
verifyEqual(testCase, edited.Mat.H_iso, 0);
verifyEqual(testCase, edited.State.Eps_Pl_Final, zeros(51, 1));
verifyEqual(testCase, edited.State.Alpha_Final, zeros(51, 1));
verifyEqual(testCase, edited.State.Sigma_Res, ...
    linspace(-1, 1, 51)' * edited.Defects.Sig_Long);
clear cleanup;
end

function cleanGenerator(app, filename)
if isvalid(app), delete(app); end
if isfile(filename), delete(filename); end
end
