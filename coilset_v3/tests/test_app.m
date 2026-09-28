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
verifyEqual(testCase,[app.Edit_I_in.Value app.Edit_I_out.Value], ...
    result.Points(explorer.SelectedIndex,:));
% Selezioni successive nel Pareto e nelle mappe condividono un solo campione.
indices = find(result.Feasible);
explorer.selectPoint(indices(end));
verifyEqual(testCase,[app.CurrentDetailData.p.I_in app.CurrentDetailData.p.I_out], ...
    result.Points(indices(end),:));
markers = findall(explorer.Axes,'Tag','ParetoSelection');
verifyNumElements(testCase,markers,1);
for ax = [app.Ax_StressMap app.Ax_CurvMap app.Ax_EnergyMap]
    marker = findall(ax,'Tag','OptimizationSelection');
    verifyNumElements(testCase,marker,1);
    verifyEqual(testCase,[marker.XData marker.YData],result.Points(indices(end),:));
end
app.selectIntermesh(result.Points(indices(1),1),result.Points(indices(1),2));
verifyEqual(testCase,explorer.SelectedIndex,indices(1));
app.openPareto(); explorer = app.ParetoWindow;
verifyEqual(testCase,explorer.SelectedIndex,indices(1));
verifyEqual(testCase,[app.Edit_I_in.Value app.Edit_I_out.Value],result.Points(indices(1),:));
% Scrivere nuovi input senza simulare non deve cambiare il risultato scelto.
app.Edit_I_in.Value = result.Points(indices(end),1);
app.Edit_I_out.Value = result.Points(indices(end),2);
app.openPareto(); explorer = app.ParetoWindow;
verifyEqual(testCase,explorer.SelectedIndex,indices(1));
app.selectIntermesh(0.1234567,0.07654321); % Calcolo manuale fuori dal campione.
verifyEmpty(testCase,explorer.SelectedIndex);
verifyEmpty(testCase,findall(explorer.Axes,'Tag','ParetoSelection'));
explorer.selectPoint(indices(end));
verifyEqual(testCase,[app.Edit_I_in.Value app.Edit_I_out.Value],result.Points(indices(end),:));
explorer.LimitStress.Value = true;
explorer.MaxStress.Value = 0;
explorer.updateLimits();
if result.Objectives(explorer.SelectedIndex,1)>0
    % Anche un punto oltrelimite resta ispezionabile nelle due finestre.
    verifyEqual(testCase,explorer.ApplyButton.Enable,matlab.lang.OnOffSwitchState.on);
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
% Anche il riferimento della storia costitutiva deve corrispondere alla lamiera.
loaded = load(filename,'-mat'); Session = loaded.Session;
Session.Results.Base.Initial_Kappa = sheet.Defects.K0_Geo+0.001;
save(filename,'Session','-mat');
verifyError(testCase,@() app2.loadSession(filename),'Leveler:SessionMismatch');
verifyEqual(testCase,app2.GridResults.Objectives,result.Objectives);
% Cambiare macchina invalida i dati, mantenendo aperta la finestra Pareto.
app.Edit_P.Value = 100;
app.Edit_P.ValueChangedFcn(app.Edit_P,[]);
verifyEmpty(testCase,app.GridResults);
verifyEqual(testCase,app.ParetoWindow,explorer);
verifyEmpty(testCase,explorer.Result.Points);
verifyEmpty(testCase,explorer.SelectedIndex);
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

function testObjectiveMapFailureMarkers(testCase)
app = LevelerApp('off'); cleanup = onCleanup(@() delete(app));
app.setSheet(normalizeSheet());
app.Edit_MinX.Value = 0; app.Edit_MaxX.Value = 1;
app.Edit_MinY.Value = 0; app.Edit_MaxY.Value = 1;
options = struct('GridSize',3,'RefinementRounds',0,'MaxEvaluations',9, ...
    'KernelFcn',@markerKernel,'ProgressFcn',@(~) true);
result = app.runOptimization(options);
verifyEqual(testCase,result.Status{2},'stress_limit');
verifyTrue(testCase,all(result.Fail(:)));
verifyMapMarkers(testCase,app,result,1,7,1);
options.ProgressFcn = @(state) state.EvaluationCount < 3;
result = app.runOptimization(options);
verifyTrue(testCase,result.Cancelled);
verifyEqual(testCase,result.GridEvaluationCount,3);
verifyMapMarkers(testCase,app,result,1,1,1);
clear cleanup;
end

