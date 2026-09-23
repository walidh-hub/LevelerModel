function tests = test_app
tests = functiontests(localfunctions);
end

function testSimulationOptimizationAndSession(testCase)
app = LevelerApp('off');
cleanup = onCleanup(@() delete(app));
sheet = normalizeSheet();
sheet.Mat.Rm = 5000; % Il test UI deve avere punti ammissibili.
app.setSheet(sheet);
app.Edit_MaxX.Value = 1; app.Edit_MaxY.Value = 0.3;
app.selectIntermesh(0.3,0.1);
verifyTrue(testCase, app.CurrentDetailData.Metrics.Converged);
verifyEqual(testCase, app.Btn_ShowStress.Enable, matlab.lang.OnOffSwitchState.on);
options = struct('GridSize',3,'RefinementRounds',1,'MaxEvaluations',17, ...
    'ProgressFcn',@(~) true);
result = app.runOptimization(options);
verifyGreaterThan(testCase,numel(result.ParetoIndices),0);
verifyTrue(testCase,all(result.Feasible(result.ParetoIndices)));
app.openPareto();
explorer = app.ParetoWindow;
verifyTrue(testCase,isgraphics(explorer.UIFigure));
explorer.selectPoint(result.ParetoIndices(1));
verifyEqual(testCase,explorer.SelectedIndex,result.ParetoIndices(1));
explorer.LimitStress.Value = true;
explorer.MaxStress.Value = 0;
explorer.updateLimits();
if result.Objectives(explorer.SelectedIndex,1)>0
    verifyEqual(testCase,explorer.ApplyButton.Enable,matlab.lang.OnOffSwitchState.off);
end
explorer.LimitStress.Value = false;
explorer.updateLimits();
explorer.ApplyButton.ButtonPushedFcn(explorer.ApplyButton,[]);
verifyEqual(testCase,app.Edit_I_in.Value,result.Points(explorer.SelectedIndex,1));
verifyEqual(testCase,app.Edit_I_out.Value,result.Points(explorer.SelectedIndex,2));
filename = [tempname '.mat'];
deleteFile = onCleanup(@() delete(filename));
app.saveSession(filename);
app2 = LevelerApp('off');
cleanup2 = onCleanup(@() delete(app2));
app2.loadSession(filename);
verifyEqual(testCase,app2.GridResults.Objectives,result.Objectives);
verifyEqual(testCase,app2.CurrentSheetData,sheet);
verifyEqual(testCase,app2.Btn_Run.Enable,matlab.lang.OnOffSwitchState.on);
verifyEqual(testCase,app2.Edit_I_in.Value,app.Edit_I_in.Value);
% Cambiare macchina deve eliminare risultati e finestra Pareto obsoleti.
app.Edit_P.Value = 100;
app.Edit_P.ValueChangedFcn(app.Edit_P,[]);
verifyEmpty(testCase,app.GridResults);
verifyEmpty(testCase,app.ParetoWindow);
clear cleanup2 deleteFile cleanup;
end

function testCancelledResultsAreSafe(testCase)
app = LevelerApp('off'); cleanup = onCleanup(@() delete(app));
app.setSheet(normalizeSheet());
r = app.runOptimization(struct('GridSize',2,'MaxEvaluations',4,'ProgressFcn',@(~) false));
verifyTrue(testCase,r.Cancelled);
verifyEqual(testCase,r.EvaluationCount,0);
verifyEmpty(testCase,app.CurrentDetailData);
verifyEqual(testCase,app.Btn_Pareto.Enable,matlab.lang.OnOffSwitchState.off);
verifyEqual(testCase,app.Btn_Run.Enable,matlab.lang.OnOffSwitchState.on);
clear cleanup;
end

function testSuiteAndDetailWindows(testCase)
suite = LevelerSuite('off'); cleanupSuite = onCleanup(@() delete(suite));
verifyEqual(testCase,suite.BtnGen.Text,'1. SHEET GENERATOR');
app = LevelerApp('off'); cleanup = onCleanup(@() delete(app));
app.setSheet(normalizeSheet()); app.selectIntermesh(0,0);
app.Btn_ShowStress.ButtonPushedFcn(app.Btn_ShowStress,[]);
window = findall(groot,'Name','Stress Analysis by Roller');
profile = findall(window,'Tag','ExitResidualStressProfile');
verifyEqual(testCase,profile.XData(:),app.CurrentDetailData.Sigma_Res(:));
app.Btn_ShowHysteresis.ButtonPushedFcn(app.Btn_ShowHysteresis,[]);
verifyNotEmpty(testCase,findall(groot,'Name','Interactive Hysteresis Cycle'));
clear cleanup cleanupSuite;
end

function testRunButtonAndProgressDialog(testCase)
app = LevelerApp('on'); cleanup = onCleanup(@() delete(app));
app.setSheet(normalizeSheet());
app.Btn_Run.ButtonPushedFcn(app.Btn_Run,[]);
dialog = findall(groot,'Name','Simulation Settings');
cleanupDialog = onCleanup(@() delete(dialog(isgraphics(dialog))));
grid = findall(dialog,'Tag','GridPoints'); grid.Value = 2;
refine = findall(dialog,'Tag','RefinementRounds'); refine.Value = 0;
budget = findall(dialog,'Tag','MaxEvaluations'); budget.Value = 4;
start = findall(dialog,'Tag','StartAnalysis');
start.ButtonPushedFcn(start,[]);
verifyFalse(testCase,isgraphics(dialog));
verifyEqual(testCase,app.GridResults.EvaluationCount,4);
verifyEqual(testCase,char(app.Btn_Run.Enable),'on');
clear cleanupDialog cleanup;
end

function testUnsimulatedSessionRoundtrip(testCase)
app = LevelerApp('off'); cleanup = onCleanup(@() delete(app));
app.setSheet(normalizeSheet());
app.Edit_I_in.Value = 2; app.Edit_I_out.Value = 0.2;
filename = [tempname '.mat']; deleteFile = onCleanup(@() delete(filename));
app.saveSession(filename);
app.selectIntermesh(0,0);
app.loadSession(filename);
verifyEmpty(testCase,app.CurrentDetailData);
verifyEmpty(testCase,app.GridResults);
verifyEqual(testCase,app.Edit_I_in.Value,2);
verifyEqual(testCase,app.Edit_I_out.Value,0.2);
clear deleteFile cleanup;
end
