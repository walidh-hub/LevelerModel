function setFilterItems(app, selector, values, allLabel)
    items = {allLabel};
    for k = 1:numel(values)
        items{end+1} = sprintf('%g', values(k)); %#ok<AGROW>
    end
    selector.Value = allLabel;
    selector.Items = items;
    selector.Enable = app.onOff(~isempty(values));
end
