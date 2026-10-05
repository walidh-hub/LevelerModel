function trace = completeTrace(app, trace, entry)
    if ~isfield(trace, 'Provenance') || isempty(trace.Provenance)
        trace.Provenance = app.field(entry, 'Provenance', 'original');
    end
    defaults = app.emptyTrace(entry);
    names = fieldnames(defaults);
    for k = 1:numel(names)
        name = names{k};
        if ~isfield(trace, name)
            trace.(name) = defaults.(name);
        end
    end
    trace.Events = app.normalizeEvents(trace.Events);
end
