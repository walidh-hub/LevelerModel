function result = scalarCell(app, value)
    if ischar(value) || isstring(value)
        result = app.asChar(value);
    elseif islogical(value)
        result = app.onOffText(value);
    elseif isnumeric(value) && isreal(value)
        % UITable arrotonda i numeri nelle celle miste a quattro
        % decimali: i residui di Newton diventerebbero "0.0000".
        % La traccia MAT conserva comunque il valore numerico.
        result = sprintf('%.12g', value);
    elseif isnumeric(value)
        result = mat2str(value, 12);
    else
        result = value;
    end
end
