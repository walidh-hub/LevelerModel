function smoke_gradient_ui()
% End-to-end check of both simulation methods through the UI callbacks.
app = LevelerApp;
cleanup = onCleanup(@() close('all', 'force'));
loaded = load('new_sheet.sheet', '-mat');
app.CurrentSheetData = loaded.Sheet;
app.Btn_Run.Enable = 'on';

for target = {'Curvature', 'RES STRESS'}
    app.Drop_OptMode.Value = target{1};
    app.Btn_Run.ButtonPushedFcn(app.Btn_Run, []);
    dialog = findall(groot, 'Name', 'Impostazioni Simulazione');
    assert(isscalar(dialog), 'Finestra impostazioni non trovata.');
    method = findall(dialog, 'Tag', 'AnalysisMethod');
    method.Value = 'Gradiente da (0,0)';
    method.ValueChangedFcn(method, []);
    assert(strcmp(findall(dialog, 'Tag', 'GradientMaxCalls').Enable, 'on'));
    gridPoints = findall(dialog, 'Tag', 'GridPoints');
    assert(strcmp(gridPoints.Enable, 'on'));
    gridPoints.Value = 5;
    start = findall(dialog, 'Tag', 'StartAnalysis');
    start.ButtonPushedFcn(start, []);
    assert(isfield(app.GridResults, 'Mode') && strcmp(app.GridResults.Mode, 'Gradient'));
    assert(numel(app.GridResults.S) == 25 && app.GridResults.ContourCalls == 25);
    assert(app.GridResults.PathX(1) == 0 && app.GridResults.PathY(1) == 0);
    assert(numel(findall(app.UIFigure, 'Tag', 'OptimizationPath')) == 2);
    assert(~isempty(app.CurrentDetailData) && isfield(app.CurrentDetailData, 'Sigma_Res'));
    fprintf('UI_GRADIENT_OK %s %d calls\n', target{1}, app.GridResults.GradientCalls);
    delete(findall(groot, 'Name', 'Risultato gradiente'));
end

app.Drop_OptMode.Value = 'Curvature';
app.Btn_Run.ButtonPushedFcn(app.Btn_Run, []);
dialog = findall(groot, 'Name', 'Impostazioni Simulazione');
assert(strcmp(findall(dialog, 'Tag', 'AnalysisMethod').Value, 'Griglia + fitter'));
gridPoints = findall(dialog, 'Tag', 'GridPoints');
fitterIterations = findall(dialog, 'Tag', 'FitterIterations');
gridPoints.Value = 3;
fitterIterations.Value = 1;
start = findall(dialog, 'Tag', 'StartAnalysis');
start.ButtonPushedFcn(start, []);
assert(isfield(app.GridResults, 'S') && isfield(app.GridResults, 'C'));
assert(numel(findall(app.UIFigure, 'Tag', 'OptimizationPath')) == 2);
assert(app.GridResults.PathX(1) == app.GridResults.FitPathX(1));
fprintf('UI_GRID_OK %d points\n', numel(app.GridResults.S));
clear cleanup;
end
