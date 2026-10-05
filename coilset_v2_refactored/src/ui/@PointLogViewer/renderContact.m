function renderContact(app)
    if isempty(app.Trace), return; end
    eventList = app.Trace.Events;
    indices = app.ContactEventIndices;
    chosenCycle = app.filterNumber(app.ContactCycleSelector.Value);
    chosenType = app.ContactTypeSelector.Value;
    selected = cell(0, 1);
    numbers = zeros(0, 1);
    for k = indices
        event = eventList{k};
        if isfinite(chosenCycle) && ...
                app.eventNumber(event, {'Cycle', 'ContactCycle'}) ~= chosenCycle
            continue;
        end
        if ~strcmp(chosenType, 'Tutti') && ...
                ~strcmp(app.asChar(app.field(event, 'Type', '')), chosenType)
            continue;
        end
        selected{end+1, 1} = event; %#ok<AGROW>
        numbers(end+1, 1) = k; %#ok<AGROW>
    end
    app.populateEventTable(app.ContactTable, numbers, selected);
    app.ContactDetails.Data = cell(0, 4);
end
