function tests = test_sheet_app
%TEST_SHEET_APP Verifica le finestre reali, nascoste, e le API senza dialoghi.
tests = functiontests(localfunctions);
end

function testDefaultAndParametricPreview(testCase)
sheet = normalizeSheet();
app = SheetSpecApp(sheet, 'off');
cleanup = onCleanup(@() delete(app));
verifyEqual(testCase, char(app.ControlFigure.Visible), 'off');
verifyEqual(testCase, char(app.GraphFigure.Visible), 'off');
verifyEqual(testCase, app.getSheet(), sheet);
verifyEqual(testCase, char(app.Edit_A2.Enable), 'off');
verifyEqual(testCase, char(app.Btn_Release.Enable), 'off');
app.Drop_Profile.Value = 'legendre';
app.Edit_A2.Value = -100;
app.Edit_A3.Value = 15;
app.Edit_A4.Value = 20;
verifyTrue(testCase, app.updatePlots());
actual = app.getSheet();
expected = initialStressProfile(sheet.Geo.t, [-100 15 20]);
verifyEqual(testCase, actual.State.Sigma_Res, expected);
verifyEqual(testCase, actual.Defects.K0_Geo, sheet.Defects.K0_Geo);
verifyEqual(testCase, char(app.Edit_A2.Enable), 'on');
verifyEqual(testCase, char(app.Btn_Save.Enable), 'on');
profile = findobj(app.Ax_SigL, 'Type', 'line');
verifyEqual(testCase, profile.XData(:), expected);
verifyTrue(testCase, contains(app.Lbl_Validation.Text, 'RMS'));
verifyFalse(testCase, isempty(app.Ax_Mat.Children));
verifyFalse(testCase, isempty(app.Ax_Coilset.Children));
clear cleanup;
end

function testEditsPreserveMemoryAndResetIsExplicit(testCase)
sheet = withMemory();
app = SheetSpecApp(sheet, 'off');
cleanup = onCleanup(@() delete(app));
verifyEqual(testCase, app.getSheet(), sheet);
verifyEqual(testCase, char(app.Drop_Memory.Enable), 'off');
app.Edit_Hiso.Value = 0;
app.Edit_K0_Val.Value = 0.4;
app.Drop_Profile.Value = 'legendre';
app.Edit_A2.Value = -90;
app.Drop_Source.Value = 'assumed';
app.Drop_Process.Value = 'cold-rolled';
app.Edit_Notes.Value = 'Illustrative stress; measured free curvature.';
verifyTrue(testCase, app.updatePlots());
edited = app.getSheet();
verifyEqual(testCase, edited.State.Eps_Pl_Final, sheet.State.Eps_Pl_Final);
verifyEqual(testCase, edited.State.Alpha_Final, sheet.State.Alpha_Final);
verifyEqual(testCase, edited.Defects.K0_Geo, 0.4e-3);
verifyEqual(testCase, edited.Initial.Process, 'cold-rolled');
verifyEqual(testCase, edited.Initial.Memory, 'preserved');
app.resetMemory();
reset = app.getSheet();
verifyEqual(testCase, reset.State.Eps_Pl_Final, zeros(51, 1));
verifyEqual(testCase, reset.State.Alpha_Final, zeros(51, 1));
verifyEqual(testCase, reset.State.Sigma_Res, edited.State.Sigma_Res);
verifyEqual(testCase, reset.Initial.Memory, 'as-received');
verifyEqual(testCase, char(app.Drop_Memory.Enable), 'on');
clear cleanup;
end

