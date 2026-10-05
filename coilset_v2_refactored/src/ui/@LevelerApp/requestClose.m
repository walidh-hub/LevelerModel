function requestClose(app)
%REQUESTCLOSE Gestisce la richiesta di chiusura della finestra principale.
    if app.IsRunning
        uialert(app.UIFigure,'Cancel the optimization before closing the window.','Calculation running');
    else
        delete(app);
    end
end
