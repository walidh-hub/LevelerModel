function refreshDetailWindows(app)
%REFRESHDETAILWINDOWS Aggiorna le finestre di tensione e isteresi eventualmente aperte.
    if ~isempty(app.StressWindow) && isgraphics(app.StressWindow)
        app.refreshStressWindow();
    end
    if ~isempty(app.HysteresisWindow) && isgraphics(app.HysteresisWindow)
        app.refreshHysteresisWindow();
    end
end
