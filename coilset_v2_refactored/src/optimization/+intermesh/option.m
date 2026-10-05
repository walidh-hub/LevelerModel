function value = option(options, name, default)
%OPTION Legge una impostazione con il suo valore predefinito.
if isfield(options, name)
    value = options.(name);
else
    value = default;
end
end
