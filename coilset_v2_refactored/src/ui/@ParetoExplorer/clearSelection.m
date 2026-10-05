function clearSelection(app, message)
    % Non modifica la macchina: nessun campione rappresenta il punto
    % che essa sta mostrando, quindi non esiste una selezione Pareto.
    if nargin < 2
        if isempty(app.Result.Points)
            message = app.waitingText();
        else
            message = 'Punto della macchina non presente fra i campioni ammissibili.';
        end
    end
    app.SelectedIndex = [];
    app.UnselectedText = message;
    app.updateLimits();
end
