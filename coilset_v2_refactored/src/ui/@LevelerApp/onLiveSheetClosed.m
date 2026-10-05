function onLiveSheetClosed(app)
%ONLIVESHEETCLOSED Gestisce la chiusura dell editor collegato senza interrompere il run.
    if ~isvalid(app) || ~isgraphics(app.UIFigure), return; end
    app.LiveSheetApp = [];
    app.LastSheetEditor = [];
    app.LiveSheetValid = false;
    if app.IsRunning
        app.LiveRefreshPending = true;
        app.setLiveIndicator(false,'Sheet page closed: the current run uses its starting snapshot.');
    else
        app.markLiveUnavailable('Sheet page closed. Switch Live off to use the last valid snapshot.');
    end
end
