function renderMaterial(app)
    if isempty(app.Trace), return; end
    eventList = app.Trace.Events;
    indices = app.MaterialEventIndices;
    station = app.filterNumber(app.MaterialStationSelector.Value);
    fiber = app.filterNumber(app.MaterialFiberSelector.Value);
    chosenType = app.MaterialTypeSelector.Value;
    selected = cell(0, 1);
    numbers = zeros(0, 1);
    for k = indices
        event = eventList{k};
        if isfinite(station) && ...
                app.eventNumber(event, {'Station', 'StationIndex'}) ~= station
            continue;
        end
        if ~strcmp(chosenType, 'Tutti') && ...
                ~strcmp(app.asChar(app.field(event, 'Type', '')), chosenType)
            continue;
        end
        [include, event] = app.projectFiber(event, fiber);
        if ~include
            continue;
        end
        selected{end+1, 1} = event; %#ok<AGROW>
        numbers(end+1, 1) = k; %#ok<AGROW>
    end
    app.populateEventTable(app.MaterialTable, numbers, selected);
    app.MaterialDetails.Data = cell(0, 4);
end
