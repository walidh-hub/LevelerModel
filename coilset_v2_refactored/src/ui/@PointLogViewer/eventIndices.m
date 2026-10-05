function indices = eventIndices(app, eventList, prefixes)
    indices = [];
    for k = 1:numel(eventList)
        kind = lower(app.asChar(app.field(eventList{k}, 'Type', '')));
        for p = 1:numel(prefixes)
            if startsWith(kind, prefixes{p})
                indices(end+1) = k; %#ok<AGROW>
                break;
            end
        end
    end
end
