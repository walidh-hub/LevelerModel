function updateLimits(app)
    % La frontiera originale resta visibile; i limiti filtrano il
    % campione esistente e non avviano una nuova ottimizzazione.
    if ~isgraphics(app.UIFigure), return; end
    app.setEnabled(app.MaxStress, app.LimitStress.Value);
    app.setEnabled(app.MaxCurvature, app.LimitCurvature.Value);
    app.Eligible = app.Result.Feasible(:) & ...
        all(isfinite(app.Result.Objectives), 2);
    if app.LimitStress.Value
        app.Eligible = app.Eligible & ...
            app.Result.Objectives(:, 1) <= app.MaxStress.Value;
    end
    if app.LimitCurvature.Value
        app.Eligible = app.Eligible & ...
            app.Result.Objectives(:, 2) <= app.MaxCurvature.Value;
    end
    app.drawPlot();
    app.updateDetails();
end
