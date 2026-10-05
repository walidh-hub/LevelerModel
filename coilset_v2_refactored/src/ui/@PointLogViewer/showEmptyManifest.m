function showEmptyManifest(app)
    app.SelectedIndex = [];
    app.Trace = [];
    app.LoadWarning = '';
    app.RenderedEntryKey = '';
    app.RenderedEntry = [];
    app.RenderedTraceIdentity = [];
    app.DeferredTraceDetails = false;
    app.SummaryLabel.Text = ...
        'In attesa di valutazioni. I punti compariranno appena conclusi.';
    app.MetricsTable.Data = cell(0, 2);
    app.populateEventTable(app.ContactTable,[],{});
    app.populateEventTable(app.MaterialTable,[],{});
    app.ContactDetails.Data = cell(0, 4);
    app.MaterialDetails.Data = cell(0, 4);
    app.rebuildContactFilters({});
    app.rebuildMaterialFilters({});
    app.ContactDirty = true;
    app.MaterialDirty = true;
    app.RawDirty = true;
    app.ensureCurvatureLine();
    app.CurvatureLine.XData = [];
    app.CurvatureLine.YData = [];
    app.CurvatureTable.Data = zeros(0, 3);
    app.CurvatureLabel.Text = 'Nessun array di curvatura disponibile.';
    app.RawText.Value = {'Nessun dato disponibile.'};
    app.ReplayButton.Enable = 'off';
    app.ExportCurvatureButton.Enable = 'off';
    app.ExportTraceButton.Enable = 'off';
    app.renderRunState();
end
