function capture_previews()
%CAPTURE_PREVIEWS Prova integrata con il kernel reale ed esportazione UI.
folder = fileparts(fileparts(mfilename('fullpath')));
addpath(folder);
setupCoilset();
output = fullfile(folder,'tests','output');
if ~isfolder(output), mkdir(output); end
sheet = normalizeSheet();
sheet.Initial.ProfileType = 'legendre';
sheet.Initial.Coefficients = [-100 0 0];
sheet.State.Sigma_Res = initialStressProfile(sheet.Geo.t,[-100 0 0]);
sheet = normalizeSheet(sheet);
generator = SheetSpecApp(sheet,'off');
cleanupGenerator = onCleanup(@() delete(generator));
generator.saveSheet(fullfile(output,'example_coilset.sheet'));
app = LevelerApp('off');
cleanupApp = onCleanup(@() delete(app));
app.setSheet(sheet);
app.Edit_MinX.Value = -6; app.Edit_MaxX.Value = 6;
app.Edit_MinY.Value = -2; app.Edit_MaxY.Value = 2;
options = struct('GridSize',10,'RefinementRounds',2,'MaxEvaluations',180, ...
    'ProgressFcn',@(~) true);
r = app.runOptimization(options);
assert(~isempty(r.ParetoIndices),'La prova integrata deve trovare campioni ammissibili.');
negative = r.Points(:,1)<0 & r.Points(:,2)<0;
assert(any(r.Feasible(negative)), ...
    'Gli intermesh negativi con coilset devono poter essere trattati dai rulli.');
app.openPareto();
viewer = app.ParetoWindow;
viewer.UIFigure.Visible = 'off';
viewer.LimitStress.Value = true;
values = r.Objectives(r.Feasible,1);
viewer.MaxStress.Value = (min(values)+max(values))/2;
viewer.updateLimits();
viewer.selectPoint(r.ParetoIndices(ceil(numel(r.ParetoIndices)/2)));
viewer.ApplyButton.ButtonPushedFcn(viewer.ApplyButton,[]);
drawnow;
exportapp(app.UIFigure,fullfile(output,'simulator.png'));
exportapp(viewer.UIFigure,fullfile(output,'pareto.png'));
exportapp(generator.ControlFigure,fullfile(output,'sheet_controls.png'));
exportapp(generator.GraphFigure,fullfile(output,'sheet_graphs.png'));
% Le configurazioni segnalate dall'utente richiedono contatto anche se
% l'intermesh d'ingresso e negativo: nessun rullo va attraversato.
app.selectIntermesh(-6,-2);
assert(app.CurrentDetailData.Metrics.Feasible);
assert(any(app.CurrentDetailData.Machine.Active));
drawnow;
exportapp(app.UIFigure,fullfile(output,'open_rolls.png'));
app.selectIntermesh(-1.111,0.2222);
assert(app.CurrentDetailData.Metrics.Feasible);
drawnow;
exportapp(app.UIFigure,fullfile(output,'mixed_contact.png'));
fprintf('REAL_KERNEL_DEMO: %d evaluations, %d feasible, %d Pareto, %.3f seconds\n', ...
    r.EvaluationCount,nnz(r.Feasible),numel(r.ParetoIndices),r.ElapsedSeconds);
save(fullfile(output,'preview_results.mat'),'r');
clear cleanupApp cleanupGenerator;
end
