function createComponents(app)
    app.UIFigure = uifigure('Name', 'Log del punto - Leveler', ...
        'Position', [110 70 1320 850], 'Tag', 'PointLogViewer', ...
        'CloseRequestFcn', @(~,~) delete(app));
    outer = uigridlayout(app.UIFigure, [3 1]);
    outer.RowHeight = {116, '1x', 32};
    outer.Padding = [14 12 14 12];
    outer.RowSpacing = 9;

    header = uigridlayout(outer, [3 3]);
    header.Layout.Row = 1;
    header.ColumnWidth = {'1x', 270, 265};
    header.RowHeight = {28, 40, 24};
    header.ColumnSpacing = 12;
    header.Padding = [0 0 0 0];
    label = uilabel(header, 'Text', 'Punto valutato', ...
        'FontWeight', 'bold');
    label.Layout.Row = 1;
    label.Layout.Column = 1;
    entries = app.Manifest.Entries;
    if isempty(entries)
        items = {'In attesa di valutazioni'};
        itemIDs = 0;
    else
        items = cell(1, numel(entries));
        itemIDs = 1:numel(entries);
        for k = 1:numel(entries)
            entry = entries(k);
            point = app.field(entry, 'Input', [NaN NaN]);
            if ~isnumeric(point) || numel(point) < 2
                point = [NaN NaN];
            end
            evalID = app.field(entry, 'EvaluationID', k);
            if ~isnumeric(evalID) || ~isscalar(evalID)
                evalID = k;
            end
            items{k} = sprintf('#%g | IN %.6g, OUT %.6g mm | %s', ...
                evalID, point(1), point(2), ...
                app.asChar(app.field(entry, 'Status', 'sconosciuto')));
        end
    end
    app.PointSelector = uidropdown(header, 'Items', items, ...
        'ItemsData', itemIDs, 'Value', itemIDs(1), ...
        'Tag', 'LogPointSelector', ...
        'ValueChangedFcn', @(src,~) app.selectPointFromUser(src.Value));
    app.SelectorEntries = entries;
    app.SelectorItems = items;
    app.PointSelector.Layout.Row = 2;
    app.PointSelector.Layout.Column = 1;
    app.StatusLabel = uilabel(header, 'Text', '', ...
        'WordWrap', 'on', 'VerticalAlignment', 'center', ...
        'Tag', 'LogPointStatus');
    app.StatusLabel.Layout.Row = [1 3];
    app.StatusLabel.Layout.Column = 2;
    app.ReplayButton = uibutton(header, 'Text', ...
        'Ricalcola e acquisisci dettaglio', 'Enable', 'off', ...
        'Tag', 'ReplayPointTrace', ...
        'ButtonPushedFcn', @(~,~) app.replaySelected());
    app.ReplayButton.Layout.Row = 2;
    app.ReplayButton.Layout.Column = 3;
    hint = uilabel(header, 'Text', ...
        'Ricalcolo esplicito: risultato distinto dal run originale', ...
        'FontColor', [0.4 0.4 0.4], 'WordWrap', 'on');
    hint.Layout.Row = 1;
    hint.Layout.Column = 3;
    app.FollowLatestCheckBox = uicheckbox(header, ...
        'Text','Segui ultimo punto','Value',app.FollowLatest, ...
        'Tag','LogFollowLatest', ...
        'ValueChangedFcn',@(src,~) app.changeFollowLatest(src.Value));
    app.FollowLatestCheckBox.Layout.Row = 3;
    app.FollowLatestCheckBox.Layout.Column = 1;

    tabs = uitabgroup(outer, 'Tag', 'PointLogTabs', ...
        'SelectionChangedFcn',@(~,~) app.renderActiveTab());
    app.Tabs = tabs;
    tabs.Layout.Row = 2;
    app.createSummaryTab(tabs);
    app.createContactTab(tabs);
    app.createMaterialTab(tabs);
    app.createCurvatureTab(tabs);
    app.createRawTab(tabs);

    footer = uilabel(outer, ...
        'Text', ['La finestra si aggiorna durante il run. ' ...
            'Il ricalcolo delle tracce non salvate e disponibile a run fermo.'], ...
        'FontColor', [0.35 0.35 0.35], 'WordWrap', 'on');
    footer.Layout.Row = 3;

    if isempty(entries)
        app.PointSelector.Enable = 'off';
    end
end
