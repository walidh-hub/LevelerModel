function applySelection(app)
    % I vincoli determinano l'ammissibilita', non la possibilita' di
    % ispezionare un campione. Entrambe le finestre mostrano lo stesso
    % punto anche se il dettaglio lo segnala come escluso dai limiti.
    if app.IsApplying, return; end
    app.updateLimits();
    if isempty(app.SelectedIndex) || isempty(app.ApplyFcn)
        return;
    end
    point = app.Result.Points(app.SelectedIndex, :);
    app.IsApplying = true;
    cleanup = onCleanup(@() app.finishApply());
    app.ApplyFcn(point(1), point(2));
end
