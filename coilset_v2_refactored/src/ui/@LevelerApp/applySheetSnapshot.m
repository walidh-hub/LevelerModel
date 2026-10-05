function applySheetSnapshot(app,sheet)
%APPLYSHEETSNAPSHOT Applica una copia della lamiera e rende obsoleti i risultati precedenti.
    app.invalidateResults();
    app.CurrentSheetData = sheet;
    app.Lbl_SheetInfo.Text = formatSheetSummary(sheet);
    app.Lbl_SheetInfo.FontColor = [0 0.4 0];
    app.setControlsEnabled(true);
end
