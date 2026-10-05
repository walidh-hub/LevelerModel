function updateManifest(app, manifest, isRunning)
    % Aggiorna il run nella stessa finestra. Gli ID restano stabili
    % anche se le voci vengono riordinate o aggiunte al manifest.
    if isempty(app.UIFigure) || ~isgraphics(app.UIFigure), return; end
    previousKey = '';
    if ~isempty(app.SelectedIndex) && ...
            app.SelectedIndex <= numel(app.Manifest.Entries)
        previousKey = app.entryKey( ...
            app.Manifest.Entries(app.SelectedIndex), app.SelectedIndex);
    end
    app.Manifest = app.normalizeManifest(manifest);
    if nargin >= 3
        validateattributes(isRunning, {'logical','numeric'}, {'scalar'});
        app.IsRunning = logical(isRunning);
    end
    app.FollowLatestCheckBox.Value = logical(app.FollowLatest);
    count = numel(app.Manifest.Entries);
    if count == 0
        % Il reset del run libera anche le tracce memorizzate: una
        % finestra persistente non deve accumulare tutti i run passati.
        app.ReplayTraces = containers.Map('KeyType','char','ValueType','any');
        app.refreshPointSelector(0);
        app.showEmptyManifest();
        return;
    end
    index = count;
    if ~app.FollowLatest
        index = 1;
        for k = 1:count
            if strcmp(app.entryKey(app.Manifest.Entries(k),k), previousKey)
                index = k;
                break;
            end
        end
    end
    app.refreshPointSelector(index);
    app.selectPoint(index);
end
