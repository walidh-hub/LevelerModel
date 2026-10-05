function result = valueText(app, value)
    if isnumeric(value)
        if isempty(value)
            result = '[]';
        elseif isscalar(value)
            result = sprintf('%.9g', value);
        elseif numel(value) <= 8
            result = mat2str(value, 6);
        else
            result = sprintf('[%s; %d valori]', ...
                strjoin(string(size(value)), 'x'), numel(value));
        end
    elseif islogical(value)
        if isscalar(value)
            result = app.onOffText(value);
        else
            result = sprintf('[logical; %d valori]', numel(value));
        end
    elseif ischar(value) || (isstring(value) && isscalar(value))
        result = app.asChar(value);
    elseif isstruct(value)
        result = sprintf('[struct; %d campi]', numel(fieldnames(value)));
    elseif iscell(value)
        result = sprintf('[cell; %d elementi]', numel(value));
    else
        result = sprintf('[%s]', class(value));
    end
end
