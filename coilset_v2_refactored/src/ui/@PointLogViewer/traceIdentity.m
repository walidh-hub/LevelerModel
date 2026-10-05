function identity = traceIdentity(app, entry, index, key)
    if isKey(app.ReplayTraces,key)
        cached = app.ReplayTraces(key);
        identity = struct('Source','replay','Version',cached.Version);
        return;
    end
    % Il riepilogo usa gli stessi risultati fisici appena conclusi.
    % Evita leggere gli eventi MAT mentre il run segue nuovi punti.
    % Una traccia gia' letta resta invece disponibile senza perdere
    % filtri e dettagli quando l'utente torna alla tab Riepilogo.
    alreadyLoaded = strcmp(key,app.RenderedEntryKey) && ...
        strcmpi(app.asChar(app.field(app.Trace,'Provenance','')),'original');
    summary = app.liveSummary(index,key);
    if app.IsRunning && ~alreadyLoaded && ~isempty(summary) && ...
            strcmp(app.Tabs.SelectedTab.Tag,'LogSummaryTab')
        identity = struct('Source','live-summary','Trace',summary);
        return;
    end
    path = app.asChar(app.field(entry,'File',''));
    if ~isempty(path) && ~app.isAbsolutePath(path)
        path = fullfile(app.asChar(app.Manifest.Folder),path);
    end
    if ~isempty(path) && isfile(path)
        info = dir(path);
        identity = struct('Source','file','Path',path, ...
            'Bytes',info.bytes,'Modified',info.datenum);
    else
        memory = app.inMemoryTrace(index);
        identity = struct('Source','memory','Path',path,'Trace',memory);
    end
end
