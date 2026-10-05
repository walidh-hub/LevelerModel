function setSheet(app, sheet)
%SETSHEET Valida e applica una lamiera caricata senza collegamento Live.
    % Normalizzare prima di cambiare stato preserva la sessione
    % corrente se il file in ingresso contiene dati non supportati.
    assert(~app.IsRunning,'Leveler:Busy','Attendere o annullare il calcolo corrente.');
    sheet = normalizeSheet(sheet);
    app.requireFreeSheet(sheet);
    app.disconnectLiveSheet();
    app.applySheetSnapshot(sheet);
end
