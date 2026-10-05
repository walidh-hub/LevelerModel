function createCurvatureTab(app, tabs)
    tab = uitab(tabs, 'Title', 'Curvatura strip','Tag','LogCurvatureTab');
    layout = uigridlayout(tab, [2 2]);
    layout.ColumnWidth = {'1x', 440};
    layout.RowHeight = {'1x', 46};
    layout.Padding = [12 12 12 12];
    layout.ColumnSpacing = 12;
    app.CurvatureAxes = uiaxes(layout, 'Tag', 'LogCurvatureAxes');
    app.CurvatureAxes.Layout.Row = 1;
    app.CurvatureAxes.Layout.Column = 1;
    app.ensureCurvatureLine();
    xlabel(app.CurvatureAxes,'Posizione x [mm]');
    ylabel(app.CurvatureAxes,'Curvatura [1/m]');
    title(app.CurvatureAxes,'Curvatura lungo la strip');
    grid(app.CurvatureAxes,'on');
    app.CurvatureTable = uitable(layout, 'Data', zeros(0, 3), ...
        'ColumnName', {'x [mm]', 'kappa [1/mm]', 'kappa [1/m]'}, ...
        'ColumnWidth', {110, 130, 130}, 'RowName', {}, ...
        'Tag', 'LogCurvatureArray');
    app.CurvatureTable.Layout.Row = 1;
    app.CurvatureTable.Layout.Column = 2;
    app.CurvatureLabel = uilabel(layout, 'Text', '', ...
        'WordWrap', 'on', 'FontColor', [0.35 0.35 0.35]);
    app.CurvatureLabel.Layout.Row = 2;
    app.CurvatureLabel.Layout.Column = 1;
    app.ExportCurvatureButton = uibutton(layout, ...
        'Text', 'Esporta array x-curvatura (CSV)', 'Enable', 'off', ...
        'Tag', 'ExportPointCurvature', ...
        'ButtonPushedFcn', @(~,~) app.exportCurvature());
    app.ExportCurvatureButton.Layout.Row = 2;
    app.ExportCurvatureButton.Layout.Column = 2;
end