function testImportAndFileRoundtrip(testCase)
app = SheetSpecApp(withMemory(), 'off');
folder = tempname;
mkdir(folder);
cleanup = onCleanup(@() cleanFiles(app, folder));
[sigma, z] = initialStressProfile(6, [-100 0 0]);
data = table(z, sigma, 'VariableNames', {'z_mm', 'sigma_MPa'});
filename = fullfile(folder, 'stress.csv');
writetable(data, filename);
app.importProfile(filename);
sheet = app.getSheet();
verifyEqual(testCase, sheet.Initial.ProfileType, 'sampled');
verifyEqual(testCase, sheet.Initial.Source, 'measured');
verifyEqual(testCase, sheet.State.Sigma_Res, sigma, 'AbsTol', 1e-10);
verifyEqual(testCase, sheet.State.Eps_Pl_Final, 0.02 * ones(51, 1));
verifyEqual(testCase, char(app.Edit_A2.Enable), 'off');
saved = fullfile(folder, 'roundtrip.sheet');
app.saveSheet(saved);
app.setSheet(normalizeSheet());
app.loadSheet(saved);
verifyEqual(testCase, app.getSheet(), sheet);

% Un dato non equilibrato viene respinto senza sostituire lo stato valido.
verifyError(testCase, @() app.importProfile([z, sigma + 10]), 'Coilset:UnbalancedStressProfile');
verifyEqual(testCase, app.getSheet(), sheet);
verifyError(testCase, @() app.importProfile([z(end:-1:1), sigma]), 'Coilset:InvalidStressProfile');
verifyEqual(testCase, app.getSheet(), sheet);
app.Edit_t.Value = 8;
verifyFalse(testCase, app.updatePlots());
verifyError(testCase, @() app.getSheet(), 'Coilset:SampledThicknessChanged');
[newSigma, newZ] = initialStressProfile(8, [-80 0 0]);
app.importProfile([newZ, newSigma]);
reimported = app.getSheet();
verifyEqual(testCase, reimported.Geo.t, 8);
verifyEqual(testCase, reimported.State.Sigma_Res, newSigma);
verifyTrue(testCase, app.updatePlots());
% I callback reali non attribuiscono a una misura la forma appena inventata.
app.Drop_Profile.Value = 'legendre';
app.Drop_Profile.ValueChangedFcn(app.Drop_Profile, []);
assumed = app.getSheet();
verifyEqual(testCase, assumed.Initial.Source, 'assumed');
app.Drop_Source.Value = 'measured';
app.Drop_Source.ValueChangedFcn(app.Drop_Source, []);
app.Edit_K0_Val.Value = -0.4;
app.Edit_K0_Val.ValueChangedFcn(app.Edit_K0_Val, []);
declared = app.getSheet();
verifyEqual(testCase, declared.Initial.Source, 'measured');
app.Edit_A2.Value = -90;
app.Edit_A2.ValueChangedFcn(app.Edit_A2, []);
modified = app.getSheet();
verifyEqual(testCase, modified.Initial.Source, 'assumed');
clear cleanup;
end

function testInvalidInputsClearPreviewAndBlockSave(testCase)
app = SheetSpecApp(normalizeSheet(), 'off');
cleanup = onCleanup(@() delete(app));
app.Drop_Profile.Value = 'legendre';
app.Edit_A2.Value = -1000;
verifyFalse(testCase, app.updatePlots());
verifyEqual(testCase, char(app.Btn_Save.Enable), 'off');
verifyEmpty(testCase, app.Ax_SigL.Children);
verifyEmpty(testCase, app.Ax_Coilset.Children);
verifyError(testCase, @() app.getSheet(), 'Coilset:InvalidSheet');
verifyError(testCase, @() app.saveSheet([tempname '.sheet']), 'Coilset:InvalidSheet');
app.Edit_A2.Value = -100;
verifyTrue(testCase, app.updatePlots());
app.Drop_Profile.Value = 'sampled';
verifyFalse(testCase, app.updatePlots());
verifyTrue(testCase, contains(app.Lbl_Validation.Text, 'IMPORT CSV'));
clear cleanup;
end

