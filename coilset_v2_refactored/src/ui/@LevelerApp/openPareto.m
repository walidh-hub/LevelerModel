function openPareto(app)
%OPENPARETO Apre o aggiorna la finestra Pareto collegata alla selezione corrente.
    if ~app.IsRunning && app.Check_Live.Value, app.refreshLiveSheet(); end
    result = app.viewResult();
    % I campi IN/OUT possono contenere modifiche ancora da simulare.
    % La selezione rappresenta il risultato effettivamente mostrato.
    index = [];
    if ~isempty(app.CurrentDetailData)
        selected = [app.CurrentDetailData.p.I_in app.CurrentDetailData.p.I_out];
        index = find(all(result.Points == selected,2) & ...
            result.Feasible(:) & all(isfinite(result.Objectives),2),1);
    end
    if isempty(app.ParetoWindow) || ~isvalid(app.ParetoWindow)
        app.ParetoWindow = ParetoExplorer(result, ...
            @(inlet,outlet) app.runSafely(@() app.selectIntermesh(inlet,outlet,'pareto')),index);
        app.ParetoWindow.UIFigure.Visible = app.UIFigure.Visible;
    else
        app.ParetoWindow.updateResult(result);
    end
end