function verifyMapMarkers(testCase,app,result,expectedX,expectedNotConverged,expectedO)
for ax = [app.Ax_StressMap app.Ax_CurvMap app.Ax_EnergyMap]
    x = findall(ax,'Tag','OptimizationStressLimit');
    n = findall(ax,'Tag','OptimizationNotConverged');
    o = findall(ax,'Tag','OptimizationOtherFailure');
    verifyNumElements(testCase,x,1);
    verifyNumElements(testCase,n,1);
    verifyNumElements(testCase,o,1);
    verifyNumElements(testCase,x.XData,expectedX);
    verifyNumElements(testCase,n.XData,expectedNotConverged);
    verifyNumElements(testCase,o.XData,expectedO);
    statuses = result.Status(1:result.GridEvaluationCount);
    stressIndices = find(strcmp(statuses,'stress_limit'));
    nonConvergedIndices = find(strcmp(statuses,'not_converged'));
    otherIndices = setdiff(1:result.GridEvaluationCount, ...
        [stressIndices(:);nonConvergedIndices(:)]);
    verifyEqual(testCase,[x.XData(:) x.YData(:)],result.Points(stressIndices,:));
    verifyEqual(testCase,[n.XData(:) n.YData(:)],result.Points(nonConvergedIndices,:));
    verifyEqual(testCase,[o.XData(:) o.YData(:)],result.Points(otherIndices,:));
end
end

function metrics = markerKernel(p)
metrics = struct('Residual_Stress_RMS',10,'Curvature',0.001, ...
    'Max_Total_Stress',100,'Converged',false,'Plastic_Work_Per_Length',0);
if p.I_in == 0 && p.I_out == 0.5
    metrics.Converged = true;
    metrics.Max_Total_Stress = p.Rm + 1;
elseif p.I_in == 0 && p.I_out == 0
    % La mancata convergenza resta la causa principale anche se il picco e alto.
    metrics.Max_Total_Stress = p.Rm + 1;
elseif p.I_in == 0 && p.I_out == 1
    error('Leveler:TestFailure','Errore intenzionale per verificare la O.');
end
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

function testGradientSettingsAndSessionRoundtrip(testCase)
app = LevelerApp('on'); cleanup = onCleanup(@() delete(app));
sheet = normalizeSheet(); sheet.Defects.K0_Geo = 0;
app.setSheet(sheet);
app.Edit_MinX.Value = -6; app.Edit_MaxX.Value = -2;
app.Edit_MinY.Value = -2; app.Edit_MaxY.Value = -1;
app.Btn_Run.ButtonPushedFcn(app.Btn_Run,[]);
dialog = findall(groot,'Name','Simulation Settings');
cleanupDialog = onCleanup(@() delete(dialog(isgraphics(dialog))));
check = findall(dialog,'Tag','GradientEnabled');
iterations = findall(dialog,'Tag','GradientMaxIterations');
tolerance = findall(dialog,'Tag','GradientTolerance');
initialStep = findall(dialog,'Tag','GradientInitialStep');
minimumStep = findall(dialog,'Tag','GradientStepTolerance');
fields = [iterations tolerance initialStep minimumStep];
verifyFalse(testCase,check.Value);
for field = fields, verifyEqual(testCase,char(field.Enable),'off'); end
check.Value = true; check.ValueChangedFcn(check,[]);
for field = fields, verifyEqual(testCase,char(field.Enable),'on'); end
check.Value = false; check.ValueChangedFcn(check,[]);
for field = fields, verifyEqual(testCase,char(field.Enable),'off'); end
check.Value = true; check.ValueChangedFcn(check,[]);
iterations.Value = 2; tolerance.Value = 2e-5;
initialStep.Value = 5; minimumStep.Value = 0.02;
grid = findall(dialog,'Tag','GridPoints'); grid.Value = 2;
refine = findall(dialog,'Tag','RefinementRounds'); refine.Value = 0;
budget = findall(dialog,'Tag','MaxEvaluations'); budget.Value = 12;
start = findall(dialog,'Tag','StartAnalysis'); start.ButtonPushedFcn(start,[]);
verifyFalse(testCase,isgraphics(dialog));
options = app.GridResults.Options;
verifyTrue(testCase,options.GradientEnabled);
verifyEqual(testCase,options.GradientMaxIterations,2);
verifyEqual(testCase,options.GradientTolerance,2e-5);
verifyEqual(testCase,options.GradientInitialStep,0.05);
verifyEqual(testCase,options.GradientStepTolerance,0.0002,'AbsTol',eps);
verifyLessThanOrEqual(testCase,app.GridResults.EvaluationCount,12);

