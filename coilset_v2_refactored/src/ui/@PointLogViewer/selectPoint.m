function selectPoint(app, index)
    % L'indice e' quello del manifest, non l'ID numerico del solver.
    if isempty(app.UIFigure) || ~isgraphics(app.UIFigure), return; end
    validateattributes(index, {'numeric'}, ...
        {'scalar', 'integer', '>=', 1, '<=', numel(app.Manifest.Entries)});
    app.SelectedIndex = index;
    app.PointSelector.Value = index;
    entry = app.Manifest.Entries(index);
    key = app.entryKey(entry,index);
    identity = app.traceIdentity(entry,index,key);
    if strcmp(key,app.RenderedEntryKey) && ...
            isequaln(entry,app.RenderedEntry) && ...
            isequaln(identity,app.RenderedTraceIdentity)
        % Appendere un punto non deve azzerare filtri, selezione
        % della fibra, grafici e righe di dettaglio gia' consultate.
        app.renderRunState();
        return;
    end
    if isKey(app.ReplayTraces,key)
        cached = app.ReplayTraces(key);
        app.Trace = cached.Trace;
        app.LoadWarning = '';
        app.DeferredTraceDetails = false;
    else
        [app.Trace, app.LoadWarning] = app.readTrace(entry,index,identity);
    end
    app.RenderedEntryKey = key;
    app.RenderedEntry = entry;
    app.RenderedTraceIdentity = identity;
    app.renderPoint(entry);
end
