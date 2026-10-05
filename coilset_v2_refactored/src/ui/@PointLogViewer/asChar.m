function value = asChar(~, source)
    if ischar(source)
        value = source;
    elseif isstring(source) && isscalar(source)
        value = char(source);
    else
        value = '';
    end
end
