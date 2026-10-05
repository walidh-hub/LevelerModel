function folder = setupCoilset()
%SETUPCOILSET Configura solo i moduli runtime di questa versione.
%   folder = setupCoilset() non apre finestre. Porta la cartella corrente
%   alla radice del progetto, per evitare che un'altra LevelerApp nella
%   cartella corrente preceda i nostri moduli nel path MATLAB.
%   Test, ricerca e script per figure vengono aggiunti solo su richiesta.
%
% Non usare addpath(genpath(...)): le cartelle @Class e +package vengono
% gestite da MATLAB tramite le sole cartelle padre.
folder = fileparts(mfilename('fullpath'));
loaded = inmem('-completenames');
classNames = {'LevelerSuite','LevelerApp','SheetSpecApp', ...
    'ParetoExplorer','PointLogViewer','LevelerRunLogger'};
for index = 1:numel(loaded)
    [source,name] = fileparts(loaded{index});
    if ismember(name,classNames) && ...
            ~startsWith([source filesep],[folder filesep],'IgnoreCase',true)
        error('Leveler:VersionConflict', ...
            ['La classe %s e gia caricata da %s. Usare una nuova sessione ' ...
             'MATLAB prima di cambiare distribuzione.'],name,source);
    end
end
cd(folder);
modules = {'ui','sheet','physics','optimization','logging'};
for index = 1:numel(modules)
    addpath(fullfile(folder,'src',modules{index}),'-begin');
end
addpath(folder,'-begin');
end
