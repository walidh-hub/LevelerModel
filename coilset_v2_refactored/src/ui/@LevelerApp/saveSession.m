function saveSession(app, filename)
%SAVESESSION Salva input, risultati e riferimenti portabili ai log della sessione.
    assert(~app.IsRunning,'Leveler:Busy','Attendere o annullare il calcolo corrente.');
    if nargin < 2
        [file, folder] = uiputfile('*.mat', 'Save coilset session');
        if isequal(file, 0), return; end
        filename = fullfile(folder, file);
    end
    % La versione 8 interpola I_in/I_out sui soli rulli superiori.
    % Le mappe precedenti non corrispondono alla geometria di contatto attuale.
    machine = app.readParameters(); % Rilegge anche le caselle Live.
    Session.Version = 8;
    Session.Sheet = normalizeSheet(app.CurrentSheetData);
    Session.Machine = machine;
    Session.Bounds = [app.Edit_MinX.Value app.Edit_MaxX.Value; ...
                      app.Edit_MinY.Value app.Edit_MaxY.Value];
    Session.Results = app.GridResults;
    Session.Selected = [app.Edit_I_in.Value app.Edit_I_out.Value];
    Session.HasDetail = ~isempty(app.CurrentDetailData);
    Session.LoggingOptions = app.LoggingOptions;
    Session.LogManifest = app.portableLogManifest(filename);
    if Session.HasDetail
        Session.Selected = [app.CurrentDetailData.p.I_in app.CurrentDetailData.p.I_out];
    end
    save(filename, 'Session', '-mat');
end
