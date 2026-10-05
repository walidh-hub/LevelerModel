function refreshPointSelector(app, selectedIndex)
    entries = app.Manifest.Entries;
    if isempty(entries)
        items = {'In attesa di valutazioni'};
        ids = 0;
        selectedIndex = 0;
    else
        ids = 1:numel(entries);
        previousCount = numel(app.SelectorEntries);
        if previousCount > 0 && numel(entries) >= previousCount && ...
                isequaln(entries(1:previousCount),app.SelectorEntries)
            items = app.SelectorItems;
            firstNew = previousCount+1;
        else
            items = cell(1,numel(entries));
            firstNew = 1;
        end
        for k = firstNew:numel(entries)
            point = app.field(entries(k),'Input',[NaN NaN]);
            if ~isnumeric(point) || numel(point) < 2, point = [NaN NaN]; end
            evalID = app.field(entries(k),'EvaluationID',k);
            if ~isnumeric(evalID) || ~isscalar(evalID), evalID = k; end
            items{k} = sprintf('#%g | IN %.6g, OUT %.6g mm | %s', ...
                evalID,point(1),point(2), ...
                app.asChar(app.field(entries(k),'Status','sconosciuto')));
        end
    end
    app.SelectorEntries = entries;
    app.SelectorItems = items;
    if ~isequal(app.PointSelector.Items,items) || ...
            ~isequal(app.PointSelector.ItemsData,ids)
        % Rimuovere prima gli indici evita valori non piu' validi
        % quando si passa da un manifest vuoto a uno popolato.
        app.PointSelector.ItemsData = [];
        app.PointSelector.Items = items;
        app.PointSelector.ItemsData = ids;
    end
    app.PointSelector.Value = selectedIndex;
    app.PointSelector.Enable = app.onOff(~isempty(entries));
end
