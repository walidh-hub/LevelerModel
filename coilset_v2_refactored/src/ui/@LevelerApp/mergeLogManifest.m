function mergeLogManifest(app,manifest)
%MERGELOGMANIFEST Integra nel registro della sessione i riferimenti ai nuovi log.
    if isempty(manifest) || ~isfield(manifest,'Entries') || ...
            isempty(manifest.Entries), return; end
    if isempty(app.LogManifest)
        app.LogManifest = manifest;
    else
        % Un run progressivo ripubblica anche i punti precedenti:
        % ID e' la chiave, non la posizione nell'ultimo manifest.
        first = 1;
        if ~isempty(app.KnownLogEntryCounts) && ...
                isKey(app.KnownLogEntryCounts,manifest.RunID)
            known = app.KnownLogEntryCounts(manifest.RunID);
            if known<=numel(manifest.Entries), first = known+1; end
        end
        for k = first:numel(manifest.Entries)
            entry = manifest.Entries(k);
            found = find(strcmp({app.LogManifest.Entries.ID},entry.ID),1);
            if isempty(found)
                app.LogManifest.Entries(end+1,1) = entry;
            else
                app.LogManifest.Entries(found) = entry;
            end
        end
    end
    if isempty(app.KnownLogEntryCounts)
        app.KnownLogEntryCounts = containers.Map('KeyType','char','ValueType','double');
    end
    app.KnownLogEntryCounts(manifest.RunID) = numel(manifest.Entries);
    app.SelectedLogID = manifest.Entries(end).ID;
    app.Btn_PointLog.Enable = 'on';
end
