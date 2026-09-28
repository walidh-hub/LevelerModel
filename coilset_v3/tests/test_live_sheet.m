function tests = test_live_sheet
%TEST_LIVE_SHEET Collegamento reale fra controlli Sheet e processo.
% Le finestre restano nascoste; il kernel sintetico limita il costo dei test
% di ottimizzazione senza nascondere il ciclo di eventi delle due app.
tests = functiontests(localfunctions);
end

function setupOnce(testCase)
folder = fileparts(fileparts(mfilename('fullpath')));
testCase.TestData.PreviousPath = path;
addpath(folder, '-begin');
end

function teardownOnce(testCase)
path(testCase.TestData.PreviousPath);
end

function testValidEditsInvalidateResultsWithoutStartingCalculation(testCase)
source = SheetSpecApp(sheetWithMemory(), 'off');
app = LevelerApp('off');
cleanup = onCleanup(@() closeApps(app, source));
app.ConnectLiveSheet(source);
verifyTrue(testCase, app.Check_Live.Value);
verifyTrue(testCase, app.LiveSheetValid);
verifyEqual(testCase, app.LiveSheetApp, source);
verifyGreen(testCase, app.Lamp_Live);
verifyEqual(testCase, app.CurrentSheetData, source.getSheet());

setOpenRollBounds(app);
result = app.runOptimization(smallGridOptions());
verifyEqual(testCase, result.EvaluationCount, 4);
verifyNotEmpty(testCase, app.GridResults);
verifyNotEmpty(testCase, app.CurrentDetailData);
app.openPareto();
verifyNotEmpty(testCase, app.ParetoWindow);
explorer = app.ParetoWindow;

source.Edit_E.Value = 205000;
source.Edit_E.ValueChangedFcn(source.Edit_E, []);
verifyEqual(testCase, app.CurrentSheetData.Mat.E, 205000);
verifyEmpty(testCase, app.GridResults);
verifyEmpty(testCase, app.CurrentDetailData);
verifyEqual(testCase, app.ParetoWindow, explorer);
verifyEmpty(testCase, explorer.Result.Points);
verifyEqual(testCase, char(app.Btn_Run.Enable), 'on');
verifyEqual(testCase, char(app.Btn_Simulate.Enable), 'on');
verifyEqual(testCase, char(app.Btn_ShowStress.Enable), 'on');
verifyEqual(testCase, char(app.Btn_ShowHysteresis.Enable), 'on');
clear cleanup;
end

function testProviderFailureRollsBackToggleWithoutLosingResults(testCase)
app = LevelerApp('off', @failingLiveProvider);
cleanup = onCleanup(@() closeApps(app));
sheet = sheetWithMemory();
app.setSheet(sheet);
setOpenRollBounds(app);
result = app.runOptimization(smallGridOptions());
detail = app.CurrentDetailData;
verifyNotEmpty(testCase, detail);

app.Check_Live.Value = true;
verifyError(testCase, @() app.Check_Live.ValueChangedFcn(app.Check_Live, []), ...
    'Leveler:TestLiveProviderError');
verifyFalse(testCase, app.Check_Live.Value);
verifyFalse(testCase, app.LiveSheetValid);
verifyRed(testCase, app.Lamp_Live);
verifyEqual(testCase, char(app.Btn_LoadSheet.Enable), 'on');
verifyEqual(testCase, char(app.Btn_Run.Enable), 'on');
verifyEqual(testCase, char(app.Btn_Simulate.Enable), 'on');
verifyEqual(testCase, app.CurrentSheetData, sheet);
verifyEqual(testCase, app.GridResults, result);
verifyEqual(testCase, app.CurrentDetailData, detail);
clear cleanup;
end

function testProfileAndPlasticMemoryFollowBothHardeningLaws(testCase)
sheet = sheetWithMemory();
source = SheetSpecApp(sheet, 'off');
app = LevelerApp('off');
cleanup = onCleanup(@() closeApps(app, source));
app.ConnectLiveSheet(source);
verifyEqual(testCase, app.CurrentSheetData.State, sheet.State);

