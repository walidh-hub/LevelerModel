function refreshPointLogWindow(app)
%REFRESHPOINTLOGWINDOW Aggiorna il visualizzatore dei log se la sua finestra e aperta.
    if ~isempty(app.PointLogWindow) && isvalid(app.PointLogWindow)
        app.PointLogWindow.updateManifest(app.pointLogManifest(),app.IsRunning);
    end
end
