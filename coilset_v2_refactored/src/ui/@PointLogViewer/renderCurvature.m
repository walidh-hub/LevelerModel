function renderCurvature(app)
    app.ensureCurvatureLine();
    x = app.field(app.Trace, 'X', []);
    kappa = app.field(app.Trace, 'Kappa', []);
    valid = isnumeric(x) && isnumeric(kappa) && isvector(x) && ...
        isvector(kappa) && ~isempty(x) && numel(x) == numel(kappa);
    if valid
        x = x(:);
        kappa = kappa(:);
        curveData = [x kappa 1000*kappa];
        if ~isequaln(app.CurvatureTable.Data,curveData)
            app.CurvatureLine.XData = x;
            app.CurvatureLine.YData = curveData(:,3);
            app.CurvatureTable.Data = curveData;
        end
        app.CurvatureLabel.Text = sprintf( ...
            '%d campioni; x in mm, kappa originale in 1/mm.', numel(x));
    else
        app.CurvatureLine.XData = [];
        app.CurvatureLine.YData = [];
        app.CurvatureTable.Data = zeros(0, 3);
        app.CurvatureLabel.Text = ...
            'Array x-curvatura non salvato per questo punto.';
    end
    app.ExportCurvatureButton.Enable = app.onOff(valid);
end
