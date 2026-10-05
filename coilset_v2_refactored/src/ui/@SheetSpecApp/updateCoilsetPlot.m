function updateCoilsetPlot(app, curvature)
    % Anteprima 2D a curvatura costante. Si limita l'arco visualizzato
    % a 90 gradi per mantenere leggibile il profilo anche con K0 elevato.
    lengthShown = min(2000, pi / (2 * max(abs(curvature), eps)));
    arc = linspace(0, lengthShown, 201);
    if abs(curvature) < 1e-12
        x = arc;
        height = zeros(size(arc));
    else
        x = sin(curvature * arc) / curvature;
        height = 2 * sin(curvature * arc / 2).^2 / curvature;
    end
    plot(app.Ax_Coilset, x, height, 'b-', 'LineWidth', 2);
    axis(app.Ax_Coilset, 'equal');
    grid(app.Ax_Coilset, 'on');
    title(app.Ax_Coilset, sprintf('Longitudinal coilset preview - K0 = %.4g 1/m', curvature * 1000));
    xlabel(app.Ax_Coilset, 'Longitudinal position [mm]');
    ylabel(app.Ax_Coilset, 'Height [mm]');
end
