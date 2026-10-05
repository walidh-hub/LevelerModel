function toggleParetoMarkers(app)
%TOGGLEPARETOMARKERS Mostra o nasconde i cerchi Pareto nelle mappe obiettivo.
    markerVisibility = 'on';
    if ~app.Check_ShowParetoMarkers.Value
        markerVisibility = 'off';
    end
    for ax = [app.Ax_StressMap app.Ax_CurvMap]
        markers = findall(ax,'Tag','OptimizationParetoMarkers');
        if ~isempty(markers)
            set(markers,'Visible',markerVisibility);
        end
    end
end
