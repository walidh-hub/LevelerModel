function renderRaw(app)
    trace = app.Trace;
    eventList = trace.Events;
    previewLimit = 1000;
    shown = min(numel(eventList), previewLimit);
    lines = app.rawHeaderLines();
    for k = 1:shown
        lines{end+1} = sprintf('%d  %s  %s', k, ...
            app.asChar(app.field(eventList{k}, 'Type', 'evento')), ...
            app.eventDetails(eventList{k})); %#ok<AGROW>
    end
    if shown < numel(eventList)
        lines{end+1} = sprintf( ...
            'Anteprima limitata a %d eventi. Esportare il MAT per il resto.', ...
            previewLimit);
    elseif isempty(eventList)
        lines{end+1} = 'Nessun evento dettagliato salvato.';
    end
    app.RawText.Value = lines;
    app.ExportTraceButton.Enable = app.onOff(~strcmp( ...
        app.asChar(trace.Provenance), 'manifest'));
end
