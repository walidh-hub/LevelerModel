function exportTrace(app)
    if isempty(app.Trace), return; end
    filename = app.defaultFilename('traccia', '.mat');
    [file, folder] = uiputfile('*.mat', ...
        'Esporta traccia completa del punto', filename);
    if isequal(file, 0), return; end
    try
        PointTrace = app.Trace;
        save(fullfile(folder, file), 'PointTrace', '-v7.3');
    catch ex
        uialert(app.UIFigure, ex.message, 'Esportazione non riuscita');
    end
end
