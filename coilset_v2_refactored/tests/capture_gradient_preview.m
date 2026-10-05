function capture_gradient_preview()
%CAPTURE_GRADIENT_PREVIEW Prova reale griglia + gradiente, senza giri Pareto.
folder = fileparts(fileparts(mfilename('fullpath')));
addpath(folder);
setupCoilset();
output = fullfile(folder,'tests','output');
if ~isfolder(output), mkdir(output); end
sheet = normalizeSheet();
sheet.Initial.ProfileType = 'legendre';
sheet.Initial.Coefficients = [-100 0 0];
sheet.State.Sigma_Res = initialStressProfile(sheet.Geo.t,[-100 0 0]);
app = LevelerApp('off');
cleanup = onCleanup(@() delete(app));
app.setSheet(sheet);
app.Edit_MinX.Value = -6; app.Edit_MaxX.Value = 6;
app.Edit_MinY.Value = -2; app.Edit_MaxY.Value = 2;
options = struct('GridSize',10,'RefinementRounds',0,'MaxEvaluations',300, ...
    'GradientEnabled',true,'ProgressFcn',@(~) true);
result = app.runOptimization(options);
assert(result.GridEvaluationCount==100);
assert(result.EvaluationCount<=300 && result.Gradient.EvaluationCount>0);
assert(result.EvaluationCount==100+result.Gradient.EvaluationCount);
assert(~isempty(result.ParetoIndices));
gridBest = min(result.Objectives(1:100,:),[],1);
best = min(result.Objectives(result.Feasible,:),[],1);
assert(all(best<=gridBest+1e-12));
assert(any(best<gridBest-1e-8),'Il gradiente deve migliorare almeno un estremo della griglia di prova.');
for run = result.Gradient.Runs'
    assert(result.Feasible(run.FinalIndex));
    assert(run.FinalCost<=run.InitialCost);
    fprintf('GRADIENT weight=[%.1f %.1f], iterations=%d, calls=%d, stop=%s\n', ...
        run.Weight,run.Iterations,run.EvaluationCount,run.StopReason);
end
app.openPareto();
viewer = app.ParetoWindow;
viewer.UIFigure.Visible = 'off';
viewer.selectPoint(result.Gradient.Runs(end).FinalIndex);
assert(isequal([app.Edit_I_in.Value app.Edit_I_out.Value], ...
    result.Points(viewer.SelectedIndex,:)));
drawnow;
exportapp(app.UIFigure,fullfile(output,'gradient_simulator.png'));
exportapp(viewer.UIFigure,fullfile(output,'gradient_pareto.png'));
app.Btn_Run.ButtonPushedFcn(app.Btn_Run,[]);
dialog = findall(groot,'Name','Simulation Settings');
cleanupDialog = onCleanup(@() delete(dialog(isgraphics(dialog))));
exportapp(dialog,fullfile(output,'gradient_settings.png'));
fprintf('GRADIENT_DEMO: %d calls, %d feasible, %d Pareto, %.3f s\n', ...
    result.EvaluationCount,nnz(result.Feasible),numel(result.ParetoIndices),result.ElapsedSeconds);
fprintf('BEST RMS: %.9g -> %.9g MPa; BEST |curvature|: %.9g -> %.9g 1/m\n', ...
    gridBest(1),best(1),gridBest(2),best(2));
save(fullfile(output,'gradient_preview_results.mat'),'result','gridBest','best');
clear cleanupDialog cleanup;
end
