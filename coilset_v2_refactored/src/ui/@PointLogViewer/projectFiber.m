function [include, projected] = projectFiber(app, event, fiber)
    projected = event;
    include = true;
    if ~isfinite(fiber), return; end
    ids = app.fiberIDs(event);
    if isempty(ids)
        % Eventi globali dello scarico restano utili per capire
        % il passo di Newton anche quando si seleziona una fibra.
        return;
    end
    position = find(ids == fiber, 1);
    if isempty(position)
        include = false;
        return;
    end
    names = fieldnames(event);
    for k = 1:numel(names)
        value = event.(names{k});
        if isvector(value) && numel(value) == numel(ids) && ...
                (isnumeric(value) || islogical(value) || ...
                isstring(value) || iscell(value))
            if iscell(value)
                projected.(names{k}) = value{position};
            else
                projected.(names{k}) = value(position);
            end
        end
    end
    projected.Fiber = fiber;
    z = app.field(event, 'Z', []);
    if isnumeric(z) && isvector(z) && fiber <= numel(z)
        projected.Z_mm = z(fiber);
    end
end