% Le percentuali dell'UI e le frazioni del solver restano coerenti anche
% quando le impostazioni vengono riprese da una sessione salvata.
filename = [tempname '.mat']; deleteFile = onCleanup(@() delete(filename));
app.saveSession(filename);
app2 = LevelerApp('on'); cleanup2 = onCleanup(@() delete(app2));
app2.loadSession(filename);
verifyEqual(testCase,app2.GridResults.Options,options);
app2.Btn_Run.ButtonPushedFcn(app2.Btn_Run,[]);
dialog2 = findall(groot,'Name','Simulation Settings');
cleanupDialog2 = onCleanup(@() delete(dialog2(isgraphics(dialog2))));
check2 = findall(dialog2,'Tag','GradientEnabled');
initialStep2 = findall(dialog2,'Tag','GradientInitialStep');
minimumStep2 = findall(dialog2,'Tag','GradientStepTolerance');
iterations2 = findall(dialog2,'Tag','GradientMaxIterations');
tolerance2 = findall(dialog2,'Tag','GradientTolerance');
verifyTrue(testCase,check2.Value);
verifyEqual(testCase,char(iterations2.Enable),'on');
verifyEqual(testCase,iterations2.Value,2);
verifyEqual(testCase,tolerance2.Value,2e-5);
verifyEqual(testCase,initialStep2.Value,5);
verifyEqual(testCase,minimumStep2.Value,0.02,'AbsTol',eps);
% Spegnere il gradiente deve disattivare anche la relazione fra i passi:
% questi valori rimangono memorizzati ma non partecipano al calcolo.
minimumStep2.Value = 20;
check2.Value = false; check2.ValueChangedFcn(check2,[]);
start2 = findall(dialog2,'Tag','StartAnalysis'); start2.ButtonPushedFcn(start2,[]);
verifyFalse(testCase,isgraphics(dialog2));
verifyFalse(testCase,app2.GridResults.Options.GradientEnabled);
verifyEqual(testCase,app2.GridResults.Options.GradientStepTolerance,0.2);
verifyEqual(testCase,app2.GridResults.EvaluationCount,4);
clear cleanupDialog2 cleanup2 deleteFile cleanupDialog cleanup;
end

function testUnsimulatedSessionRoundtrip(testCase)
app = LevelerApp('off'); cleanup = onCleanup(@() delete(app));
app.setSheet(normalizeSheet());
app.Edit_I_in.Value = 2; app.Edit_I_out.Value = 0.2;
app.Edit_L_before.Value = 135; app.Edit_L_after.Value = 75;
filename = [tempname '.mat']; deleteFile = onCleanup(@() delete(filename));
app.saveSession(filename);
app.selectIntermesh(0,0);
app.Edit_L_before.Value = 90; app.Edit_L_after.Value = 90;
app.loadSession(filename);
verifyEmpty(testCase,app.CurrentDetailData);
verifyEmpty(testCase,app.GridResults);
verifyEqual(testCase,app.Edit_I_in.Value,2);
verifyEqual(testCase,app.Edit_I_out.Value,0.2);
verifyEqual(testCase,app.Edit_L_before.Value,135);
verifyEqual(testCase,app.Edit_L_after.Value,75);
clear deleteFile cleanup;
end

function testChangingClampLengthInvalidatesDisplayedPoint(testCase)
app = LevelerApp('off'); cleanup = onCleanup(@() delete(app));
app.setSheet(normalizeSheet());
app.selectIntermesh(0,0);
verifyNotEmpty(testCase,app.CurrentDetailData);
app.Edit_L_after.Value = app.Edit_L_after.Value+25;
app.Edit_L_after.ValueChangedFcn(app.Edit_L_after,[]);
verifyEmpty(testCase,app.CurrentDetailData);
verifyEqual(testCase,app.Edit_L_after.Value,115);
clear cleanup;
end

function testOpenRollOptimizationKeepsInitialResiduals(testCase)
app = LevelerApp('off'); cleanup = onCleanup(@() delete(app));
sheet = normalizeSheet();
sheet.Defects.K0_Geo = 0; % Traiettoria piana certamente contenuta nel varco.
sheet.Initial.ProfileType = 'legendre';
sheet.Initial.Coefficients = [-100 0 0];
sheet.State.Sigma_Res = initialStressProfile(sheet.Geo.t,[-100 0 0]);
sheet = normalizeSheet(sheet);
app.setSheet(sheet);
app.Edit_MinX.Value = -6; app.Edit_MaxX.Value = -2;
app.Edit_MinY.Value = -2; app.Edit_MaxY.Value = -1;
result = app.runOptimization(struct('GridSize',2,'RefinementRounds',0, ...
    'MaxEvaluations',4,'ProgressFcn',@(~) true));
initial = diagnoseInitialStress(sheet.State.Sigma_Res,sheet.Geo.t);
verifyTrue(testCase,all(result.Feasible));
verifyEqual(testCase,result.Objectives(:,1),repmat(initial.RMS,4,1),'AbsTol',1e-8);
verifyEqual(testCase,result.Objectives(:,2),zeros(4,1),'AbsTol',1e-10);
verifyEqual(testCase,app.CurrentSheetData,sheet);
verifyTrue(testCase,contains(app.Lbl_Result.Text,'RMS'));
clear cleanup;
end

