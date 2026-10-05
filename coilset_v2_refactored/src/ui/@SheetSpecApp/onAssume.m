function onAssume(app)
    try
        app.assumeProfile();
    catch exception
        uialert(app.ControlFigure, exception.message, 'Replacement failed');
    end
end
