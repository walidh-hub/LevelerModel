function exportCurvature(app)
    data = app.CurvatureTable.Data;
    if isempty(data), return; end
    filename = app.defaultFilename('curvatura', '.csv');
    [file, folder] = uiputfile('*.csv', ...
        'Esporta array x-curvatura', filename);
    if isequal(file, 0), return; end
    try
        curve = array2table(data, 'VariableNames', ...
            {'X_mm', 'Kappa_inv_mm', 'Kappa_inv_m'});
        writetable(curve, fullfile(folder, file));
    catch ex
        uialert(app.UIFigure, ex.message, 'Esportazione non riuscita');
    end
end
