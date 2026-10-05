function renderRawHeader(app)
    % L'intestazione resta pronta anche con la tab nascosta, ma il
    % testo di tutti gli eventi si prepara solo quando viene aperta.
    lines = app.rawHeaderLines();
    if app.DeferredTraceDetails
        lines{4} = 'Eventi: disponibili nel file originale, non ancora caricati';
        lines{end+1} = 'Apri Contatto, Materiale o Dati grezzi per leggere il dettaglio originale.';
    elseif isempty(app.Trace.Events)
        lines{end+1} = 'Nessun evento dettagliato salvato.';
    else
        lines{end+1} = 'Apri Dati grezzi per leggere gli eventi della traccia.';
    end
    app.RawText.Value = lines;
    app.ExportTraceButton.Enable = app.onOff(~strcmp( ...
        app.asChar(app.Trace.Provenance),'manifest'));
end
