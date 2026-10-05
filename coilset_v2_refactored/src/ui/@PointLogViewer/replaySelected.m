function replaySelected(app)
    if app.IsRunning || isempty(app.SelectedIndex) || ...
            isempty(app.ReplayFcn), return; end
    index = app.SelectedIndex;
    entry = app.Manifest.Entries(index);
    app.ReplayButton.Enable = 'off';
    drawnow;
    try
        trace = app.ReplayFcn(entry);
        if ~isstruct(trace) || ~isscalar(trace)
            error('Leveler:InvalidPointTrace', ...
                'La funzione di ricalcolo non ha restituito una traccia valida.');
        end
        trace = app.completeTrace(trace, entry);
        trace.Provenance = 'replay';
        key = app.entryKey(entry,index);
        app.NextReplayVersion = app.NextReplayVersion+1;
        app.ReplayTraces(key) = struct('Trace',trace, ...
            'Version',app.NextReplayVersion);
        app.Trace = trace;
        app.LoadWarning = '';
        app.RenderedEntryKey = key;
        app.RenderedEntry = entry;
        app.RenderedTraceIdentity = app.traceIdentity(entry,index,key);
        app.renderPoint(entry);
    catch ex
        uialert(app.UIFigure, ex.message, 'Ricalcolo del punto non riuscito');
        if isgraphics(app.ReplayButton)
            app.renderRunState();
        end
    end
end
