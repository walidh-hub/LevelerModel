function openPointLog(app)
%OPENPOINTLOG Apre o aggiorna il visualizzatore dei calcoli del singolo punto.
    if ~app.IsRunning && app.Check_Live.Value, app.refreshLiveSheet(); end
    manifest = app.pointLogManifest();
    index = find(strcmp({manifest.Entries.ID},app.SelectedLogID),1);
    if isempty(index) && ~isempty(manifest.Entries), index = numel(manifest.Entries); end
    if isempty(app.PointLogWindow) || ~isvalid(app.PointLogWindow)
        app.PointLogWindow = PointLogViewer(manifest,index, ...
            @(entry) app.replayPoint(entry));
        app.PointLogWindow.UIFigure.Visible = app.UIFigure.Visible;
    end
    app.PointLogWindow.updateManifest(manifest,app.IsRunning);
end
