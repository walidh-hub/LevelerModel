function manifest = normalizeManifest(~, manifest)
    if ~isstruct(manifest) || ~isscalar(manifest)
        error('Leveler:InvalidLogManifest', ...
            'Il manifest del log deve essere una struttura scalare.');
    end
    if ~isfield(manifest,'Entries') || isempty(manifest.Entries)
        manifest.Entries = struct('ID', {}, 'EvaluationID', {}, ...
            'Input', {}, 'Status', {}, 'Source', {}, 'File', {}, ...
            'Provenance', {}, 'Message', {});
    end
    if ~isstruct(manifest.Entries)
        error('Leveler:InvalidLogManifest', ...
            'Le voci del manifest devono essere strutture.');
    end
    if ~isfield(manifest,'Folder'), manifest.Folder = ''; end
    if ~isfield(manifest,'RunID'), manifest.RunID = ''; end
    if isfield(manifest,'InMemoryTraces') && ...
            ~iscell(manifest.InMemoryTraces)
        error('Leveler:InvalidLogManifest', ...
            'InMemoryTraces deve essere una cella per ciascuna valutazione.');
    end
    if isfield(manifest,'LiveSummaries') && ~iscell(manifest.LiveSummaries)
        error('Leveler:InvalidLogManifest', ...
            'LiveSummaries deve essere una cella per ciascuna valutazione.');
    end
end
