function createContactTab(app, tabs)
    tab = uitab(tabs, 'Title', 'Contatto','Tag','LogContactTab');
    app.ContactTab = tab;
    layout = uigridlayout(tab, [3 1]);
    layout.RowHeight = {38, '1x', 220};
    layout.Padding = [12 12 12 12];
    controls = uigridlayout(layout, [1 5]);
    controls.ColumnWidth = {105, 120, 70, 245, '1x'};
    controls.Padding = [0 0 0 0];
    controls.Layout.Row = 1;
    label = uilabel(controls, 'Text', 'Ciclo di contatto:');
    label.Layout.Column = 1;
    app.ContactCycleSelector = uidropdown(controls, ...
        'Items', {'Tutti'}, 'Value', 'Tutti', ...
        'Tag', 'LogContactCycle', ...
        'ValueChangedFcn', @(~,~) app.renderContact());
    app.ContactCycleSelector.Layout.Column = 2;
    label = uilabel(controls, 'Text', 'Evento:');
    label.Layout.Column = 3;
    app.ContactTypeSelector = uidropdown(controls, ...
        'Items', {'Tutti'}, 'Value', 'Tutti', ...
        'Tag', 'LogContactType', ...
        'ValueChangedFcn', @(~,~) app.renderContact());
    app.ContactTypeSelector.Layout.Column = 4;
    hint = uilabel(controls, 'Text', ...
        'Traiettoria libera, QP e contatti finali', ...
        'FontColor', [0.4 0.4 0.4]);
    hint.Layout.Column = 5;
    app.ContactTable = app.makeEventTable(layout, 'LogContactEvents');
    app.ContactTable.Layout.Row = 2;
    app.ContactTable.CellSelectionCallback = ...
        @(src,event) app.showEventDetails(src,event,app.ContactDetails);
    app.ContactDetails = app.makeIndexedTable(layout, 'LogContactDetails');
    app.ContactDetails.Layout.Row = 3;
end