source.Edit_A2.Value = -55;
source.Edit_A3.Value = 8;
source.Edit_A4.Value = 12;
source.Edit_K0_Val.Value = 0.3;
verifyTrue(testCase, source.updatePlots());
edited = source.getSheet();
verifyEqual(testCase, app.CurrentSheetData, edited);
verifyEqual(testCase, edited.State.Sigma_Res, initialStressProfile(6, [-55 8 12]));
verifyEqual(testCase, edited.State.Alpha_Final, sheet.State.Alpha_Final);
verifyEqual(testCase, edited.State.Eps_Pl_Final, sheet.State.Eps_Pl_Final);
verifyEqual(testCase, edited.Defects.K0_Geo, 0.3e-3);
verifyEmpty(testCase, app.CurrentDetailData);

source.Drop_Model.Value = 'Hollomon';
source.Edit_K_hol.Value = 1100;
source.Edit_n_hol.Value = 0.23;
verifyTrue(testCase, source.updatePlots());
verifyEqual(testCase, app.CurrentSheetData.Mat.Model, 'Hollomon');
verifyEqual(testCase, app.CurrentSheetData.Mat.K_hol, 1100);
verifyEqual(testCase, app.CurrentSheetData.Mat.n_hol, 0.23);
verifyEqual(testCase, app.CurrentSheetData.Mat.H_iso, 0);
verifyEqual(testCase, app.CurrentSheetData.State, edited.State);

source.Drop_Model.Value = 'Linear';
source.Edit_Hiso.Value = 1500;
verifyTrue(testCase, source.updatePlots());
verifyEqual(testCase, app.CurrentSheetData.Mat.Model, 'Linear');
verifyEqual(testCase, app.CurrentSheetData.Mat.H_iso, 1500);
verifyEqual(testCase, app.CurrentSheetData.State, edited.State);
clear cleanup;
end

function testInvalidControlsBlockCalculationAndRecover(testCase)
source = SheetSpecApp(sheetWithMemory(), 'off');
app = LevelerApp('off');
cleanup = onCleanup(@() closeApps(app, source));
app.ConnectLiveSheet(source);
snapshot = app.CurrentSheetData;
source.Edit_Rm.Value = source.Edit_Sy.Value - 1;
verifyFalse(testCase, source.updatePlots());
verifyTrue(testCase, app.Check_Live.Value);
verifyFalse(testCase, app.LiveSheetValid);
verifyRed(testCase, app.Lamp_Live);
verifyEqual(testCase, app.CurrentSheetData, snapshot);
verifyEqual(testCase, char(app.Btn_Run.Enable), 'off');
verifyEqual(testCase, char(app.Btn_Simulate.Enable), 'off');
verifyError(testCase, @() app.runOptimization(smallGridOptions()), ...
    'Leveler:LiveSheetUnavailable');
verifyError(testCase, @() app.selectIntermesh(-2, -1), ...
    'Leveler:LiveSheetUnavailable');

source.Edit_Rm.Value = 5000;
verifyTrue(testCase, source.updatePlots());
verifyTrue(testCase, app.LiveSheetValid);
verifyGreen(testCase, app.Lamp_Live);
verifyEqual(testCase, app.CurrentSheetData.Mat.Rm, 5000);
verifyEqual(testCase, char(app.Btn_Run.Enable), 'on');
verifyEqual(testCase, char(app.Btn_Simulate.Enable), 'on');
verifyEmpty(testCase, app.CurrentDetailData);
clear cleanup;
end

function testLegacySheetNeedsExplicitRelease(testCase)
sheet = normalizeSheet();
source = SheetSpecApp(sheet, 'off');
app = LevelerApp('off');
cleanup = onCleanup(@() closeApps(app, source));
app.ConnectLiveSheet(source);
snapshot = app.CurrentSheetData;
legacy = rmfield(sheet, {'SchemaVersion', 'Initial'});
legacy.Defects.Sig_Long = -100;
source.setSheet(legacy);
verifyFalse(testCase, app.LiveSheetValid);
verifyRed(testCase, app.Lamp_Live);
verifyEqual(testCase, app.CurrentSheetData, snapshot);
verifyError(testCase, @() app.runOptimization(smallGridOptions()), ...
    'Leveler:LiveSheetUnavailable');

