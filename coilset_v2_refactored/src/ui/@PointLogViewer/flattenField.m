function rows = flattenField(app, name, value, index)
    % Un elemento per riga: nessun array viene compresso in testo.
    rows = cell(0, 4);
    unit = app.fieldUnit(name);
    if isstruct(value)
        if isempty(value)
            rows = {name, '[]', '', unit};
            return;
        end
        for j = 1:numel(value)
            childIndex = index;
            if numel(value) > 1
                childIndex = [index app.arrayIndex(value,j)];
            end
            names = fieldnames(value(j));
            if isempty(names)
                rows(end+1,:) = {name, childIndex, '[struct vuota]', unit}; %#ok<AGROW>
            end
            for h = 1:numel(names)
                childName = [name '.' names{h}];
                rows = [rows; app.flattenField(childName, ...
                    value(j).(names{h}), childIndex)]; %#ok<AGROW>
            end
        end
        return;
    end
    if iscell(value)
        if isempty(value)
            rows = {name, '[]', '', unit};
            return;
        end
        for j = 1:numel(value)
            childIndex = [index app.arrayIndex(value,j)];
            rows = [rows; app.flattenField(name, value{j}, ...
                childIndex)]; %#ok<AGROW>
        end
        return;
    end
    if isnumeric(value) || islogical(value) || isstring(value)
        if isempty(value)
            rows = {name, '[]', '', unit};
        elseif isscalar(value)
            if isempty(index), index = '-'; end
            rows = {name, index, app.scalarCell(value), unit};
        else
            rows = cell(numel(value), 4);
            for j = 1:numel(value)
                rows(j,:) = {name, [index app.arrayIndex(value,j)], ...
                    app.scalarCell(value(j)), unit};
            end
        end
        return;
    end
    if ischar(value) && size(value,1) > 1
        rows = cell(size(value,1), 4);
        for j = 1:size(value,1)
            rows(j,:) = {name, sprintf('%s[%d]',index,j), ...
                strtrim(value(j,:)), unit};
        end
    else
        if isempty(index), index = '-'; end
        rows = {name, index, app.valueText(value), unit};
    end
end
