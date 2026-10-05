function refreshLiveSheet(app)
%REFRESHLIVESHEET Legge e valida la lamiera dall editor Live e aggiorna gli indicatori.
    if ~app.Check_Live.Value, return; end
    if app.IsRunning
        app.LiveRefreshPending = true;
        return;
    end
    app.LiveRefreshPending = false;
    if isempty(app.LiveSheetApp) || ~isvalid(app.LiveSheetApp) || ...
            ~isgraphics(app.LiveSheetApp.ControlFigure)
        app.markLiveUnavailable('No Sheet page connected. Switch Live off and on to reconnect.');
        return;
    end
    try
        sheet = app.LiveSheetApp.getSheet();
        app.requireFreeSheet(sheet);
    catch exception
        app.markLiveUnavailable(exception.message);
        return;
    end
    app.LiveSheetValid = true;
    app.LiveInputError = '';
    if ~isequal(sheet,app.CurrentSheetData)
        app.applySheetSnapshot(sheet);
    end
    app.Lbl_SheetInfo.Text = strrep(formatSheetSummary(sheet),'Loaded sheet:','Live sheet:');
    app.Lbl_SheetInfo.FontColor = [0 0.4 0];
    app.setLiveIndicator(true,'Connected: inputs are read from the Sheet page. Calculation starts only on command.');
    app.setControlsEnabled(true);
end
