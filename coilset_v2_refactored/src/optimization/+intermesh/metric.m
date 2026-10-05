function value = metric(metrics, name)
%METRIC Valida una metrica scalare restituita dal kernel.
if ~isfield(metrics, name) || ...
        ~(isnumeric(metrics.(name)) || islogical(metrics.(name))) || ...
        ~isreal(metrics.(name)) || ~isscalar(metrics.(name))
    error('Leveler:InvalidMetrics', 'Metrica %s assente o non scalare reale.', name);
end
value = double(metrics.(name));
end
