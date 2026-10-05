function value = eventNumber(app, event, names)
    value = NaN;
    for k = 1:numel(names)
        candidate = app.field(event, names{k}, []);
        if isnumeric(candidate) && isscalar(candidate) && isreal(candidate)
            value = double(candidate);
            return;
        end
    end
end
