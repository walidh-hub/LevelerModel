function onMapClick(app, event)
%ONMAPCLICK Converte un clic sulle mappe nella selezione di un punto valutato.
    if isempty(app.GridResults), return; end
    % Selezione del campione ammissibile piu vicino, mai interpolato.
    r = app.GridResults;
    candidates = find(r.Feasible);
    if isempty(candidates), return; end
    span = [max(r.X(:))-min(r.X(:)) max(r.Y(:))-min(r.Y(:))];
    distance = sum(((r.Points(candidates,:)-event.IntersectionPoint(1:2))./span).^2,2);
    [~,nearest] = min(distance);
    point = r.Points(candidates(nearest),:);
    app.runSafely(@() app.selectIntermesh(point(1),point(2),'map_selection'));
end
