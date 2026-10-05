function renderPoint(app, entry)
    trace = app.Trace;
    originLabel = app.originLabel();
    app.renderRunState();
    if isempty(trace.Events)
        app.ReplayButton.Text = 'Ricalcola e acquisisci dettaglio';
    else
        app.ReplayButton.Text = 'Ricalcola nuovamente';
    end
    app.renderSummary(entry, originLabel);
    % Le tabelle degli eventi possono avere migliaia di righe. La
    % tab nascosta non richiede filtri, conversioni e payload UI.
    app.ContactDirty = true;
    app.MaterialDirty = true;
    app.RawDirty = true;
    app.clearHiddenEventTables();
    app.renderCurvature();
    if ~isequal(app.Tabs.SelectedTab,app.RawTab)
        app.renderRawHeader();
    end
    app.renderActiveTab();
end
