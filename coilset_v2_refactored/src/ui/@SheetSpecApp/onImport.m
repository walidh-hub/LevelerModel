function onImport(app)
    [file, folder] = uigetfile('*.csv', 'Import stress: z_mm, sigma_MPa');
    if isequal(file, 0), return; end
    try
        app.importProfile(fullfile(folder, file));
    catch exception
        uialert(app.ControlFigure, exception.message, 'Import failed');
    end
end
