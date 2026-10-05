function setTypeFilterItems(app, selector, eventList)
    kinds = cell(numel(eventList), 1);
    for k = 1:numel(eventList)
        kinds{k} = app.asChar(app.field(eventList{k}, 'Type', ''));
    end
    kinds = unique(kinds(~cellfun(@isempty, kinds)), 'stable');
    selector.Value = 'Tutti';
    selector.Items = [{'Tutti'}; kinds];
    selector.Enable = app.onOff(~isempty(kinds));
end
