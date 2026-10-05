function values = uniqueFibers(app, eventList)
    values = zeros(0, 1);
    for k = 1:numel(eventList)
        ids = app.fiberIDs(eventList{k});
        values = [values; ids(:)]; %#ok<AGROW>
    end
    values = unique(values(isfinite(values)));
end
