function drawPlot(app)
    % Scatter, frontiera, legenda e cerchio si creano una sola volta.
    % Cambiare solo XData/YData evita reset assi e layout della legenda
    % per ogni snapshot o selezione della medesima ottimizzazione.
    if ~isfield(app.PlotObjects, 'Inside') || ...
            ~isgraphics(app.PlotObjects.Inside)
        app.createPlotObjects();
    end
    objects = app.PlotObjects;
    values = app.Result.Objectives;
    allFeasible = app.Result.Feasible(:) & all(isfinite(values), 2);
    excluded = allFeasible & ~app.Eligible;
    front = app.Result.ParetoIndices(:);
    insideValues = values(app.Eligible, :);
    outsideValues = values(excluded, :);
    frontValues = sortrows(values(front, :), [1 2]);
    ranges = app.PlotLimits;
    state = struct('Inside', insideValues, 'Outside', outsideValues, ...
        'Front', frontValues, 'Ranges', ranges, ...
        'StressLimit', app.LimitStress.Value, 'StressMax', app.MaxStress.Value, ...
        'CurvatureLimit', app.LimitCurvature.Value, 'CurvatureMax', app.MaxCurvature.Value);
    previous = app.LastPlotState;
    first = isempty(fieldnames(previous));
    if first || ~isequaln(previous.Inside, insideValues)
        set(objects.Inside, 'XData', insideValues(:, 1), 'YData', insideValues(:, 2));
    end
    if first || ~isequaln(previous.Outside, outsideValues)
        set(objects.Outside, 'XData', outsideValues(:, 1), 'YData', outsideValues(:, 2));
    end
    if first || ~isequaln(previous.Front, frontValues)
        set(objects.Front, 'XData', frontValues(:, 1), 'YData', frontValues(:, 2));
    end
    rangesChanged = first || ~isequal(previous.Ranges, ranges);
    if rangesChanged
        set(app.Axes, 'XLim', ranges(1, :), 'YLim', ranges(2, :));
    end
    stressChanged = first || previous.StressLimit ~= state.StressLimit || ...
        previous.StressMax ~= state.StressMax;
    if stressChanged || rangesChanged
        visible = state.StressLimit && state.StressMax < ranges(1, 2);
        if visible
            left = max(ranges(1, 1), state.StressMax);
            set(objects.StressPatch, 'XData', [left ranges(1, 2) ranges(1, 2) left], ...
                'YData', [ranges(2, 1) ranges(2, 1) ranges(2, 2) ranges(2, 2)]);
            objects.StressLine.Value = state.StressMax;
        end
        app.setPlotVisibility(objects.StressPatch, visible, 'StressExcluded');
        app.setPlotVisibility(objects.StressLine, visible, '');
    end
    curvatureChanged = first || previous.CurvatureLimit ~= state.CurvatureLimit || ...
        previous.CurvatureMax ~= state.CurvatureMax;
    if curvatureChanged || rangesChanged
        visible = state.CurvatureLimit && state.CurvatureMax < ranges(2, 2);
        if visible
            bottom = max(ranges(2, 1), state.CurvatureMax);
            set(objects.CurvaturePatch, 'XData', ...
                [ranges(1, 1) ranges(1, 2) ranges(1, 2) ranges(1, 1)], ...
                'YData', [bottom bottom ranges(2, 2) ranges(2, 2)]);
            objects.CurvatureLine.Value = state.CurvatureMax;
        end
        app.setPlotVisibility(objects.CurvaturePatch, visible, 'CurvatureExcluded');
        app.setPlotVisibility(objects.CurvatureLine, visible, '');
    end
    if isempty(app.SelectedIndex)
        app.setPlotVisibility(objects.Selection, false, 'ParetoSelection');
    else
        row = values(app.SelectedIndex, :);
        if ~isequal(objects.Selection.XData, row(1)) || ...
                ~isequal(objects.Selection.YData, row(2))
            set(objects.Selection, 'XData', row(1), 'YData', row(2));
        end
        app.setPlotVisibility(objects.Selection, true, 'ParetoSelection');
    end
    app.LastPlotState = state;
end
