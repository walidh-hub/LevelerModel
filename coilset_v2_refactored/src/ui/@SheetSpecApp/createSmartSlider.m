function createSmartSlider(app, parent)
    controls = uigridlayout(parent, [2 4]);
    controls.ColumnWidth = {50, '1x', 50, 65};
    controls.RowHeight = {20, 30};
    controls.Padding = [2 3 2 3];
    heading = uilabel(controls, 'Text', 'Free longitudinal curvature K0 [1/m]', 'FontWeight', 'bold');
    heading.Layout.Row = 1; heading.Layout.Column = [1 4];
    app.Edit_K0_Min = uieditfield(controls, 'numeric', 'Value', -5, ...
        'ValueChangedFcn', @(~, ~) app.onLimitsChange());
    app.Sld_K0 = uislider(controls, 'Limits', [-5 5], 'Value', -0.2, ...
        'MajorTicks', [-5 0 5], 'MajorTickLabels', {'','',''}, 'MinorTicks', [], ...
        'ValueChangedFcn', @(~, event) app.onSliderChange(event.Value));
    app.Edit_K0_Max = uieditfield(controls, 'numeric', 'Value', 5, ...
        'ValueChangedFcn', @(~, ~) app.onLimitsChange());
    app.Edit_K0_Val = uieditfield(controls, 'numeric', 'Value', -0.2, ...
        'ValueChangedFcn', @(source, ~) app.onSliderChange(source.Value));
end
