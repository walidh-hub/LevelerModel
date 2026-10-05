function updateMaterialPlot(app, material)
    % Usa lo stesso ritorno plastico e la stessa superficie di
    % snervamento del kernel, anche nel ramo Hollomon.
    p = material;
    if strcmp(p.Model, 'Hollomon')
        p.ModelType = 2;
        modelTitle = 'Shifted Hollomon (Swift) + linear kinematic hardening';
    else
        p.ModelType = 1;
        modelTitle = 'Linear isotropic + kinematic hardening';
    end
    strain = [linspace(0, 0.015, 100), linspace(0.015, -0.015, 200)];
    stress = zeros(size(strain));
    center = zeros(size(strain));
    radius = zeros(size(strain));
    plasticStrain = 0;
    alpha = 0;
    sigma = 0;
    previousStrain = 0;
    for index = 1:numel(strain)
        % Stessa legge del kernel, senza una seconda implementazione.
        [sigma, alpha, plasticStrain] = linearMaterialStep( ...
            strain(index)-previousStrain, sigma, alpha, plasticStrain, p);
        stress(index) = sigma;
        center(index) = alpha;
        radius(index) = hardeningRadius(plasticStrain, p);
        previousStrain = strain(index);
    end
    cla(app.Ax_Mat);
    hold(app.Ax_Mat, 'on');
    plot(app.Ax_Mat, strain * 100, center + radius, 'g:', ...
        'DisplayName', 'Yield limits');
    plot(app.Ax_Mat, strain * 100, center - radius, 'g:', ...
        'HandleVisibility', 'off');
    plot(app.Ax_Mat, strain * 100, center, 'r--', 'LineWidth', 1.3, ...
        'DisplayName', 'Backstress');
    plot(app.Ax_Mat, strain * 100, stress, 'b-', 'LineWidth', 2, ...
        'DisplayName', 'Stress');
    hold(app.Ax_Mat, 'off');
    grid(app.Ax_Mat, 'on');
    title(app.Ax_Mat, modelTitle);
    xlabel(app.Ax_Mat, 'Strain [%]');
    ylabel(app.Ax_Mat, 'Stress [MPa]');
    legend(app.Ax_Mat, 'Location', 'best');
end
