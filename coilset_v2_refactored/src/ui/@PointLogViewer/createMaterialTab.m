function createMaterialTab(app, tabs)
    tab = uitab(tabs, 'Title', 'Materiale e scarico','Tag','LogMaterialTab');
    app.MaterialTab = tab;
    layout = uigridlayout(tab, [3 1]);
    layout.RowHeight = {38, '1x', 220};
    layout.Padding = [12 12 12 12];
    controls = uigridlayout(layout, [1 7]);
    controls.ColumnWidth = {75, 108, 55, 92, 62, 245, '1x'};
    controls.Padding = [0 0 0 0];
    controls.Layout.Row = 1;
    label = uilabel(controls, 'Text', 'Stazione:');
    label.Layout.Column = 1;
    app.MaterialStationSelector = uidropdown(controls, ...
        'Items', {'Tutte'}, 'Value', 'Tutte', ...
        'Tag', 'LogMaterialStation', ...
        'ValueChangedFcn', @(~,~) app.renderMaterial());
    app.MaterialStationSelector.Layout.Column = 2;
    label = uilabel(controls, 'Text', 'Fibra:');
    label.Layout.Column = 3;
    app.MaterialFiberSelector = uidropdown(controls, ...
        'Items', {'Tutte'}, 'Value', 'Tutte', ...
        'Tag', 'LogMaterialFiber', ...
        'ValueChangedFcn', @(~,~) app.renderMaterial());
    app.MaterialFiberSelector.Layout.Column = 4;
    label = uilabel(controls, 'Text', 'Evento:');
    label.Layout.Column = 5;
    app.MaterialTypeSelector = uidropdown(controls, ...
        'Items', {'Tutti'}, 'Value', 'Tutti', ...
        'Tag', 'LogMaterialType', ...
        'ValueChangedFcn', @(~,~) app.renderMaterial());
    app.MaterialTypeSelector.Layout.Column = 6;
    hint = uilabel(controls, 'Text', ...
        'Seleziona una fibra per il ritorno plastico', ...
        'FontColor', [0.4 0.4 0.4]);
    hint.Layout.Column = 7;
    app.MaterialTable = app.makeEventTable(layout, 'LogMaterialEvents');
    app.MaterialTable.Layout.Row = 2;
    app.MaterialTable.CellSelectionCallback = ...
        @(src,event) app.showEventDetails(src,event,app.MaterialDetails);
    app.MaterialDetails = app.makeIndexedTable(layout, 'LogMaterialDetails');
    app.MaterialDetails.Layout.Row = 3;
end