function testLegacyRequiresExplicitRelease(testCase)
sheet = normalizeSheet();
sheet = rmfield(sheet, {'Initial', 'SchemaVersion'});
sheet.Defects.Sig_Long = -100;
sheet.State.Sigma_Res(:) = 0;
app = SheetSpecApp(sheet, 'off');
cleanup = onCleanup(@() delete(app));
legacy = app.getSheet();
verifyEqual(testCase, legacy.Initial.Reference, 'legacy-loaded');
verifyEqual(testCase, legacy.State.Sigma_Res([1 end]), [100; -100]);
verifyEqual(testCase, char(app.Btn_Save.Enable), 'off');
verifyEqual(testCase, char(app.Btn_Release.Enable), 'on');
verifyEqual(testCase, char(app.Drop_Profile.Enable), 'off');
verifyError(testCase, @() app.saveSheet([tempname '.sheet']), 'Coilset:InitialStateNotFree');
app.releaseInitialState();
released = app.getSheet();
verifyEqual(testCase, released.Initial.Reference, 'free');
verifyEqual(testCase, released.State.Sigma_Res, zeros(51, 1), 'AbsTol', 1e-9);
verifyEqual(testCase, released.Defects.K0_Geo, sheet.Defects.K0_Geo - 100/(210000*3), 'AbsTol', 1e-12);
verifyEqual(testCase, char(app.Btn_Save.Enable), 'on');
verifyEqual(testCase, char(app.Btn_Release.Enable), 'off');
clear cleanup;
end

function testLegacyReplacementKeepsMeasuredCurvature(testCase)
sheet = withMemory();
sheet = rmfield(sheet, {'Initial', 'SchemaVersion'});
sheet.State.Sigma_Res = linspace(100, -100, 51)';
app = SheetSpecApp(sheet, 'off');
cleanup = onCleanup(@() delete(app));
app.Edit_A2.Value = -100;
verifyFalse(testCase, app.updatePlots());
pending = app.getSheet();
verifyEqual(testCase, pending.State.Sigma_Res, sheet.State.Sigma_Res);
verifyEqual(testCase, pending.Initial.Reference, 'legacy-loaded');
app.assumeProfile();
assumed = app.getSheet();
verifyEqual(testCase, assumed.Defects.K0_Geo, sheet.Defects.K0_Geo);
verifyEqual(testCase, assumed.State.Eps_Pl_Final, sheet.State.Eps_Pl_Final);
verifyEqual(testCase, assumed.State.Alpha_Final, sheet.State.Alpha_Final);
verifyEqual(testCase, assumed.State.Sigma_Res, initialStressProfile(6, [-100 0 0]));
verifyEqual(testCase, assumed.Initial.Source, 'assumed');
verifyEqual(testCase, assumed.Initial.Reference, 'free');
verifyTrue(testCase, app.updatePlots());
app.setSheet(sheet);
[sigma, z] = initialStressProfile(6, [-70 0 0]);
app.importProfile([z sigma]);
imported = app.getSheet();
verifyEqual(testCase, imported.Defects.K0_Geo, sheet.Defects.K0_Geo);
verifyEqual(testCase, imported.State.Eps_Pl_Final, sheet.State.Eps_Pl_Final);
verifyEqual(testCase, imported.Initial.Source, 'measured');
verifyEqual(testCase, imported.Initial.Reference, 'free');
clear cleanup;
end

function sheet = withMemory()
sheet = normalizeSheet();
sheet.State.Eps_Pl_Final = 0.02 * ones(51, 1);
sheet.State.Alpha_Final = linspace(-10, 10, 51)';
sheet.Initial.Memory = 'preserved';
sheet = normalizeSheet(sheet);
end

function cleanFiles(app, folder)
if isvalid(app), delete(app); end
% Solo i file creati dal test, senza cancellazione ricorsiva.
for name = {'stress.csv', 'roundtrip.sheet'}
    filename = fullfile(folder, name{1});
    if isfile(filename), delete(filename); end
end
if isfolder(folder), rmdir(folder); end
end
