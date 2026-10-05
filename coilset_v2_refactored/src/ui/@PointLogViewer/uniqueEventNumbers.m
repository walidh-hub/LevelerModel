function values = uniqueEventNumbers(app, eventList, names)
    values = zeros(0, 1);
    for k = 1:numel(eventList)
        value = app.eventNumber(eventList{k}, names);
        if isfinite(value)
            values(end+1, 1) = value; %#ok<AGROW>
        end
    end
    values = unique(values);
end
