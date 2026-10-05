function maxima = updatePlotRanges(app)
    feasible = app.Result.Feasible(:) & ...
        all(isfinite(app.Result.Objectives), 2);
    values = app.Result.Objectives(feasible, :);
    if isempty(values), values = [1 0.01]; end
    maxima = max(values, [], 1);
    span = max(maxima, [1 0.01]);
    app.PlotLimits = [0 span(1) * 1.08; 0 span(2) * 1.08];
end
