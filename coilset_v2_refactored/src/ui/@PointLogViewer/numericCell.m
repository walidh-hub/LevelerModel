function result = numericCell(~, value)
    if isfinite(value), result = value; else, result = ''; end
end
