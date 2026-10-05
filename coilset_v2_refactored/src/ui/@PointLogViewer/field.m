function value = field(~, source, name, default)
    value = default;
    if isstruct(source) && isscalar(source) && isfield(source, name)
        value = source.(name);
    end
end
