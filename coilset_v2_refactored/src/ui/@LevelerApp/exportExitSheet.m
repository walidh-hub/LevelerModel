function sheet = exportExitSheet(app, filename)
%EXPORTEXITSHEET Esporta lo stato residuo di uscita come nuova lamiera.
    % Il nuovo passaggio deve partire dallo stato finale completo,
    % non solo dal coilset o da un valore RMS.
    assert(~app.IsRunning,'Leveler:Busy','Attendere la fine del calcolo.');
    app.ensureLiveSheet();
    assert(~isempty(app.CurrentDetailData),'Leveler:NoExitState', ...
        'Simulare prima un punto per esportare lo stato in uscita.');
    d = app.CurrentDetailData;
    assert(d.Metrics.Feasible,'Leveler:InfeasibleExitState', ...
        'Non esportare come lamiera trattata un punto non ammissibile.');
    sheet = app.CurrentSheetData;
    sheet.Defects.K0_Geo = d.Curvature;
    sheet.Defects.Sig_Long = 0;
    sheet.State.Sigma_Res = d.Sigma_Res;
    sheet.State.Alpha_Final = d.Alpha_Final;
    sheet.State.Eps_Pl_Final = d.Eps_Pl_Final;
    sheet.Initial.ProfileType = 'sampled';
    sheet.Initial.Coefficients = [0 0 0];
    sheet.Initial.Source = 'simulated';
    sheet.Initial.Memory = 'preserved';
    sheet.Initial.Reference = 'free';
    sheet.Initial.Notes = sprintf('Leveler exit: intermesh IN %.6g, OUT %.6g mm.', ...
        d.p.I_in,d.p.I_out);
    sheet = normalizeSheet(sheet);
    if nargin < 2
        [file,folder] = uiputfile('*.sheet','Export free exit state');
        if isequal(file,0), return; end
        filename = fullfile(folder,file);
    end
    Sheet = sheet; % Nome della variabile nel formato .sheet.
    save(filename,'Sheet','-mat');
end
