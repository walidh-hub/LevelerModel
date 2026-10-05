function markLiveUnavailable(app,message)
%MARKLIVEUNAVAILABLE Segnala input Live non validi e invalida i risultati collegati.
    app.LiveSheetValid = false;
    app.LiveInputError = message;
    app.invalidateResults();
    app.Lbl_SheetInfo.Text = ['Live sheet unavailable: ' message];
    app.Lbl_SheetInfo.FontColor = [0.75 0.1 0.1];
    app.Lbl_Result.Text = 'Correct the Sheet inputs or switch Live off before calculating.';
    app.setLiveIndicator(false,message);
    app.setControlsEnabled(true);
end
