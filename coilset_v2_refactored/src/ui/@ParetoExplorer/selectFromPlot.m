function selectFromPlot(app, event)
    if isprop(event, 'IntersectionPoint') || ...
            (isstruct(event) && isfield(event, 'IntersectionPoint'))
        position = event.IntersectionPoint(1:2);
    else
        point = app.Axes.CurrentPoint;
        position = point(1, 1:2);
    end
    candidates = find(app.Result.Feasible(:) & ...
        all(isfinite(app.Result.Objectives), 2));
    if isempty(candidates), return; end
    span = [diff(app.Axes.XLim), diff(app.Axes.YLim)];
    delta = (app.Result.Objectives(candidates, :) - position) ./ span;
    [distance, nearest] = min(sum(delta.^2, 2));
    % Un clic su una linea lontana dai campioni non seleziona nulla.
    if distance <= 0.04^2
        app.selectPoint(candidates(nearest));
    end
end
