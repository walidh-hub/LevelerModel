function refreshPointSelector(app)
    % Non riscrivere Items/ItemsData ad ogni refresh: il trasferimento
    % di un elenco lungo alla UI costa piu' del confronto dei dati.
    feasible = app.Result.Feasible(:) & ...
        all(isfinite(app.Result.Objectives), 2);
    indices = find(feasible);
    points = app.Result.Points(indices, :);
    state = double(~isempty(app.Result.Points));
    if ~isempty(indices), state = 2; end
    if app.SelectorState == state && ...
            isequal(app.SelectorIndices, indices) && ...
            isequal(app.SelectorPoints, points)
        return;
    end
    previousCount = numel(app.SelectorIndices);
    appendOnly = state == 2 && app.SelectorState == 2 && ...
        numel(indices) >= previousCount && ...
        isequal(indices(1:previousCount), app.SelectorIndices) && ...
        isequal(points(1:previousCount, :), app.SelectorPoints);
    if appendOnly
        items = app.PointSelector.Items;
        for k = previousCount+1:numel(indices)
            items{end+1} = sprintf('n. %d | IN %.6g, OUT %.6g mm', ...
                indices(k), points(k, 1), points(k, 2)); %#ok<AGROW>
        end
        itemData = [0; indices];
    else
        [items, itemData] = app.pointItems(indices);
    end
    if ~isequal(app.PointSelector.Items, items)
        app.PointSelector.Items = items;
    end
    if ~isequal(app.PointSelector.ItemsData, itemData(:)')
        app.PointSelector.ItemsData = itemData(:)';
    end
    app.setEnabled(app.PointSelector, ~isempty(indices));
    app.SelectorIndices = indices;
    app.SelectorPoints = points;
    app.SelectorState = state;
end
