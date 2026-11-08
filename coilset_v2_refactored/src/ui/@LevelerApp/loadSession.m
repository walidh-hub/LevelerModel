function loadSession(app, filename)
%LOADSESSION Valida una sessione salvata e ripristina input, risultati e log.
    assert(~app.IsRunning,'Leveler:Busy','Attendere o annullare il calcolo corrente.');
    interactive = nargin < 2;
    if interactive
        [file, folder] = uigetfile('*.mat', 'Open coilset session');
        if isequal(file, 0), return; end
        filename = fullfile(folder, file);
    end
    loaded = load(filename, '-mat');
    assert(isfield(loaded,'Session') && isstruct(loaded.Session) && ...
        isscalar(loaded.Session) && isfield(loaded.Session,'Version') && ...
        isscalar(loaded.Session.Version) && any(loaded.Session.Version == [2 3 4 5 6 7 8]), ...
        'Leveler:SessionVersion', 'Aprire una sessione coilset di versione 2, 3, 4, 5, 6, 7 o 8.');
    s = loaded.Session;
    sheet = normalizeSheet(s.Sheet);
    if strcmp(sheet.Initial.Reference,'legacy-loaded') && interactive
        sheet = app.reviewLegacySheet(sheet);
        if isempty(sheet), return; end
    end
    app.requireFreeSheet(sheet);
    previousPitchConvention = s.Version < 7;
    previousGeometry = s.Version < 8;
    if previousPitchConvention
        % Le versioni precedenti misuravano P tra rulli alternati. La nuova
        % convenzione usa P sulla stessa bancata, quindi raddoppiamo P per
        % conservare la disposizione fisica salvata.
        s.Machine.P = 2*s.Machine.P;
    end
    if previousGeometry
        % I risultati delle sessioni precedenti usano un'altra geometria
        % dei rulli o un'altra assegnazione degli intermesh.
        % La sessione corrente cambia solo dopo
        % che tutti gli ingressi sono stati controllati.
        s.Results = [];
        s.HasDetail = false;
        s.LogManifest = [];
    end
    s.Machine = validateLevelerParameters(s.Machine);
    validateattributes(s.Bounds, {'numeric'}, {'size',[2 2],'finite','real'});
    assert(all(s.Bounds(:,2)>s.Bounds(:,1)), 'Leveler:Bounds', 'Intervalli non validi.');
    validateattributes(s.Selected, {'numeric'}, {'size',[1 2],'finite','real'});
    if ~isempty(s.Results)
        app.validateSavedResults(s.Results, s.Bounds);
        expected = validateLevelerParameters(sheetToParameters(sheet, s.Machine));
        actualBase = validateLevelerParameters(s.Results.Base);
        fields = {'N','P','R','L_before','L_after','t','W','E','Sy', ...
                  'H_iso','H_kin','K0','Rm','ModelType', ...
                  'Initial_Sigma','Initial_Alpha','Initial_Eps_Pl','Initial_Kappa'};
        if expected.ModelType == 2
            fields = [fields, {'K_hol','n_hol'}];
        end
        for k = 1:numel(fields)
            name = fields{k};
            assert(isequal(expected.(name), actualBase.(name)), ...
                'Leveler:SessionMismatch', 'I risultati non corrispondono agli input salvati.');
        end
    end
    hasDetail = ~isempty(s.Results);
    if isfield(s,'HasDetail'), hasDetail = s.HasDetail; end
    if hasDetail
        candidate = sheetToParameters(sheet,s.Machine);
        candidate.I_in = s.Selected(1); candidate.I_out = s.Selected(2);
        metrics = Leveler_Kernel(candidate);
        assert(metrics.Converged,'Leveler:NotConverged', ...
            'Il punto salvato non converge; la sessione corrente rimane invariata.');
    end
    app.setSheet(sheet);
    app.LoggingOptions = normalizeLoggingOptions();
    if isfield(s,'LoggingOptions')
        app.LoggingOptions = normalizeLoggingOptions(s.LoggingOptions);
    end
    app.LogManifest = [];
    if isfield(s,'LogManifest') && isstruct(s.LogManifest)
        app.LogManifest = s.LogManifest;
        % I percorsi relativi del bundle seguono la sessione
        % anche quando file e cartella *_logs vengono spostati.
        if isfield(app.LogManifest,'Entries') && ...
                ~isempty(app.LogManifest.Entries)
            [sessionDir,~,~] = fileparts(filename);
            if isempty(sessionDir), sessionDir = pwd; end
            app.LogManifest.Folder = sessionDir;
        end
    end
    app.Edit_N.Value = s.Machine.N;
    app.Edit_P.Value = s.Machine.P;
    % Session files store the kernel radius for compatibility with versions 2–6.
    app.Edit_Diameter.Value = 2*s.Machine.R;
    app.Edit_L_before.Value = s.Machine.L_before;
    app.Edit_L_after.Value = s.Machine.L_after;
    app.Edit_MinX.Value = s.Bounds(1,1); app.Edit_MaxX.Value = s.Bounds(1,2);
    app.Edit_MinY.Value = s.Bounds(2,1); app.Edit_MaxY.Value = s.Bounds(2,2);
    app.GridResults = s.Results;
    app.Edit_I_in.Value = s.Selected(1); app.Edit_I_out.Value = s.Selected(2);
    if hasDetail
        app.selectIntermesh(s.Selected(1),s.Selected(2),'session_restore');
    elseif ~isempty(s.Results)
        app.drawObjectiveMaps([]);
    end
    if ~isempty(s.Results) && ~isempty(s.Results.ParetoIndices)
        app.Btn_Pareto.Enable = 'on';
    end
    if ~isempty(s.Results) || ~isempty(app.LogManifest) || hasDetail
        app.Btn_PointLog.Enable = 'on';
    end
    app.publishResultViews(true);
    if previousGeometry
        app.Lbl_Result.Text = ['Previous session inputs loaded. ' ...
            'Run again: saved results used a previous roller geometry.'];
    end
end
