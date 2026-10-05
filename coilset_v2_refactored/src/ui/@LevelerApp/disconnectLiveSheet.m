function disconnectLiveSheet(app)
%DISCONNECTLIVESHEET Scollega Live mantenendo l ultima copia valida della lamiera.
    % Spegnendo Live resta l'ultima copia valida, utilizzabile senza
    % editor. La finestra sorgente non viene chiusa né modificata.
    assert(~app.IsRunning,'Leveler:Busy','Attendere la fine del calcolo.');
    app.detachLiveListeners();
    app.LiveSheetApp = [];
    app.LiveSheetValid = false;
    app.LiveRefreshPending = false;
    app.LiveInputError = '';
    app.Check_Live.Value = false;
    app.setLiveIndicator(false,'Live off: using the current sheet snapshot.');
    if ~isempty(app.CurrentSheetData)
        app.Lbl_SheetInfo.Text = formatSheetSummary(app.CurrentSheetData);
        app.Lbl_SheetInfo.FontColor = [0 0.4 0];
        if isempty(app.CurrentDetailData) && isempty(app.GridResults)
            app.Lbl_Result.Text = 'Live off. Run a simulation with the current sheet snapshot.';
        end
    end
    app.setControlsEnabled(true);
end
