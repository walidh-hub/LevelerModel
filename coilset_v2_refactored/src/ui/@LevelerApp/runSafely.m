function runSafely(app, action)
%RUNSAFELY Esegue una callback UI e presenta gli eventuali errori all utente.
    try
        action();
    catch exception
        if isgraphics(app.UIFigure) && strcmp(app.UIFigure.Visible,'on')
            uialert(app.UIFigure,exception.message,'Calculation error');
        else
            rethrow(exception);
        end
    end
end