source.releaseInitialState();
verifyTrue(testCase, app.LiveSheetValid);
verifyGreen(testCase, app.Lamp_Live);
verifyEqual(testCase, app.CurrentSheetData, source.getSheet());
verifyEqual(testCase, app.CurrentSheetData.Initial.Reference, 'free');
clear cleanup;
end

function testSourceClosureRequiresReconnectOrDisconnect(testCase)
source = SheetSpecApp(sheetWithMemory(), 'off');
replacement = SheetSpecApp(normalizeSheet(), 'off');
app = LevelerApp('off');
cleanup = onCleanup(@() closeApps(app, source, replacement));
app.ConnectLiveSheet(source);
snapshot = app.CurrentSheetData;
source.ControlFigure.CloseRequestFcn(source.ControlFigure, []);
verifyTrue(testCase, app.Check_Live.Value);
verifyFalse(testCase, app.LiveSheetValid);
verifyRed(testCase, app.Lamp_Live);
verifyEqual(testCase, app.CurrentSheetData, snapshot);
verifyError(testCase, @() app.selectIntermesh(-2, -1), ...
    'Leveler:LiveSheetUnavailable');
app.ConnectLiveSheet(replacement);
verifyTrue(testCase, app.LiveSheetValid);
verifyEqual(testCase, app.CurrentSheetData, replacement.getSheet());
verifyGreen(testCase, app.Lamp_Live);
clear cleanup;
end

function testDisconnectKeepsLastValidSnapshot(testCase)
source = SheetSpecApp(sheetWithMemory(), 'off');
app = LevelerApp('off');
cleanup = onCleanup(@() closeApps(app, source));
app.ConnectLiveSheet(source);
source.Edit_E.Value = 200000;
verifyTrue(testCase, source.updatePlots());
snapshot = source.getSheet();
app.disconnectLiveSheet();
verifyFalse(testCase, app.Check_Live.Value);
verifyRed(testCase, app.Lamp_Live);
verifyEqual(testCase, app.CurrentSheetData, snapshot);
source.Edit_E.Value = 190000;
verifyTrue(testCase, source.updatePlots());
verifyEqual(testCase, app.CurrentSheetData, snapshot);
verifyEqual(testCase, char(app.Btn_Run.Enable), 'on');
verifyEqual(testCase, char(app.Btn_Simulate.Enable), 'on');
app.ConnectLiveSheet();
verifyEqual(testCase, app.LiveSheetApp, source);
verifyEqual(testCase, app.CurrentSheetData.Mat.E, 190000);
verifyGreen(testCase, app.Lamp_Live);
clear cleanup;
end

function testOptimizationUsesImmutableSnapshotAndQueuesLiveEdits(testCase)
source = SheetSpecApp(sheetWithMemory(), 'off');
app = LevelerApp('off');
cleanup = onCleanup(@() closeApps(app, source));
app.ConnectLiveSheet(source);
setOpenRollBounds(app);
snapshot = app.CurrentSheetData;
seenE = [];
changed = false;
options = smallGridOptions();
options.KernelFcn = @recordKernel;
options.ProgressFcn = @editDuringRun;
result = app.runOptimization(options);
verifyTrue(testCase, changed);
verifyEqual(testCase, result.EvaluationCount, 4);
verifyEqual(testCase, result.Base.E, snapshot.Mat.E);
verifyEqual(testCase, seenE, repmat(snapshot.Mat.E, 4, 1));
verifyEqual(testCase, app.CurrentSheetData.Mat.E, 200000);
verifyEqual(testCase, app.CurrentSheetData.State, snapshot.State);
verifyEmpty(testCase, app.GridResults);
verifyEmpty(testCase, app.CurrentDetailData);
verifyTrue(testCase, app.LiveSheetValid);
verifyEqual(testCase, char(app.Btn_Run.Enable), 'on');
clear cleanup;

    function metrics = recordKernel(p)
        seenE(end + 1, 1) = p.E;
        metrics = constantKernel(p);
    end

    function keepGoing = editDuringRun(~)
        if ~changed
            changed = true;
            source.Edit_E.Value = 200000;
            verifyTrue(testCase, source.updatePlots());
            % La lamiera del run non si modifica mentre il kernel la usa.
            verifyEqual(testCase, app.CurrentSheetData, snapshot);
        end
        keepGoing = true;
    end
