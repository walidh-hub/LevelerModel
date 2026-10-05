function closePareto(app)
%CLOSEPARETO Chiude e rilascia la finestra Pareto.
    if ~isempty(app.ParetoWindow) && isvalid(app.ParetoWindow)
        delete(app.ParetoWindow);
    end
    app.ParetoWindow = [];
end
