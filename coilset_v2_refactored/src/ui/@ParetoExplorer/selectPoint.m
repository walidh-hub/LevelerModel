function selectPoint(app, index, notify)
    % notify=false allinea il Pareto a una selezione fatta altrove,
    % senza rimandare il medesimo evento alla finestra principale.
    if nargin < 3, notify = true; end
    validateattributes(notify, {'logical'}, {'scalar'});
    if notify && app.IsApplying, return; end
    app.validateSelection(index);
    app.SelectedIndex = index;
    if notify
        app.applySelection();
    else
        app.updateLimits();
    end
end
