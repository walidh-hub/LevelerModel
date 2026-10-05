function [trace, warningText] = readTrace(app, entry, index, identity)
    warningText = '';
    trace = app.emptyTrace(entry);
    app.DeferredTraceDetails = false;
    if strcmp(identity.Source,'live-summary')
        trace = app.completeTrace(identity.Trace,entry);
        trace.Provenance = 'original/live-summary';
        trace.Events = cell(0,1);
        app.DeferredTraceDetails = true;
        return;
    end
    path = app.asChar(app.field(entry, 'File', ''));
    if ~isempty(path) && ~app.isAbsolutePath(path)
        path = fullfile(app.asChar(app.Manifest.Folder), path);
    end
    if ~isempty(path) && isfile(path)
        try
            % La traccia corrente e' gia' conservata da app.Trace.
            % Le altre restano nei MAT: seguire un run lungo non deve
            % trattenere in RAM tutti gli array di tutte le valutazioni.
            stored = load(path,'PointTrace');
            if ~isfield(stored,'PointTrace') || ...
                    ~isstruct(stored.PointTrace) || ~isscalar(stored.PointTrace)
                error('Leveler:InvalidPointTrace', ...
                    'Il file MAT non contiene un PointTrace valido.');
            end
            trace = app.completeTrace(stored.PointTrace,entry);
            return;
        catch ex
            warningText = sprintf('Impossibile leggere la traccia: %s', ex.message);
        end
    elseif ~isempty(path)
        warningText = sprintf('File della traccia non trovato: %s',path);
    else
        warningText = 'Traccia dettagliata non salvata per questo punto.';
    end
    memory = app.inMemoryTrace(index);
    if ~isempty(memory)
        trace = app.completeTrace(memory,entry);
        % Sono risultati reali, ma non una registrazione dei passi
        % interni: non presentarli mai come traccia originale.
        trace.Provenance = 'unrecorded/live-results';
        trace.Events = cell(0,1);
        warningText = 'Risultati disponibili in memoria; iterazioni non registrate.';
    end
end
