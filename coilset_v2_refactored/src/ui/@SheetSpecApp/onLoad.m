function onLoad(app)
    [file, folder] = uigetfile('*.sheet', 'Load sheet');
    if isequal(file, 0), return; end
    try
        app.loadSheet(fullfile(folder, file));
    catch exception
        uialert(app.ControlFigure, exception.message, 'Load failed');
    end
end
