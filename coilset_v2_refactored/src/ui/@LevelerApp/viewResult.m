function result = viewResult(app)
%VIEWRESULT Restituisce i risultati correnti o una struttura vuota per le viste.
    if ~isempty(app.GridResults)
        result = app.GridResults;
        return;
    end
    bounds = [app.Edit_MinX.Value app.Edit_MaxX.Value; ...
        app.Edit_MinY.Value app.Edit_MaxY.Value];
    if any(bounds(:,2)<=bounds(:,1)), bounds = [0 1;0 1]; end
    result = emptyIntermeshResult([],bounds);
end
