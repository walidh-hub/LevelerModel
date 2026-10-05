function clearHiddenEventTables(app)
    % Una tabella gia' consultata puo' avere un grande payload.
    % Il nuovo punto libera quello nascosto e lo ricrea su richiesta.
    if ~isequal(app.Tabs.SelectedTab,app.ContactTab) && ...
            ~isempty(app.ContactTable.Data)
        app.ContactTable.Data = cell(0,numel(app.ContactTable.ColumnName));
        app.ContactDetails.Data = cell(0,4);
    end
    if ~isequal(app.Tabs.SelectedTab,app.MaterialTab) && ...
            ~isempty(app.MaterialTable.Data)
        app.MaterialTable.Data = cell(0,numel(app.MaterialTable.ColumnName));
        app.MaterialDetails.Data = cell(0,4);
    end
end
