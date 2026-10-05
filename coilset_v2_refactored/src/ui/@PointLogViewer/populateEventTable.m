function populateEventTable(app, tableHandle, numbers, eventList)
    % Gli eventi non condividono tutti lo stesso schema. Mostriamo
    % l'unione dei campi scalari delle righe filtrate; ogni campo
    % conserva il proprio nome. La tabella scorre orizzontalmente.
    baseNames = {'#', 'Evento', 'Ciclo', 'Iterazione', 'Stazione', 'Fibra'};
    baseWidths = {52, 185, 76, 88, 82, 70};
    represented = {'Type', 'Cycle', 'ContactCycle', 'Iteration', ...
        'Iter', 'Station', 'StationIndex', 'Fiber', 'FiberIndex'};
    scalarNames = cell(0, 1);
    for k = 1:numel(eventList)
        names = fieldnames(eventList{k});
        for h = 1:numel(names)
            name = names{h};
            if any(strcmp(name, represented)) || ...
                    any(strcmp(name, scalarNames))
                continue;
            end
            if app.isDisplayScalar(eventList{k}.(name))
                scalarNames{end+1,1} = name; %#ok<AGROW>
            end
        end
    end
    headers = [baseNames, scalarNames'];
    widths = baseWidths;
    for h = 1:numel(scalarNames)
        widths{end+1} = min(240, max(120, ...
            9*numel(scalarNames{h}))); %#ok<AGROW>
    end
    rows = cell(numel(eventList), numel(headers));
    if ~isempty(rows), rows(:) = {''}; end
    for k = 1:numel(eventList)
        event = eventList{k};
        rows{k,1} = numbers(k);
        rows{k,2} = app.asChar(app.field(event, 'Type', ''));
        rows{k,3} = app.numericCell(app.eventNumber(event, ...
            {'Cycle', 'ContactCycle'}));
        rows{k,4} = app.numericCell(app.eventNumber(event, ...
            {'Iteration', 'Iter'}));
        rows{k,5} = app.numericCell(app.eventNumber(event, ...
            {'Station', 'StationIndex'}));
        rows{k,6} = app.numericCell(app.eventNumber(event, ...
            {'Fiber', 'FiberIndex'}));
        for h = 1:numel(scalarNames)
            name = scalarNames{h};
            value = app.field(event, name, []);
            if app.isDisplayScalar(value)
                rows{k,6+h} = app.scalarCell(value);
            end
        end
    end
    if ~isequal(tableHandle.ColumnName(:),headers(:)) || ...
            ~isequal(tableHandle.ColumnWidth(:),widths(:))
        tableHandle.Data = cell(0,numel(headers));
        tableHandle.ColumnName = headers;
        tableHandle.ColumnWidth = widths;
    end
    tableHandle.Data = rows;
end
