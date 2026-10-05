function eventList = normalizeEvents(~, eventList)
    if isempty(eventList)
        eventList = cell(0, 1);
    elseif isstruct(eventList)
        eventList = num2cell(eventList(:));
    elseif iscell(eventList)
        eventList = eventList(:);
        valid = cellfun(@(item) isstruct(item) && isscalar(item), eventList);
        eventList = eventList(valid);
    else
        eventList = cell(0, 1);
    end
end