function testLegacyStateRequiresExplicitRelease(testCase)
app = LevelerApp('off'); cleanup = onCleanup(@() delete(app));
current = normalizeSheet(); app.setSheet(current);
legacy = rmfield(current,{'SchemaVersion','Initial'});
legacy.Defects.Sig_Long = -100;
verifyError(testCase,@() app.setSheet(legacy),'Leveler:InitialStateNeedsReview');
verifyEqual(testCase,app.CurrentSheetData,current);
released = releaseSheetState(legacy);
app.setSheet(released);
verifyEqual(testCase,app.CurrentSheetData.Initial.Reference,'free');
verifyLessThan(testCase,released.Defects.K0_Geo,current.Defects.K0_Geo);
clear cleanup;
end

function testClampedCurvedSheetCanStayClearWithNegativeIntermesh(testCase)
app = LevelerApp('off'); cleanup = onCleanup(@() delete(app));
sheet = normalizeSheet();
sheet.State.Sigma_Res = initialStressProfile(sheet.Geo.t,[-100 0 0]);
sheet = normalizeSheet(sheet);
app.setSheet(sheet);
app.Edit_MinX.Value = -6; app.Edit_MaxX.Value = -2;
app.Edit_MinY.Value = -2; app.Edit_MaxY.Value = -1;
result = app.runOptimization(struct('GridSize',2,'RefinementRounds',0, ...
    'MaxEvaluations',4,'ProgressFcn',@(~) true));
verifyTrue(testCase,all(result.Feasible));
verifyNotEmpty(testCase,result.ParetoIndices);
% Con gli estremi incastrati la traiettoria puo' essere piana e restare
% nel varco, pur partendo da una lamiera libera con coilset.
app.selectIntermesh(-6,-2);
verifyTrue(testCase,app.CurrentDetailData.Metrics.Feasible);
verifyTrue(testCase,app.CurrentDetailData.Metrics.No_Contact);
verifyFalse(testCase,any(app.CurrentDetailData.Machine.Active));
verifyTrue(testCase,contains(app.Lbl_Result.Text,'No roll contact'));
verifyFalse(testCase,contains(app.Lbl_Result.Text,'Excluded'));
clear cleanup;
end

function testPreviousSessionDiscardsObsoleteResults(testCase)
app = LevelerApp('off'); cleanup = onCleanup(@() delete(app));
app.setSheet(normalizeSheet()); app.selectIntermesh(0,0);
filename = [tempname '.mat']; deleteFile = onCleanup(@() delete(filename));
app.saveSession(filename);
loaded = load(filename,'-mat');
for previousVersion = [2 3 4 5]
    Session = loaded.Session;
    Session.Version = previousVersion;
    Session.Machine = rmfield(Session.Machine,{'L_before','L_after'});
    Session.Results = struct('UnusableOldResult',true);
    save(filename,'Session','-mat');
    app.loadSession(filename);
    verifyEmpty(testCase,app.GridResults);
    verifyEmpty(testCase,app.CurrentDetailData);
    verifyEqual(testCase,app.Edit_L_before.Value,Session.Machine.P);
    verifyEqual(testCase,app.Edit_L_after.Value,Session.Machine.P);
    verifyTrue(testCase,contains(app.Lbl_Result.Text,'previous free-end model'));
end
clear deleteFile cleanup;
end

function testExportExitStatePreservesPlasticMemory(testCase)
app = LevelerApp('off'); cleanup = onCleanup(@() delete(app));
sheet = normalizeSheet(); sheet.Mat.Rm = 5000;
app.setSheet(sheet); app.selectIntermesh(1.5,0.25);
filename = [tempname '.sheet']; deleteFile = onCleanup(@() delete(filename));
exitSheet = app.exportExitSheet(filename);
loaded = load(filename,'-mat');
verifyEqual(testCase,loaded.Sheet,exitSheet);
verifyEqual(testCase,exitSheet.State.Sigma_Res,app.CurrentDetailData.Sigma_Res);
verifyEqual(testCase,exitSheet.State.Alpha_Final,app.CurrentDetailData.Alpha_Final);
verifyEqual(testCase,exitSheet.State.Eps_Pl_Final,app.CurrentDetailData.Eps_Pl_Final);
verifyEqual(testCase,exitSheet.Defects.K0_Geo,app.CurrentDetailData.Curvature);
verifyEqual(testCase,exitSheet.Initial.Memory,'preserved');
verifyEqual(testCase,exitSheet.Initial.Source,'simulated');
verifyGreaterThan(testCase,max(exitSheet.State.Eps_Pl_Final),0);
clear deleteFile cleanup;
end