end

function testSetSheetAndSessionRestoreUseSnapshotMode(testCase)
source = SheetSpecApp(sheetWithMemory(), 'off');
app = LevelerApp('off');
restored = LevelerApp('off');
filename = [tempname '.mat'];
cleanup = onCleanup(@() closeAppsAndFile(filename, app, source, restored));
app.ConnectLiveSheet(source);
app.saveSession(filename);
restored.ConnectLiveSheet(source);
restored.loadSession(filename);
verifyFalse(testCase, restored.Check_Live.Value);
verifyRed(testCase, restored.Lamp_Live);
verifyEqual(testCase, restored.CurrentSheetData, app.CurrentSheetData);
source.Edit_E.Value = 200000;
verifyTrue(testCase, source.updatePlots());
verifyEqual(testCase, app.CurrentSheetData.Mat.E, 200000);
verifyEqual(testCase, restored.CurrentSheetData.Mat.E, 210000);

replacement = normalizeSheet();
replacement.Geo.W = 1200;
app.setSheet(replacement);
verifyFalse(testCase, app.Check_Live.Value);
verifyEqual(testCase, app.CurrentSheetData, replacement);
source.Edit_W.Value = 1800;
verifyTrue(testCase, source.updatePlots());
verifyEqual(testCase, app.CurrentSheetData, replacement);
clear cleanup;
end

function testRunAndSaveRereadControlsWithoutAnEvent(testCase)
source = SheetSpecApp(sheetWithMemory(), 'off');
app = LevelerApp('off');
filename = [tempname '.mat'];
cleanup = onCleanup(@() closeAppsAndFile(filename, app, source));
app.ConnectLiveSheet(source);
source.Edit_E.Value = 200000; % Le assegnazioni da script non emettono eventi UI.
verifyEqual(testCase, app.CurrentSheetData.Mat.E, 210000);
app.saveSession(filename);
saved = load(filename, '-mat');
verifyEqual(testCase, saved.Session.Sheet.Mat.E, 200000);
verifyEqual(testCase, app.CurrentSheetData.Mat.E, 200000);

source.Edit_E.Value = 190000;
verifyEqual(testCase, app.CurrentSheetData.Mat.E, 200000);
setOpenRollBounds(app);
result = app.runOptimization(smallGridOptions());
verifyEqual(testCase, result.Base.E, 190000);
verifyEqual(testCase, app.CurrentSheetData.Mat.E, 190000);
verifyEqual(testCase, app.CurrentDetailData.p.E, 190000);
clear cleanup;
end

function testDeletingProcessKeepsSourceAndDetachesListeners(testCase)
source = SheetSpecApp(sheetWithMemory(), 'off');
app = LevelerApp('off');
cleanup = onCleanup(@() closeApps(app, source));
app.ConnectLiveSheet(source);
delete(app);
verifyTrue(testCase, isvalid(source));
verifyTrue(testCase, isgraphics(source.ControlFigure));
verifyTrue(testCase, isgraphics(source.GraphFigure));
lastwarn('');
source.Edit_E.Value = 200000;
verifyTrue(testCase, source.updatePlots());
[warningMessage, warningID] = lastwarn;
verifyEmpty(testCase, warningMessage);
verifyEmpty(testCase, warningID);
sheet = source.getSheet();
verifyEqual(testCase, sheet.Mat.E, 200000);
clear cleanup;
end

function testClosedSuiteAllowsStandaloneLiveEditor(testCase)
suite = LevelerSuite('off');
suite.openSimulator();
app = suite.ProcessApp;
cleanup = onCleanup(@() closeApps(app, suite));
delete(suite);
verifyTrue(testCase, isvalid(app));
verifyTrue(testCase, isgraphics(app.UIFigure));
verifyEmpty(testCase, LevelerSuite.liveEditor(suite));
app.ConnectLiveSheet();
source = app.LiveSheetApp;
cleanupSource = onCleanup(@() closeApps(source));
verifyClass(testCase, source, 'SheetSpecApp');
verifyTrue(testCase, app.LiveSheetValid);
verifyGreen(testCase, app.Lamp_Live);
source.Edit_E.Value = 200000;
verifyTrue(testCase, source.updatePlots());
verifyEqual(testCase, app.CurrentSheetData.Mat.E, 200000);
app.disconnectLiveSheet();
app.ConnectLiveSheet();
verifyEqual(testCase, app.LiveSheetApp, source);
clear cleanupSource cleanup;
end

