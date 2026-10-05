function onSave(app)
    try
        app.saveSheet();
    catch exception
        uialert(app.ControlFigure, exception.message, 'Save failed');
    end
end
