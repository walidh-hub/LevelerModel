function file = resolveLogFile(app,entry)
%RESOLVELOGFILE Risolve il percorso di una traccia rispetto alla cartella del registro.
    file = char(string(entry.File));
    if ~isempty(file) && ~app.isAbsoluteLogPath(file) && ...
            ~isempty(app.LogManifest)
        file = fullfile(char(string(app.LogManifest.Folder)),file);
    end
end