function testSuiteReusesWindowsAndProviderReconnects(testCase)
suite = LevelerSuite('off');
cleanup = onCleanup(@() closeSuiteAndChildren(suite));
suite.openGenerator();
source = suite.SheetApp;
source.ControlFigure.Visible = 'off'; source.GraphFigure.Visible = 'off';
suite.openGenerator();
verifyEqual(testCase, suite.SheetApp, source);
suite.openSimulator();
app = suite.ProcessApp; app.UIFigure.Visible = 'off';
suite.openSimulator();
verifyEqual(testCase, suite.ProcessApp, app);
app.Check_Live.Value = true;
app.Check_Live.ValueChangedFcn(app.Check_Live, []);
verifyEqual(testCase, app.LiveSheetApp, source);
verifyTrue(testCase, app.LiveSheetValid);
source.Edit_E.Value = 200000;
verifyTrue(testCase, source.updatePlots());
verifyEqual(testCase, app.CurrentSheetData.Mat.E, 200000);

delete(source);
verifyFalse(testCase, app.LiveSheetValid);
suite.openGenerator();
replacement = suite.SheetApp;
replacement.ControlFigure.Visible = 'off'; replacement.GraphFigure.Visible = 'off';
app.ConnectLiveSheet();
verifyEqual(testCase, app.LiveSheetApp, replacement);
verifyTrue(testCase, app.LiveSheetValid);
verifyGreen(testCase, app.Lamp_Live);
clear cleanup;
end

function sheet = sheetWithMemory()
sheet = normalizeSheet();
sheet.Mat.Rm = 5000;
sheet.Defects.K0_Geo = 0;
sheet.Initial.ProfileType = 'legendre';
sheet.Initial.Coefficients = [-40 5 10];
sheet.State.Sigma_Res = initialStressProfile(sheet.Geo.t, sheet.Initial.Coefficients);
sheet.State.Alpha_Final = linspace(-10, 10, 51)';
sheet.State.Eps_Pl_Final = 0.02 * ones(51, 1);
sheet.Initial.Memory = 'preserved';
sheet = normalizeSheet(sheet);
end

function options = smallGridOptions()
options = struct('GridSize', 2, 'RefinementRounds', 0, ...
    'MaxEvaluations', 4, 'KernelFcn', @constantKernel, 'ProgressFcn', @(~) true);
end

function metrics = constantKernel(~)
metrics = struct('Residual_Stress_RMS', 5, 'Curvature', 0, ...
    'Max_Total_Stress', 100, 'Converged', true,'Plastic_Work_Per_Length',0);
end

function source = failingLiveProvider()
source = []; %#ok<NASGU>
error('Leveler:TestLiveProviderError', 'Errore intenzionale di apertura della sorgente Live.');
end

function setOpenRollBounds(app)
app.Edit_MinX.Value = -4; app.Edit_MaxX.Value = -2;
app.Edit_MinY.Value = -2; app.Edit_MaxY.Value = -1;
end

function verifyGreen(testCase, lamp)
verifyGreaterThan(testCase, lamp.Color(2), lamp.Color(1));
end

function verifyRed(testCase, lamp)
verifyGreaterThan(testCase, lamp.Color(1), lamp.Color(2));
end

function closeApps(varargin)
for k = 1:nargin
    app = varargin{k};
    if ~isempty(app) && isvalid(app), delete(app); end
end
end

function closeAppsAndFile(filename, varargin)
closeApps(varargin{:});
if isfile(filename), delete(filename); end
end

function closeSuiteAndChildren(suite)
if ~isvalid(suite), return; end
closeApps(suite.ProcessApp, suite.SheetApp, suite);
end
