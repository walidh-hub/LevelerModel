function portable = portableLogManifest(app,sessionFile)
%PORTABLELOGMANIFEST Copia le tracce necessarie accanto alla sessione salvata.
    % Copiare solo i file riferiti dal manifest. La sessione resta
    % trasportabile insieme alla sua cartella *_logs, anche se i log
    % originali sono stati creati in una directory diversa.
    portable = app.LogManifest;
    if isempty(portable) || ~isfield(portable,'Entries') || ...
            isempty(portable.Entries), return; end
    [sessionDir,stem] = fileparts(sessionFile);
    if isempty(sessionDir), sessionDir = pwd; end
    baseName = [stem '_logs'];
    bundleName = baseName;
    suffix = 1;
    while isfolder(fullfile(sessionDir,bundleName))
        bundleName = sprintf('%s_%d',baseName,suffix);
        suffix = suffix+1;
    end
    bundleDir = fullfile(sessionDir,bundleName);
    [ok,message] = mkdir(bundleDir);
    assert(ok,'Leveler:LogIO','Impossibile preparare il log della sessione: %s',message);
    sourceFolders = {};
    targetNames = {};
    for k = 1:numel(portable.Entries)
        file = char(string(portable.Entries(k).File));
        if isempty(file), continue; end
        if ~app.isAbsoluteLogPath(file)
            file = fullfile(char(string(app.LogManifest.Folder)),file);
        end
        if ~isfile(file)
            portable.Entries(k).File = file;
            continue;
        end
        sourceFolder = fileparts(file);
        group = find(strcmp(sourceFolders,sourceFolder),1);
        if isempty(group)
            group = numel(sourceFolders)+1;
            sourceFolders{group} = sourceFolder; %#ok<AGROW>
            safeID = regexprep(char(string(portable.Entries(k).RunID)), ...
                '[^A-Za-z0-9_-]','_');
            targetNames{group} = sprintf('run_%03d_%s',group,safeID); %#ok<AGROW>
            destination = fullfile(bundleDir,targetNames{group});
            [ok,message] = mkdir(destination);
            assert(ok,'Leveler:LogIO','Impossibile copiare il log: %s',message);
            for support = {'input.mat','events.jsonl'}
                source = fullfile(sourceFolder,support{1});
                if isfile(source)
                    [ok,message] = copyfile(source,destination);
                    assert(ok,'Leveler:LogIO','Impossibile copiare il log: %s',message);
                end
            end
        end
        [~,name,extension] = fileparts(file);
        [ok,message] = copyfile(file,fullfile(bundleDir,targetNames{group}));
        assert(ok,'Leveler:LogIO','Impossibile copiare il punto: %s',message);
        portable.Entries(k).File = fullfile(bundleName, ...
            targetNames{group},[name extension]);
    end
    portable.Folder = sessionDir;
    portable.InputFile = '';
end
