function renderSummary(app, entry, originLabel)
    trace = app.Trace;
    point = app.field(trace, 'Input', [NaN NaN]);
    if ~isnumeric(point) || numel(point) < 2
        point = [NaN NaN];
    end
    note = app.asChar(app.field(trace, 'Message', ''));
    if isempty(note)
        note = app.asChar(app.field(entry, 'Message', ''));
    end
    if ~isempty(app.LoadWarning)
        if ~isempty(note), note = [note newline]; end
        note = [note app.LoadWarning];
    end
    if app.DeferredTraceDetails
        eventLabel = 'Disponibili nel file originale; non ancora caricati';
    else
        eventLabel = sprintf('%d',numel(app.Trace.Events));
    end
    app.SummaryLabel.Text = sprintf([ ...
        'Run: %s   Valutazione: %g   Origine: %s\n' ...
        'Intermesh IN: %.8g mm   OUT: %.8g mm\n' ...
        'Fonte: %s   Stato: %s\n' ...
        'Eventi dettagliati: %s\n%s'], ...
        app.asChar(app.field(trace, 'RunID', '')), ...
        app.field(trace, 'EvaluationID', NaN), originLabel, ...
        point(1), point(2), ...
        app.asChar(app.field(trace, 'Source', '')), ...
        app.asChar(app.field(trace, 'Status', '')), ...
        eventLabel, note);
    metrics = app.field(trace, 'Metrics', struct());
    if ~isstruct(metrics) || ~isscalar(metrics)
        metrics = struct();
    end
    names = fieldnames(metrics);
    rows = cell(numel(names), 2);
    for k = 1:numel(names)
        rows{k, 1} = names{k};
        rows{k, 2} = app.valueText(metrics.(names{k}));
    end
    app.MetricsTable.Data = rows;
end
