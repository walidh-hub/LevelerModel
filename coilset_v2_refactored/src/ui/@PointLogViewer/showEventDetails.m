function showEventDetails(app, tableHandle, event, detailsBox)
    if isempty(event.Indices) || isempty(tableHandle.Data), return; end
    row = event.Indices(1,1);
    if row < 1 || row > size(tableHandle.Data,1), return; end
    number = tableHandle.Data{row,1};
    if ~isnumeric(number) || number < 1 || ...
            number > numel(app.Trace.Events)
        return;
    end
    original = app.Trace.Events{number};
    fiber = app.filterNumber(app.MaterialFiberSelector.Value);
    if isequal(tableHandle, app.MaterialTable) && isfinite(fiber)
        [~, original] = app.projectFiber(original, fiber);
    end
    names = fieldnames(original);
    rows = cell(0, 4);
    for k = 1:numel(names)
        rows = [rows; app.flattenField(names{k}, ...
            original.(names{k}), '')]; %#ok<AGROW>
    end
    detailsBox.Data = rows;
end
