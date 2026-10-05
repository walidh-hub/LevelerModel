function onRelease(app)
    try
        app.releaseInitialState();
    catch exception
        uialert(app.ControlFigure, exception.message, 'Release failed');
    end
end
