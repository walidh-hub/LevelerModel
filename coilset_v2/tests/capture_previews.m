function capture_previews()
%CAPTURE_PREVIEWS Prova integrata con il kernel reale ed esportazione UI.
folder = fileparts(fileparts(mfilename('fullpath')));
output = fullfile(folder,'tests','output');
if ~isfolder(output), mkdir(output); end
sheet = normalizeSheet();
generator = SheetSpecApp(sheet,'off');
cleanupGenerator = onCleanup(@() delete(generator));
generator.saveSheet(fullfile(output,'example_coilset.sheet'));
app = LevelerApp('off');
cleanupApp = onCleanup(@() delete(app));
app.setSheet(sheet);
options = struct('GridSize',10,'RefinementRounds',2,'MaxEvaluations',180, ...
    'ProgressFcn',@(~) true);
r = app.runOptimization(options);
assert(~isempty(r.ParetoIndices),'La prova integrata deve trovare campioni ammissibili.');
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
fprintf('REAL_KERNEL_DEMO: %d evaluations, %d feasible, %d Pareto, %.3f seconds\n', ...
    r.EvaluationCount,nnz(r.Feasible),numel(r.ParetoIndices),r.ElapsedSeconds);
save(fullfile(output,'preview_results.mat'),'r');
clear cleanupApp cleanupGenerator;
end
