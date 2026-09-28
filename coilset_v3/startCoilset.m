function app = startCoilset()
%STARTCOILSET Avvia la versione coilset v3 dalla sua cartella.
% Le classi hanno volutamente gli stessi nomi della versione originale.
% Chiudere le vecchie app prima di cambiare versione; una nuova sessione
% MATLAB evita di riutilizzare classi gia' caricate da un'altra cartella.
folder = fileparts(mfilename('fullpath'));
loaded = inmem('-completenames');
names = {'LevelerSuite','LevelerApp','SheetSpecApp'};
for k = 1:numel(names)
    for j = 1:numel(loaded)
        [source, name] = fileparts(loaded{j});
        if strcmp(name,names{k}) && ~strcmpi(source,folder)
            error('Leveler:VersionConflict', ...
                'La classe %s e gia caricata da %s. Chiudere le app e usare una nuova sessione MATLAB.', ...
                name,source);
        end
    end
end
cd(folder);
addpath(folder,'-begin');
app = LevelerSuite();
end
