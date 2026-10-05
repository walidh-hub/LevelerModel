function ids = fiberIDs(app, event)
    ids = app.field(event, 'FiberIndex', []);
    if isnumeric(ids) && isvector(ids) && ~isempty(ids)
        ids = ids(:);
        return;
    end
    candidates = {'DeltaStrain', 'SigmaNew_MPa', 'Sigma_MPa'};
    for k = 1:numel(candidates)
        values = app.field(event, candidates{k}, []);
        if isnumeric(values) && isvector(values) && numel(values) > 1
            ids = (1:numel(values))';
            return;
        end
    end
    ids = zeros(0, 1);
end
