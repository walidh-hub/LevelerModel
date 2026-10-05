function renderActiveTab(app)
    if isempty(app.Trace) || isempty(app.Tabs) || ...
            ~isgraphics(app.Tabs) || isempty(app.Tabs.SelectedTab)
        return;
    end
    selected = app.Tabs.SelectedTab;
    if app.DeferredTraceDetails && (isequal(selected,app.ContactTab) || ...
            isequal(selected,app.MaterialTab) || isequal(selected,app.RawTab))
        % La selezione di una tab di dettaglio legge una sola traccia
        % originale. Non lancia il kernel e non ricrea la finestra.
        app.selectPoint(app.SelectedIndex);
        return;
    end
    if isequal(selected,app.ContactTab) && app.ContactDirty
        app.rebuildContactFilters(app.Trace.Events);
        app.renderContact();
        app.ContactDirty = false;
    elseif isequal(selected,app.MaterialTab) && app.MaterialDirty
        app.rebuildMaterialFilters(app.Trace.Events);
        app.renderMaterial();
        app.MaterialDirty = false;
    elseif isequal(selected,app.RawTab) && app.RawDirty
        app.renderRaw();
        app.RawDirty = false;
    end
end
