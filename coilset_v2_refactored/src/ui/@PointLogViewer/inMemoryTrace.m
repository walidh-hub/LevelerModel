function trace = inMemoryTrace(app, index)
    trace = [];
    memory = app.field(app.Manifest,'InMemoryTraces',{});
    if iscell(memory) && numel(memory) >= index && ...
            isstruct(memory{index}) && isscalar(memory{index})
        trace = memory{index};
    end
end
