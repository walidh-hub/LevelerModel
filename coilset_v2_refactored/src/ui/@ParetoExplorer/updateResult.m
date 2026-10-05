function updateResult(app, result, resetSelection)
    % Pubblicazione incrementale: i limiti restano quelli scelti
    % dall'utente. Una riga puo' cambiare indice dopo un riordino,
    % quindi si conserva il campione mediante le sue coordinate.
    % resetSelection segnala esplicitamente un nuovo run; una
    % pubblicazione vuota cancella comunque il vecchio campione.
    if nargin < 3, resetSelection = false; end
    validateattributes(resetSelection, {'logical'}, {'scalar'});
    point = [];
    if ~resetSelection && ~isempty(app.SelectedIndex) && ...
            app.SelectedIndex <= size(app.Result.Points, 1)
        point = app.Result.Points(app.SelectedIndex, :);
    end
    app.Result = result;
    app.SelectedIndex = [];
    app.Eligible = false(size(result.Feasible));
    if isempty(result.Points)
        app.UnselectedText = app.waitingText();
    elseif ~isempty(point)
        tolerance = 1e-12 * max(1, max(abs(point)));
        match = all(abs(result.Points - point) <= tolerance, 2) & ...
            result.Feasible(:) & all(isfinite(result.Objectives), 2);
        app.SelectedIndex = find(match, 1);
        if isempty(app.SelectedIndex)
            app.UnselectedText = 'Il campione selezionato non e'' piu'' disponibile. Scegliere un nuovo punto.';
        end
    else
        app.UnselectedText = 'Nessun campione selezionato. Scegliere un punto da ispezionare.';
    end
    app.updatePlotRanges();
    if ~isgraphics(app.UIFigure), return; end
    app.refreshPointSelector();
    app.updateLimits();
end
