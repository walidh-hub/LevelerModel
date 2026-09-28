classdef LevelerApp < matlab.apps.AppBase
    %LEVELERAPP Interfaccia del modello longitudinale e dell'ottimizzazione.
    % Il calcolo vive in Leveler_Kernel / optimizeIntermesh. Questa classe
    % raccoglie gli input e disegna i risultati, senza leggi di materiale.

    properties (Access = public)
        UIFigure
        GridLayoutMain
        LeftSidebar
        DashboardGrid
        Edit_N, Edit_P, Edit_R, Edit_L_before, Edit_L_after
        Edit_I_in, Edit_I_out
        Drop_AxisX, Edit_MinX, Edit_MaxX
        Drop_AxisY, Edit_MinY, Edit_MaxY
        Btn_Run, Btn_Simulate, Btn_LoadSheet, Btn_Pareto, Btn_PointLog
        Check_Live, Lamp_Live
        Check_ShowParetoMarkers
        Check_FollowLatest
        Btn_ShowStress, Btn_ShowHysteresis
        Lbl_SheetInfo, Lbl_Result
        Ax_Machine, Ax_Curvature, Ax_Plastic, Ax_StressMap, Ax_CurvMap, Ax_EnergyMap
        CurrentSheetData = []
        GridResults = []
        CurrentDetailData = []
        ParetoWindow = []
        LoggingOptions = []
        LogManifest = []
        PointLogWindow = []
    end

    properties (SetAccess = private)
        LiveSheetApp = []
        LiveSheetValid = false
    end

    properties (Access = private)
        IsRunning = false
        DetailWindows = gobjects(0)
        StressWindow = gobjects(0)
        StressLayout = gobjects(0)
        StressAxes = gobjects(0)
        HysteresisWindow = gobjects(0)
        HysteresisAxes = gobjects(0)
        HysteresisLabel = gobjects(0)
        HysteresisSlider = gobjects(0)
        SessionMenu
        ActiveLogger = []
        SelectedLogID = ''
        LiveSheetProvider = []
        LiveSheetListeners = {}
        LastSheetEditor = []
        LiveRefreshPending = false
        LiveInputError = ''
        LastEvaluationData = []
        PendingDetailData = []
        StreamPointTraces = {}
        StreamRunCounter = 0
        StreamingRunID = ''
        ManualPointCounter = 0
        ManualPointID = ''
        LastPlotRefreshClock = []
        LastPlotRenderSeconds = 0
        LastDetailRefreshClock = []
        LastDetailRenderSeconds = 0
        PlotsRedrawnSinceFlush = false
        DetailRedrawnSinceFlush = false
        LastRenderedDetailKey = []
        DetailPlotGraphics = []
        HysteresisGraphics = []
        MapGraphics = {[],[],[]}
        StreamLogEntries = []
        LogSummaryCache = []
        KnownLogEntryCounts = []
    end

    methods (Access = public)
        function app = LevelerApp(visibility, liveSheetProvider)
            % visibility='off' serve per le verifiche automatiche dell'UI.
            if nargin < 1, visibility = 'on'; end
            if nargin < 2, liveSheetProvider = []; end
            assert(isempty(liveSheetProvider) || isa(liveSheetProvider,'function_handle'), ...
                'Leveler:InvalidLiveProvider','La sorgente Live deve essere una callback.');
            app.LiveSheetProvider = liveSheetProvider;
            app.LoggingOptions = normalizeLoggingOptions();
            app.createComponents(visibility);
        end

        function ConnectLiveSheet(app, sheetApp)
            % Collegamento esplicito all'editor: niente file temporanei,
            % variabili globali o ricerca di finestre per titolo.
            assert(~app.IsRunning,'Leveler:Busy','Attendere la fine del calcolo.');
            if nargin < 2 || isempty(sheetApp)
                if ~isempty(app.LiveSheetApp) && isvalid(app.LiveSheetApp)
                    sheetApp = app.LiveSheetApp;
                elseif ~isempty(app.LastSheetEditor) && isvalid(app.LastSheetEditor)
                    sheetApp = app.LastSheetEditor;
                elseif ~isempty(app.LiveSheetProvider)
                    sheetApp = app.LiveSheetProvider();
                else
                    sheetApp = [];
                end
                % La Suite puo' essere stata chiusa mentre il simulatore
                % resta aperto: in quel caso l'editor diventa autonomo.
                if isempty(sheetApp)
                    sheet = app.CurrentSheetData;
                    if isempty(sheet), sheet = normalizeSheet(); end
                    sheetApp = SheetSpecApp(sheet,char(app.UIFigure.Visible));
                end
            end
            assert(isa(sheetApp,'SheetSpecApp') && isscalar(sheetApp) && ...
                isvalid(sheetApp) && isgraphics(sheetApp.ControlFigure), ...
                'Leveler:InvalidLiveSource','Collegare una pagina SheetSpecApp aperta.');
            app.detachLiveListeners();
            app.LiveSheetApp = sheetApp;
            app.LastSheetEditor = sheetApp;
            app.Check_Live.Value = true;
            app.LiveRefreshPending = false;
            app.LiveSheetListeners = { ...
                addlistener(sheetApp,'SheetChanged',@(~,~) app.onLiveSheetChanged()), ...
                addlistener(sheetApp,'ObjectBeingDestroyed',@(~,~) app.onLiveSheetClosed())};
            app.refreshLiveSheet();
        end

        function disconnectLiveSheet(app)
            % Spegnendo Live resta l'ultima copia valida, utilizzabile senza
            % editor. La finestra sorgente non viene chiusa né modificata.
            assert(~app.IsRunning,'Leveler:Busy','Attendere la fine del calcolo.');
            app.detachLiveListeners();
            app.LiveSheetApp = [];
            app.LiveSheetValid = false;
            app.LiveRefreshPending = false;
            app.LiveInputError = '';
            app.Check_Live.Value = false;
            app.setLiveIndicator(false,'Live off: using the current sheet snapshot.');
            if ~isempty(app.CurrentSheetData)
                app.Lbl_SheetInfo.Text = formatSheetSummary(app.CurrentSheetData);
                app.Lbl_SheetInfo.FontColor = [0 0.4 0];
                if isempty(app.CurrentDetailData) && isempty(app.GridResults)
                    app.Lbl_Result.Text = 'Live off. Run a simulation with the current sheet snapshot.';
                end
            end
            app.setControlsEnabled(true);
        end

        function setSheet(app, sheet)
            % Normalizzare prima di cambiare stato preserva la sessione
            % corrente se il file in ingresso contiene dati non supportati.
            assert(~app.IsRunning,'Leveler:Busy','Attendere o annullare il calcolo corrente.');
            sheet = normalizeSheet(sheet);
            app.requireFreeSheet(sheet);
            app.disconnectLiveSheet();
            app.applySheetSnapshot(sheet);
        end

        function result = runOptimization(app, options)
            % API utilizzabile anche da uno script, oltre al pulsante RUN.
            if nargin < 2, options = struct(); end
            assert(~app.IsRunning, 'Leveler:Busy', 'Un calcolo e gia in corso.');
            base = app.readParameters();
            bounds = [app.Edit_MinX.Value app.Edit_MaxX.Value; ...
                      app.Edit_MinY.Value app.Edit_MaxY.Value];
            % I risultati cambiano, le finestre restano le stesse. Si parte
            % da un campione vuoto e si pubblica ogni valutazione completata.
            app.invalidateResults();
            app.Check_FollowLatest.Value = true;
            app.IsRunning = true;
            app.setControlsEnabled(false);
            restore = onCleanup(@() app.finishCalculation());
            progress = [];
            progressValue = [];
            progressMessage = [];
            lastProgressRefreshClock = [];
            cancelRequested = false;
            previousProgress = [];
            if ~isfield(options, 'ProgressFcn')
                % Un dialogo modale impedirebbe di aprire e usare le viste.
                progress = uifigure('Name','Intermesh optimization', ...
                    'Position',[500 250 440 170],'WindowStyle','normal', ...
                    'Tag','OptimizationProgress','Visible',app.UIFigure.Visible, ...
                    'CloseRequestFcn',@requestCancel);
                gl = uigridlayout(progress,[3 1]); gl.RowHeight = {44,36,32};
                progressMessage = uilabel(gl,'Text','Waiting for the first evaluation...', ...
                    'WordWrap','on');
                progressValue = uigauge(gl,'linear','Limits',[0 100],'Value',0);
                uibutton(gl,'Text','Cancel after the current evaluation', ...
                    'ButtonPushedFcn',@requestCancel);
            else
                previousProgress = callback('ProgressFcn');
            end
            options.ProgressFcn = @reportProgress;
            closeProgress = onCleanup(@() app.closeProgress(progress));
            previousStart = callback('PointStartFcn');
            previousEnd = callback('PointEndFcn');
            previousEvent = callback('EventFcn');
            previousSnapshot = callback('SnapshotFcn');
            logger = [];
            if app.LoggingOptions.Enabled
                snapshotOptions = options;
                callbacks = {'ProgressFcn','KernelFcn','PointStartFcn', ...
                    'PointEndFcn','EventFcn','SnapshotFcn'};
                for k = 1:numel(callbacks)
                    if isfield(snapshotOptions,callbacks{k})
                        snapshotOptions = rmfield(snapshotOptions,callbacks{k});
                    end
                end
                runInput = struct('Kind','optimization','Base',base, ...
                    'Bounds',bounds,'Options',snapshotOptions);
                logger = LevelerRunLogger(app.LoggingOptions,runInput);
                app.ActiveLogger = logger;
            end
            options.PointStartFcn = @startLoggedPoint;
            options.PointEndFcn = @endLoggedPoint;
            options.EventFcn = @logOptimizationEvent;
            options.SnapshotFcn = @publishSnapshot;
            if ~isfield(options,'KernelFcn'), options.KernelFcn = @runKernel; end
            try
                result = optimizeIntermesh(base, bounds, options);
                if ~isempty(logger)
                    logger.close(result.StopReason);
                    result.LogRunID = logger.RunID;
                end
            catch exception
                if ~isempty(logger)
                    try
                        logger.close('error');
                    catch logException
                        exception = logException;
                    end
                end
                app.ActiveLogger = [];
                rethrow(exception);
            end
            app.ActiveLogger = [];
            app.GridResults = result;
            if ~isempty(logger), app.mergeLogManifest(logger.manifest()); end
            if isempty(app.CurrentDetailData) && ~isempty(result.ParetoIndices)
                % Un KernelFcn personalizzato puo' fornire solo metriche:
                % il dettaglio fisico viene acquisito per il primo campione.
                indices = result.ParetoIndices;
                [~, first] = min(result.Objectives(indices, 1));
                selected = result.Points(indices(first), :);
                app.selectIntermesh(selected(1), selected(2),'optimization_preview');
            elseif isempty(result.ParetoIndices)
                app.Lbl_Result.Text = 'No feasible point found in the evaluated set.';
            end
            app.publishResultViews(true);
            if result.Cancelled
                app.Lbl_Result.Text = sprintf('Cancelled: %d evaluated points. Partial results shown.', ...
                    result.EvaluationCount);
            end
            clear closeProgress restore;

            function value = callback(name)
                value = [];
                if isfield(options,name), value = options.(name); end
                if ~isempty(value) && ~isa(value,'function_handle')
                    error('Leveler:InvalidCallback','%s deve essere una funzione.',name);
                end
            end

            function [metrics,data] = runKernel(p)
                if isempty(logger)
                    [metrics,data] = Leveler_Kernel(p,[],struct('RollStress',false));
                else
                    [metrics,data] = Leveler_Kernel(p,logger.traceSpec(), ...
                        struct('RollStress',false));
                end
                data.p = p; data.Curvature = metrics.Curvature; data.Metrics = metrics;
                % Si conserva il dettaglio dell'ultima valutazione, non una
                % copia di tutta la storia materiale per ogni punto della griglia.
                app.LastEvaluationData = data;
            end

            function startLoggedPoint(index,p,phase)
                app.LastEvaluationData = [];
                if ~isempty(logger), logger.startPoint(index,p,phase,'optimization'); end
                if ~isempty(previousStart), previousStart(index,p,phase); end
            end

            function endLoggedPoint(index,p,status,message,metrics)
                if ~isempty(logger)
                    entry = logger.finishPoint(status,message,metrics);
                    runID = entry.RunID;
                    provenance = 'original/live-summary';
                else
                    runID = app.StreamingRunID;
                    provenance = 'unrecorded';
                    entry = struct('ID',sprintf('%s:%d',runID,index), ...
                        'RunID',runID,'EvaluationID',index,'Input',[p.I_in p.I_out], ...
                        'Status',status,'Source','optimization','Provenance',provenance, ...
                        'Message',message,'File','');
                    if isempty(app.StreamLogEntries)
                        app.StreamLogEntries = entry;
                    else
                        app.StreamLogEntries(end+1,1) = entry;
                    end
                end
                trace = struct('ID',entry.ID, ...
                    'RunID',runID,'EvaluationID',index, ...
                    'Input',[p.I_in p.I_out],'Status',status,'Source','optimization', ...
                    'Provenance',provenance,'Metrics',metrics,'X',[],'Kappa',[], ...
                    'Events',{{}},'Message',message,'Truncated',false);
                if ~isempty(app.LastEvaluationData)
                    trace.X = app.LastEvaluationData.x;
                    trace.Kappa = app.LastEvaluationData.Kappa;
                end
                if isempty(logger)
                    app.StreamPointTraces{index,1} = trace;
                else
                    if isempty(app.LogSummaryCache)
                        app.LogSummaryCache = containers.Map('KeyType','char','ValueType','any');
                    end
                    app.LogSummaryCache(entry.ID) = trace;
                end
                if ~isempty(previousEnd)
                    previousEnd(index,p,status,message,metrics);
                end
            end

            function publishSnapshot(partial)
                app.GridResults = partial;
                if ~isempty(logger), app.mergeLogManifest(logger.manifest()); end
                if ~isempty(app.LastEvaluationData) && ...
                        app.LastEvaluationData.Metrics.Converged
                    % Il dettaglio visualizzato resta coerente con i campi
                    % e i marker finche' viene disegnato il nuovo campione.
                    app.PendingDetailData = app.LastEvaluationData;
                end
                app.publishResultViews(partial.EvaluationCount<=1 || ~partial.IsPartial);
                if ~isempty(previousSnapshot), previousSnapshot(partial); end
            end

            function logOptimizationEvent(event)
                if ~isempty(previousEvent), previousEvent(event); end
                if ~isempty(logger) && (app.LoggingOptions.TraceGradient || ...
                        ~startsWith(char(string(event.Type)),'gradient_'))
                    logger.writeEvent(event);
                end
            end

            function keepGoing = reportProgress(state)
                keepGoing = isvalid(app) && isgraphics(app.UIFigure);
                if ~keepGoing, return; end
                message = sprintf('%s: %d / %d evaluations; %d Pareto points', ...
                    state.Phase, state.EvaluationCount, state.MaxEvaluations, state.ParetoCount);
                if strcmp(state.Phase,'gradient') && isfield(state,'GradientRun') && ...
                        isfield(state,'GradientIteration') && state.GradientRun > 0
                    message = sprintf('%s\nGradient search %d / %d, iteration %d', ...
                        message,state.GradientRun,state.GradientRuns,state.GradientIteration);
                end
                progressRefreshed = ~isempty(progress) && isgraphics(progress) && ...
                    (state.EvaluationCount<=1 || isempty(lastProgressRefreshClock) || ...
                    toc(lastProgressRefreshClock)>=0.25);
                if progressRefreshed
                    progressValue.Value = min(100,100*state.EvaluationCount/max(1,state.MaxEvaluations));
                    progressMessage.Text = message;
                end
                if ~isempty(previousProgress)
                    response = previousProgress(state);
                    if ~((islogical(response) || isnumeric(response)) && ...
                            isscalar(response) && isreal(response) && ...
                            isfinite(response) && any(response==[0 1]))
                        error('Leveler:InvalidCallbackResult', ...
                            'ProgressFcn deve restituire true oppure false.');
                    end
                    keepGoing = logical(response);
                end
                flushClock = tic;
                drawnow limitrate;
                if progressRefreshed, lastProgressRefreshClock = tic; end
                flushSeconds = toc(flushClock);
                if app.DetailRedrawnSinceFlush
                    % La creazione dei diagrammi per rullo non deve frenare
                    % il ritmo delle mappe. Il flush comune va al dettaglio.
                    app.LastDetailRenderSeconds = app.LastDetailRenderSeconds + flushSeconds;
                    app.LastDetailRefreshClock = tic;
                end
                if app.PlotsRedrawnSinceFlush
                    if ~app.DetailRedrawnSinceFlush
                        app.LastPlotRenderSeconds = app.LastPlotRenderSeconds + flushSeconds;
                    end
                    app.LastPlotRefreshClock = tic;
                end
                app.DetailRedrawnSinceFlush = false;
                app.PlotsRedrawnSinceFlush = false;
                keepGoing = keepGoing && ~cancelRequested;
            end

            function requestCancel(~,~)
                cancelRequested = true;
                if ~isempty(progressMessage) && isvalid(progressMessage)
                    progressMessage.Text = 'Cancellation requested. Finishing the current evaluation...';
                end
            end
        end

        function selectIntermesh(app, inlet, outlet, source)
            % I punti del Pareto usano sempre gli input del relativo calcolo.
            if nargin < 4, source = 'manual'; end
            if ~app.IsRunning, app.ensureLiveSheet(); end
            if isempty(app.GridResults)
                p = app.readParameters();
            else
                p = app.GridResults.Base;
            end
            p.I_in = inlet;
            p.I_out = outlet;
            if ~strcmp(source,'optimization_preview')
                app.Check_FollowLatest.Value = false;
            end
            if ~isempty(app.LastEvaluationData) && ...
                    isequal(app.LastEvaluationData.p,p) && app.LastEvaluationData.Metrics.Converged
                app.displayPoint(app.LastEvaluationData);
                app.refreshPointLogWindow();
                return;
            end
            logger = [];
            if app.LoggingOptions.Enabled && ~strcmp(source,'session_restore')
                runInput = struct('Kind',source,'Base',p,'Bounds',[], ...
                    'Options',struct());
                logger = LevelerRunLogger(app.LoggingOptions,runInput);
                logger.startPoint(1,p,source,source);
            end
            try
                if isempty(logger)
                    [metrics,data] = Leveler_Kernel(p);
                else
                    [metrics,data] = Leveler_Kernel(p,logger.traceSpec());
                end
            catch exception
                if ~isempty(logger)
                    logger.finishPoint('kernel_error',exception.message,struct());
                    logger.close('error');
                    app.mergeLogManifest(logger.manifest());
                end
                rethrow(exception);
            end
            if ~isempty(logger)
                pointStatus = 'ok';
                if ~metrics.Converged
                    pointStatus = 'not_converged';
                elseif ~metrics.Stress_Feasible
                    pointStatus = 'stress_limit';
                elseif ~metrics.Feasible
                    pointStatus = 'kernel_infeasible';
                end
                logger.finishPoint(pointStatus,metrics.FailureReason,metrics);
                logger.close(pointStatus);
                app.mergeLogManifest(logger.manifest());
            end
            assert(metrics.Converged, 'Leveler:NotConverged', ...
                'Il calcolo del punto selezionato non e convergente.');
            data.p = p;
            data.Curvature = metrics.Curvature;
            data.Metrics = metrics;
            app.ManualPointCounter = app.ManualPointCounter+1;
            app.ManualPointID = sprintf('%s:manual-%d', ...
                app.StreamingRunID,app.ManualPointCounter);
            app.displayPoint(data);
            app.refreshPointLogWindow();
        end

        function openPareto(app)
            if ~app.IsRunning && app.Check_Live.Value, app.refreshLiveSheet(); end
            result = app.viewResult();
            % I campi IN/OUT possono contenere modifiche ancora da simulare.
            % La selezione rappresenta il risultato effettivamente mostrato.
            index = [];
            if ~isempty(app.CurrentDetailData)
                selected = [app.CurrentDetailData.p.I_in app.CurrentDetailData.p.I_out];
                index = find(all(result.Points == selected,2) & ...
                    result.Feasible(:) & all(isfinite(result.Objectives),2),1);
            end
            if isempty(app.ParetoWindow) || ~isvalid(app.ParetoWindow)
                app.ParetoWindow = ParetoExplorer(result, ...
                    @(inlet,outlet) app.runSafely(@() app.selectIntermesh(inlet,outlet,'pareto')),index);
                app.ParetoWindow.UIFigure.Visible = app.UIFigure.Visible;
            else
                app.ParetoWindow.updateResult(result);
            end
        end

        function saveSession(app, filename)
            assert(~app.IsRunning,'Leveler:Busy','Attendere o annullare il calcolo corrente.');
            if nargin < 2
                [file, folder] = uiputfile('*.mat', 'Save coilset session');
                if isequal(file, 0), return; end
                filename = fullfile(folder, file);
            end
            % La versione 7 aggiunge il lavoro plastico agli obiettivi.
            % Le sessioni 6 conservano le loro due metriche originali.
            machine = app.readParameters(); % Rilegge anche le caselle Live.
            Session.Version = 7;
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

        function sheet = exportExitSheet(app, filename)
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

        function loadSession(app, filename)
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
                isscalar(loaded.Session.Version) && any(loaded.Session.Version == [2 3 4 5 6 7]), ...
                'Leveler:SessionVersion', 'Aprire una sessione coilset di versione da 2 a 7.');
            s = loaded.Session;
            sheet = normalizeSheet(s.Sheet);
            if strcmp(sheet.Initial.Reference,'legacy-loaded') && interactive
                sheet = app.reviewLegacySheet(sheet);
                if isempty(sheet), return; end
            end
            app.requireFreeSheet(sheet);
            previousModel = s.Version < 6;
            if previousModel
                % Recuperiamo gli input, mai mappe/Pareto calcolati con
                % estremi liberi. Le vecchie tracce si riferiscono allo stesso
                % modello superato: non mostrarle come risultati correnti.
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
            app.Edit_R.Value = s.Machine.R;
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
            if previousModel
                app.Lbl_Result.Text = ['Previous session inputs loaded. ' ...
                    'Run again: saved results used the previous free-end model.'];
            end
        end

        function delete(app)
            app.detachLiveListeners();
            app.closePareto();
            if ~isempty(app.PointLogWindow) && isvalid(app.PointLogWindow)
                delete(app.PointLogWindow);
            end
            delete(app.DetailWindows(isgraphics(app.DetailWindows)));
            if isgraphics(app.UIFigure), delete(app.UIFigure); end
        end
    end

    methods (Access = private)
        function result = viewResult(app)
            if ~isempty(app.GridResults)
                result = app.GridResults;
                return;
            end
            bounds = [app.Edit_MinX.Value app.Edit_MaxX.Value; ...
                app.Edit_MinY.Value app.Edit_MaxY.Value];
            if any(bounds(:,2)<=bounds(:,1)), bounds = [0 1;0 1]; end
            result = emptyIntermeshResult([],bounds);
        end

        function publishResultViews(app,force)
            % I dati arrivano ad ogni evaluation. Mappe e Pareto hanno un
            % ritmo rapido; macchina, viste per rullo e log uno indipendente.
            if nargin < 2, force = false; end
            plotsElapsed = Inf; detailElapsed = Inf;
            if ~isempty(app.LastPlotRefreshClock), plotsElapsed = toc(app.LastPlotRefreshClock); end
            if ~isempty(app.LastDetailRefreshClock), detailElapsed = toc(app.LastDetailRefreshClock); end
            [plotsDue,detailDue] = viewRefreshDue(force,plotsElapsed,detailElapsed, ...
                app.LastPlotRenderSeconds,app.LastDetailRenderSeconds);
            % Un nuovo dettaglio richiede anche marker e Pareto aggiornati.
            plotsDue = plotsDue || detailDue;
            if ~plotsDue && ~detailDue, return; end
            result = app.viewResult();
            plotsSeconds = 0;
            if plotsDue
                plotClock = tic;
                if ~isempty(app.ParetoWindow) && isvalid(app.ParetoWindow)
                    app.ParetoWindow.updateResult(result);
                end
                plotsSeconds = toc(plotClock);
            end
            if detailDue
                detailClock = tic;
                if app.Check_FollowLatest.Value && ~isempty(app.PendingDetailData)
                    pending = app.PendingDetailData;
                    if isempty(app.CurrentDetailData) || ...
                            ~isequaln(app.CurrentDetailData.p,pending.p) || ...
                            ~isequaln(app.CurrentDetailData.Metrics,pending.Metrics)
                        app.CurrentDetailData = pending;
                    end
                end
                if ~isempty(app.CurrentDetailData)
                    app.displayPoint(app.CurrentDetailData,false);
                end
                % Anche i fallimenti e un dettaglio fissato hanno nuovi log.
                app.refreshPointLogWindow();
                app.updateViewButtons();
                app.LastDetailRenderSeconds = toc(detailClock);
                app.LastDetailRefreshClock = tic;
                app.DetailRedrawnSinceFlush = true;
            end
            if plotsDue
                plotClock = tic;
                selected = [];
                if ~isempty(app.CurrentDetailData)
                    selected = [app.CurrentDetailData.p.I_in app.CurrentDetailData.p.I_out];
                end
                if result.EvaluationCount>0, app.drawObjectiveMaps(selected); end
                app.updateResultLabel(result);
                app.LastPlotRenderSeconds = plotsSeconds+toc(plotClock);
                app.LastPlotRefreshClock = tic;
                app.PlotsRedrawnSinceFlush = true;
            end
        end

        function displayPoint(app,data,drawMaps)
            if nargin<3, drawMaps = true; end
            app.CurrentDetailData = data;
            p = data.p; metrics = data.Metrics;
            if app.Edit_I_in.Value~=p.I_in, app.Edit_I_in.Value = p.I_in; end
            if app.Edit_I_out.Value~=p.I_out, app.Edit_I_out.Value = p.I_out; end
            key = struct('Parameters',p,'Metrics',metrics);
            if ~isequaln(key,app.LastRenderedDetailKey)
                app.drawDetailPlots();
                app.refreshDetailWindows();
                app.LastRenderedDetailKey = key;
            end
            if drawMaps
                if ~isempty(app.GridResults), app.drawObjectiveMaps([p.I_in p.I_out]); end
                app.updateResultLabel(app.viewResult());
            end
            app.Btn_PointLog.Enable = 'on';
            app.Btn_ShowStress.Enable = 'on';
            app.Btn_ShowHysteresis.Enable = 'on';
            if ~isempty(app.ParetoWindow) && isvalid(app.ParetoWindow) && ~isempty(app.GridResults)
                index = find(all(app.GridResults.Points == [p.I_in p.I_out],2) & ...
                    app.GridResults.Feasible(:) & all(isfinite(app.GridResults.Objectives),2),1);
                if isempty(index)
                    app.ParetoWindow.clearSelection();
                elseif ~isequal(app.ParetoWindow.SelectedIndex,index)
                    app.ParetoWindow.selectPoint(index,false);
                end
            end
        end

        function followLatestPoint(app)
            if app.Check_FollowLatest.Value && ~isempty(app.PendingDetailData)
                app.publishResultViews(true);
            end
        end

        function updateResultLabel(app,result)
            % Il contatore segue le mappe; i valori descrivono sempre il
            % campione effettivamente visualizzato, anche fra due frame.
            if ~isempty(app.CurrentDetailData)
                p = app.CurrentDetailData.p; metrics = app.CurrentDetailData.Metrics;
                initial = diagnoseInitialStress(p.Initial_Sigma,p.t,p.W);
                label = sprintf(['IN %.4g / OUT %.4g mm\n' ...
                    'RMS %.4g -> %.4g MPa\n|curvature| %.4g -> %.4g 1/m'], ...
                    p.I_in,p.I_out,initial.RMS,metrics.Residual_Stress_RMS, ...
                    abs(p.K0)*1000,abs(metrics.Curvature)*1000);
                if isfield(metrics,'Plastic_Work_Per_Length')
                    workLabel = 'Plastic work';
                    if ~isempty(app.GridResults) && size(app.GridResults.Objectives,2)==2
                        workLabel = 'Plastic work (recalculated)';
                    end
                    label = [label newline sprintf('%s %.5g J/m', ...
                        workLabel,metrics.Plastic_Work_Per_Length)];
                end
                if ~metrics.Feasible
                    label = [label newline 'Excluded: ' metrics.FailureReason];
                elseif metrics.No_Contact
                    label = [label newline 'No roll contact; end clamps still bend the sheet.'];
                end
            elseif result.EvaluationCount>0
                label = sprintf('%d completed evaluations. Waiting for a converged point detail.', ...
                    result.EvaluationCount);
            else
                label = 'Run a simulation or optimize the intermeshes.';
            end
            if isfield(result,'IsPartial') && result.IsPartial && result.EvaluationCount>0
                label = [label newline sprintf('Partial results: %d evaluations',result.EvaluationCount)];
            elseif result.Cancelled
                label = [label newline sprintf('Cancelled: %d evaluated points. Partial results shown.', ...
                    result.EvaluationCount)];
            end
            if ~strcmp(app.Lbl_Result.Text,label), app.Lbl_Result.Text = label; end
        end

        function refreshPointLogWindow(app)
            if ~isempty(app.PointLogWindow) && isvalid(app.PointLogWindow)
                app.PointLogWindow.updateManifest(app.pointLogManifest(),app.IsRunning);
            end
        end

        function applySheetSnapshot(app,sheet)
            app.invalidateResults();
            app.CurrentSheetData = sheet;
            app.Lbl_SheetInfo.Text = formatSheetSummary(sheet);
            app.Lbl_SheetInfo.FontColor = [0 0.4 0];
            app.setControlsEnabled(true);
        end

        function toggleLiveSheet(app)
            if app.Check_Live.Value
                try
                    app.ConnectLiveSheet();
                catch exception
                    % La checkbox cambia prima del callback. Se la sorgente
                    % non si apre, ripristinare la modalita' snapshot completa.
                    app.disconnectLiveSheet();
                    rethrow(exception);
                end
            else
                app.disconnectLiveSheet();
            end
        end

        function detachLiveListeners(app)
            for k = 1:numel(app.LiveSheetListeners)
                listener = app.LiveSheetListeners{k};
                if isvalid(listener), delete(listener); end
            end
            app.LiveSheetListeners = {};
        end

        function onLiveSheetChanged(app)
            if ~isvalid(app) || ~isgraphics(app.UIFigure), return; end
            if app.IsRunning
                % Il run conserva lo snapshot iniziale. I nuovi dati vengono
                % applicati alla fine, senza mescolare materiali nella griglia.
                app.LiveRefreshPending = true;
                app.setLiveIndicator(false, ...
                    'Sheet edited during the run: new inputs will be applied when it ends.');
                return;
            end
            app.refreshLiveSheet();
        end

        function onLiveSheetClosed(app)
            if ~isvalid(app) || ~isgraphics(app.UIFigure), return; end
            app.LiveSheetApp = [];
            app.LastSheetEditor = [];
            app.LiveSheetValid = false;
            if app.IsRunning
                app.LiveRefreshPending = true;
                app.setLiveIndicator(false,'Sheet page closed: the current run uses its starting snapshot.');
            else
                app.markLiveUnavailable('Sheet page closed. Switch Live off to use the last valid snapshot.');
            end
        end

        function refreshLiveSheet(app)
            if ~app.Check_Live.Value, return; end
            if app.IsRunning
                app.LiveRefreshPending = true;
                return;
            end
            app.LiveRefreshPending = false;
            if isempty(app.LiveSheetApp) || ~isvalid(app.LiveSheetApp) || ...
                    ~isgraphics(app.LiveSheetApp.ControlFigure)
                app.markLiveUnavailable('No Sheet page connected. Switch Live off and on to reconnect.');
                return;
            end
            try
                sheet = app.LiveSheetApp.getSheet();
                app.requireFreeSheet(sheet);
            catch exception
                app.markLiveUnavailable(exception.message);
                return;
            end
            app.LiveSheetValid = true;
            app.LiveInputError = '';
            if ~isequal(sheet,app.CurrentSheetData)
                app.applySheetSnapshot(sheet);
            end
            app.Lbl_SheetInfo.Text = strrep(formatSheetSummary(sheet),'Loaded sheet:','Live sheet:');
            app.Lbl_SheetInfo.FontColor = [0 0.4 0];
            app.setLiveIndicator(true,'Connected: inputs are read from the Sheet page. Calculation starts only on command.');
            app.setControlsEnabled(true);
        end

        function ensureLiveSheet(app)
            if ~app.Check_Live.Value, return; end
            % Rileggere al comando intercetta anche cambi di Value fatti
            % da uno script senza invocare il callback del controllo.
            if ~app.IsRunning, app.refreshLiveSheet(); end
            assert(app.LiveSheetValid,'Leveler:LiveSheetUnavailable', ...
                'La sorgente Live non e utilizzabile: %s',app.LiveInputError);
        end

        function markLiveUnavailable(app,message)
            app.LiveSheetValid = false;
            app.LiveInputError = message;
            app.invalidateResults();
            app.Lbl_SheetInfo.Text = ['Live sheet unavailable: ' message];
            app.Lbl_SheetInfo.FontColor = [0.75 0.1 0.1];
            app.Lbl_Result.Text = 'Correct the Sheet inputs or switch Live off before calculating.';
            app.setLiveIndicator(false,message);
            app.setControlsEnabled(true);
        end

        function setLiveIndicator(app,valid,message)
            if valid
                app.Lamp_Live.Color = [0 0.65 0.15];
            else
                app.Lamp_Live.Color = [0.75 0.1 0.1];
            end
            app.Lamp_Live.Tooltip = message;
            app.Check_Live.Tooltip = message;
        end

        function p = readParameters(app)
            app.ensureLiveSheet();
            assert(~isempty(app.CurrentSheetData), 'Leveler:MissingSheet', ...
                'Caricare prima un file .sheet.');
            machine = struct('N',app.Edit_N.Value,'P',app.Edit_P.Value, ...
                'R',app.Edit_R.Value,'L_before',app.Edit_L_before.Value, ...
                'L_after',app.Edit_L_after.Value, ...
                'I_in',app.Edit_I_in.Value,'I_out',app.Edit_I_out.Value);
            p = sheetToParameters(app.CurrentSheetData, machine);
            p = validateLevelerParameters(p);
        end

        function prepareAnalysis(app)
            if app.IsRunning, return; end
            % I parametri usati sono salvati insieme ai risultati: riaprire
            % il dialogo, anche dopo loadSession, ripropone gli stessi valori.
            saved = struct();
            if ~isempty(app.GridResults) && isfield(app.GridResults,'Options')
                saved = app.GridResults.Options;
            end
            d = uifigure('Name','Simulation Settings','Position',[450 200 550 570], ...
                'WindowStyle','modal');
            gl = uigridlayout(d,[11 2]); gl.ColumnWidth = {'1x',130};
            gl.RowHeight = {34,34,34,34,34,34,34,34,34,'1x',42};
            uilabel(gl,'Text','Grid points per axis:');
            gridSize = setting('GridSize',10);
            gridEdit = uieditfield(gl,'numeric','Value',gridSize(1),'Limits',[2 Inf], ...
                'RoundFractionalValues','on','Tag','GridPoints', ...
                'Tooltip','N valori di IN e N di OUT: N^2 simulazioni iniziali.');
            uilabel(gl,'Text','Pareto refinement rounds:');
            refineEdit = uieditfield(gl,'numeric','Value',setting('RefinementRounds',2), ...
                'Limits',[0 Inf],'RoundFractionalValues','on','Tag','RefinementRounds', ...
                'Tooltip',['Affinamenti della griglia vicino al Pareto, dopo il gradiente. ' ...
                    'Impostare 0 per usare solo griglia e gradiente.']);
            uilabel(gl,'Text','Maximum kernel evaluations:');
            budgetEdit = uieditfield(gl,'numeric','Value',setting('MaxEvaluations',300), ...
                'Limits',[4 Inf],'RoundFractionalValues','on','Tag','MaxEvaluations', ...
                'Tooltip',['Budget totale, comprese griglia, stima delle derivate, ' ...
                    'tentativi del gradiente e affinamento Pareto.']);
            gradientCheck = uicheckbox(gl,'Text','Enable gradient refinement', ...
                'Value',setting('GradientEnabled',false),'Tag','GradientEnabled', ...
                'ValueChangedFcn',@toggleGradient);
            gradientCheck.Layout.Column = [1 2];
            uilabel(gl,'Text','Maximum iterations per gradient search:');
            iterationsEdit = uieditfield(gl,'numeric','Value',setting('GradientMaxIterations',30), ...
                'Limits',[1 Inf],'RoundFractionalValues','on','Tag','GradientMaxIterations', ...
                'Tooltip',['Massimo per ciascuna delle quattro ricerche: RMS, curvatura, ' ...
                    'lavoro plastico e compromesso a pesi uguali. Il budget totale puo interromperle prima.']);
            uilabel(gl,'Text','Minimum normalized improvement:');
            toleranceEdit = uieditfield(gl,'numeric','Value',setting('GradientTolerance',1e-6), ...
                'Limits',[eps Inf],'Tag','GradientTolerance', ...
                'Tooltip',['Soglia di arresto sul miglioramento del costo normalizzato, ' ...
                    'senza unita: un valore piu piccolo richiede piu precisione.']);
            uilabel(gl,'Text','Initial step [% of intermesh range]:');
            initialStepEdit = uieditfield(gl,'numeric','Value',100*setting('GradientInitialStep',0.1), ...
                'Limits',[1e-6 100],'Tag','GradientInitialStep', ...
                'Tooltip',['Ampiezza iniziale del passo rispetto agli intervalli di IN e OUT. ' ...
                    'Se il risultato peggiora, il passo viene ridotto.']);
            uilabel(gl,'Text','Minimum step [% of intermesh range]:');
            stepToleranceEdit = uieditfield(gl,'numeric', ...
                'Value',100*setting('GradientStepTolerance',1e-4), ...
                'Limits',[1e-6 100],'Tag','GradientStepTolerance', ...
                'Tooltip',['La ricerca termina quando il passo diventa troppo piccolo. ' ...
                    '0.01% equivale a 0.0001 dell''intervallo di intermesh.']);
            logButton = uibutton(gl,'Text','LOG SETTINGS...', ...
                'ButtonPushedFcn',@(~,~) app.openLoggingSettings());
            logButton.Layout.Column = [1 2];
            hint = uilabel(gl,'WordWrap','on','VerticalAlignment','top','Tag','OptimizationHint', ...
                'Text',['Order: grid -> optional gradient -> Pareto refinement. ' ...
                    'Four gradient searches: RMS, curvature, plastic work, equal-weight compromise. ' ...
                    'All trial simulations share the budget; Pareto rounds use what remains. ' ...
                    '0 Pareto rounds: grid + gradient only.']);
            hint.Layout.Column = [1 2];
            start = uibutton(gl,'Text','START OPTIMIZATION','Tag','StartAnalysis', ...
                'ButtonPushedFcn',@startAnalysis);
            start.Layout.Column = [1 2];
            toggleGradient();

            function value = setting(name,defaultValue)
                if isfield(saved,name), value = saved.(name); else, value = defaultValue; end
            end
            function toggleGradient(~,~)
                if gradientCheck.Value, state = 'on'; else, state = 'off'; end
                for field = [iterationsEdit toleranceEdit initialStepEdit stepToleranceEdit]
                    field.Enable = state;
                end
            end
            function startAnalysis(~,~)
                if budgetEdit.Value < gridEdit.Value^2
                    uialert(d,'The budget must include the full grid (points per axis squared).','Invalid budget');
                    return;
                end
                if gradientCheck.Value && stepToleranceEdit.Value > initialStepEdit.Value
                    uialert(d,'The minimum step must not exceed the initial step.','Invalid gradient settings');
                    return;
                end
                options = struct('GridSize',gridEdit.Value,'RefinementRounds',refineEdit.Value, ...
                    'MaxEvaluations',budgetEdit.Value, ...
                    'GradientEnabled',gradientCheck.Value, ...
                    'GradientMaxIterations',iterationsEdit.Value, ...
                    'GradientTolerance',toleranceEdit.Value, ...
                    'GradientInitialStep',initialStepEdit.Value/100, ...
                    'GradientStepTolerance',stepToleranceEdit.Value/100);
                if isfield(saved,'GradientDifferenceStep')
                    options.GradientDifferenceStep = saved.GradientDifferenceStep;
                end
                delete(d);
                app.runSafely(@() app.runOptimization(options));
            end
        end

        function openLoggingSettings(app)
            if app.IsRunning, return; end
            current = normalizeLoggingOptions(app.LoggingOptions);
            d = uifigure('Name','Logging Settings','Position',[500 180 620 570], ...
                'WindowStyle','modal');
            gl = uigridlayout(d,[12 2]);
            gl.ColumnWidth = {240,'1x'};
            gl.RowHeight = {34,34,34,34,34,34,34,34,34,34,'1x',42};
            enabled = uicheckbox(gl,'Text','Enable calculation log', ...
                'Value',current.Enabled,'Tag','LogEnabled', ...
                'ValueChangedFcn',@toggleFields);
            enabled.Layout.Row = 1; enabled.Layout.Column = [1 2];
            label('Log folder',2);
            folder = uieditfield(gl,'text','Value',current.Folder,'Tag','LogFolder');
            folder.Layout.Row = 2; folder.Layout.Column = 2;
            browse = uibutton(gl,'Text','Choose folder...', ...
                'ButtonPushedFcn',@chooseFolder);
            browse.Layout.Row = 3; browse.Layout.Column = [1 2];
            label('Verbosity',4);
            level = uidropdown(gl,'Items',{'results','evaluations', ...
                'diagnostics','full','custom'},'Value',current.Level, ...
                'Tag','LogLevel','ValueChangedFcn',@toggleFields);
            level.Layout.Row = 4; level.Layout.Column = 2;
            label('Every N optimization evaluations',5);
            everyN = uieditfield(gl,'numeric','Value',current.EveryN, ...
                'Limits',[1 Inf],'RoundFractionalValues','on','Tag','LogEveryN');
            everyN.Layout.Row = 5; everyN.Layout.Column = 2;
            label('Maximum detailed trace [MB]',6);
            maxMB = uieditfield(gl,'numeric','Value',current.MaxDetailMB, ...
                'Limits',[1 Inf],'Tag','LogMaxDetailMB');
            maxMB.Layout.Row = 6; maxMB.Layout.Column = 2;
            contact = flag('Contact search and QP iterations',7, ...
                current.TraceContact,'LogContact');
            material = flag('Material return mapping',8, ...
                current.TraceMaterial,'LogMaterial');
            unloading = flag('Initial/final unloading',9, ...
                current.TraceUnloading,'LogUnloading');
            gradient = flag('Optimization gradient steps',10, ...
                current.TraceGradient,'LogGradient');
            note = uilabel(gl,'WordWrap','on','VerticalAlignment','top', ...
                'Text',['Every point keeps its result and full x-curvature array. ' ...
                    'Every N samples detailed solver steps; manual calculations are ' ...
                    'always recorded. Failed points are indexed even when unsampled.']);
            note.Layout.Row = 11; note.Layout.Column = [1 2];
            cancel = uibutton(gl,'Text','Cancel','ButtonPushedFcn',@(~,~) delete(d));
            cancel.Layout.Row = 12; cancel.Layout.Column = 1;
            apply = uibutton(gl,'Text','Apply','ButtonPushedFcn',@applySettings);
            apply.Layout.Row = 12; apply.Layout.Column = 2;
            toggleFields();

            function label(text,row)
                control = uilabel(gl,'Text',text);
                control.Layout.Row = row; control.Layout.Column = 1;
            end
            function control = flag(text,row,value,tag)
                control = uicheckbox(gl,'Text',text,'Value',value,'Tag',tag);
                control.Layout.Row = row; control.Layout.Column = [1 2];
            end
            function chooseFolder(~,~)
                chosen = uigetdir(folder.Value,'Choose calculation log folder');
                if ~isequal(chosen,0), folder.Value = chosen; end
            end
            function toggleFields(~,~)
                state = 'off';
                if enabled.Value, state = 'on'; end
                folder.Enable = state; browse.Enable = state;
                level.Enable = state; maxMB.Enable = state;
                everyN.Enable = 'off';
                if enabled.Value && ~ismember(level.Value,{'results','full'})
                    everyN.Enable = 'on';
                end
                categoryState = 'off';
                if enabled.Value && strcmp(level.Value,'custom')
                    categoryState = 'on';
                end
                for control = [contact material unloading gradient]
                    control.Enable = categoryState;
                end
            end
            function applySettings(~,~)
                selection = struct('Enabled',enabled.Value,'Folder',folder.Value, ...
                    'Level',level.Value,'EveryN',everyN.Value, ...
                    'MaxDetailMB',maxMB.Value, ...
                    'TraceContact',contact.Value,'TraceMaterial',material.Value, ...
                    'TraceUnloading',unloading.Value,'TraceGradient',gradient.Value);
                if strcmp(level.Value,'full') || strcmp(level.Value,'diagnostics')
                    selection.TraceContact = true;
                    selection.TraceMaterial = true;
                    selection.TraceUnloading = true;
                    selection.TraceGradient = true;
                elseif ismember(level.Value,{'results','evaluations'})
                    selection.TraceContact = false;
                    selection.TraceMaterial = false;
                    selection.TraceUnloading = false;
                    selection.TraceGradient = false;
                end
                if strcmp(level.Value,'full'), selection.EveryN = 1; end
                try
                    app.LoggingOptions = normalizeLoggingOptions(selection);
                    delete(d);
                catch exception
                    uialert(d,exception.message,'Invalid logging settings');
                end
            end
        end

        function mergeLogManifest(app,manifest)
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

        function portable = portableLogManifest(app,sessionFile)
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

        function yes = isAbsoluteLogPath(~,path)
            path = char(string(path));
            yes = ~isempty(regexp(path,'^[A-Za-z]:[\\/]|^\\\\','once')) || ...
                startsWith(path,'/');
        end

        function file = resolveLogFile(app,entry)
            file = char(string(entry.File));
            if ~isempty(file) && ~app.isAbsoluteLogPath(file) && ...
                    ~isempty(app.LogManifest)
                file = fullfile(char(string(app.LogManifest.Folder)),file);
            end
        end

        function manifest = pointLogManifest(app)
            manifest = app.LogManifest;
            memory = {};
            if ~isempty(manifest) && ~isempty(app.LogSummaryCache)
                summaries = cell(numel(manifest.Entries),1);
                for k = 1:numel(manifest.Entries)
                    id = manifest.Entries(k).ID;
                    if isKey(app.LogSummaryCache,id), summaries{k} = app.LogSummaryCache(id); end
                end
                manifest.LiveSummaries = summaries;
            end
            if isempty(manifest)
                % Il visualizzatore rimane utile anche se il log era spento:
                % mostra tutti gli esiti e propone un ricalcolo esplicito.
                entries = repmat(struct('ID','','RunID','', ...
                    'EvaluationID',0,'Input',[NaN NaN],'Status','', ...
                    'Source','','Provenance','unrecorded','Message','', ...
                    'File',''),0,1);
                if ~isempty(app.GridResults)
                    r = app.GridResults;
                    if ~isempty(app.StreamLogEntries) && ...
                            numel(app.StreamLogEntries)>=size(r.Points,1)
                        % Le intestazioni sono create una sola volta, alla
                        % conclusione del punto, invece che ad ogni frame.
                        entries = app.StreamLogEntries(1:size(r.Points,1));
                        memory = app.StreamPointTraces(1:size(r.Points,1));
                        manifest = struct('Version',1,'Folder','', ...
                            'RunID',app.StreamingRunID,'Entries',entries,'InputFile','', ...
                            'InMemoryTraces',{memory});
                        return;
                    end
                    memory = cell(size(r.Points,1),1);
                    for k = 1:size(r.Points,1)
                        item = struct('ID',sprintf('%s:%d',app.StreamingRunID,k), ...
                            'RunID',app.StreamingRunID,'EvaluationID',k, ...
                            'Input',r.Points(k,:), ...
                            'Status',r.Status{k},'Source','optimization', ...
                            'Provenance','unrecorded','Message',r.Messages{k}, ...
                            'File','');
                        if k<=numel(app.StreamPointTraces) && ~isempty(app.StreamPointTraces{k})
                            memory{k} = app.StreamPointTraces{k};
                            item.ID = memory{k}.ID;
                            item.RunID = memory{k}.RunID;
                        end
                        entries(end+1,1) = item; %#ok<AGROW>
                    end
                elseif ~isempty(app.CurrentDetailData)
                    p = app.CurrentDetailData.p;
                    entries(1,1) = struct('ID',app.ManualPointID, ...
                        'RunID',app.StreamingRunID,'EvaluationID',1, ...
                        'Input',[p.I_in p.I_out],'Status','ok', ...
                        'Source','manual','Provenance','unrecorded', ...
                        'Message','','File','');
                    memory = {struct('ID',entries.ID,'RunID',app.StreamingRunID, ...
                        'EvaluationID',1,'Input',entries.Input,'Status','ok', ...
                        'Source','manual','Provenance','unrecorded', ...
                        'Metrics',app.CurrentDetailData.Metrics, ...
                        'X',app.CurrentDetailData.x,'Kappa',app.CurrentDetailData.Kappa, ...
                        'Events',{{}},'Message','','Truncated',false)};
                end
                manifest = struct('Version',1,'Folder','', ...
                    'RunID',app.StreamingRunID,'Entries',entries,'InputFile','');
                manifest.InMemoryTraces = memory;
            end
        end

        function openPointLog(app)
            if ~app.IsRunning && app.Check_Live.Value, app.refreshLiveSheet(); end
            manifest = app.pointLogManifest();
            index = find(strcmp({manifest.Entries.ID},app.SelectedLogID),1);
            if isempty(index) && ~isempty(manifest.Entries), index = numel(manifest.Entries); end
            if isempty(app.PointLogWindow) || ~isvalid(app.PointLogWindow)
                app.PointLogWindow = PointLogViewer(manifest,index, ...
                    @(entry) app.replayPoint(entry));
                app.PointLogWindow.UIFigure.Visible = app.UIFigure.Visible;
            end
            app.PointLogWindow.updateManifest(manifest,app.IsRunning);
        end

        function trace = replayPoint(app,entry)
            assert(~app.IsRunning,'Leveler:Busy','Attendere la fine del calcolo.');
            p = [];
            originalFile = app.resolveLogFile(entry);
            if ~isempty(originalFile)
                inputFile = fullfile(fileparts(originalFile),'input.mat');
                if isfile(inputFile)
                    loaded = load(inputFile,'RunInput');
                    if isfield(loaded,'RunInput') && isfield(loaded.RunInput,'Base')
                        p = loaded.RunInput.Base;
                    end
                end
            end
            if isempty(p)
                if ~isempty(app.GridResults)
                    p = app.GridResults.Base;
                else
                    p = app.readParameters();
                end
            end
            p.I_in = entry.Input(1);
            p.I_out = entry.Input(2);
            settings = app.LoggingOptions;
            settings.Enabled = true;
            settings.Level = 'full';
            settings.EveryN = 1;
            settings.TraceContact = true;
            settings.TraceMaterial = true;
            settings.TraceUnloading = true;
            settings.TraceGradient = true;
            logger = LevelerRunLogger(settings,struct('Kind','replay', ...
                'Base',p,'OriginalID',entry.ID));
            logger.startPoint(1,p,'replay','replay');
            try
                metrics = Leveler_Kernel(p,logger.traceSpec());
            catch exception
                if startsWith(exception.identifier,'Leveler:Log')
                    rethrow(exception);
                end
                logger.finishPoint('kernel_error',exception.message,struct());
                logger.close('error');
                fresh = logger.manifest();
                stored = load(fresh.Entries(end).File,'PointTrace');
                trace = stored.PointTrace;
                app.mergeLogManifest(fresh);
                return;
            end
            status = 'ok';
            if ~metrics.Converged, status = 'not_converged'; end
            if ~metrics.Stress_Feasible, status = 'stress_limit'; end
            comparison = app.compareReplay(entry,metrics);
            logger.finishPoint(status,comparison,metrics);
            logger.close(status);
            fresh = logger.manifest();
            stored = load(fresh.Entries(end).File,'PointTrace');
            trace = stored.PointTrace;
            app.mergeLogManifest(fresh);
        end

        function message = compareReplay(app,entry,metrics)
            message = 'Ricalcolo diagnostico; nessuna metrica originale disponibile.';
            originalRMS = NaN;
            originalKappa = NaN;
            originalWork = NaN;
            originalFile = app.resolveLogFile(entry);
            if ~isempty(originalFile) && isfile(originalFile)
                stored = load(originalFile,'PointTrace');
                if isfield(stored,'PointTrace') && isfield(stored.PointTrace,'Metrics')
                    old = stored.PointTrace.Metrics;
                    if isfield(old,'Residual_Stress_RMS')
                        originalRMS = old.Residual_Stress_RMS;
                    end
                    if isfield(old,'Curvature'), originalKappa = old.Curvature; end
                    if isfield(old,'Plastic_Work_Per_Length')
                        originalWork = old.Plastic_Work_Per_Length;
                    end
                end
            elseif (strcmp(char(string(entry.RunID)),'unrecorded') || ...
                    strcmp(char(string(entry.RunID)),app.StreamingRunID)) && ...
                    ~isempty(app.GridResults) && ...
                    entry.EvaluationID >= 1 && ...
                    entry.EvaluationID <= numel(app.GridResults.SignedCurvature) && ...
                    isequal(entry.Input,app.GridResults.Points(entry.EvaluationID,:))
                originalRMS = app.GridResults.Objectives(entry.EvaluationID,1);
                originalKappa = app.GridResults.SignedCurvature(entry.EvaluationID);
                if size(app.GridResults.Objectives,2)>=3
                    originalWork = app.GridResults.Objectives(entry.EvaluationID,3);
                end
            end
            if isfinite(originalRMS) && isfinite(originalKappa)
                message = sprintf(['Ricalcolo rispetto al punto originale: ' ...
                    'Delta RMS %.6g MPa; Delta curvatura %.6g 1/m.'], ...
                    metrics.Residual_Stress_RMS-originalRMS, ...
                    (metrics.Curvature-originalKappa)*1000);
                if isfinite(originalWork) && isfield(metrics,'Plastic_Work_Per_Length')
                    message = [message sprintf(' Delta lavoro plastico %.6g J/m.', ...
                        metrics.Plastic_Work_Per_Length-originalWork)];
                end
            end
        end

        function runSafely(app, action)
            try
                action();
            catch exception
                if isgraphics(app.UIFigure) && strcmp(app.UIFigure.Visible,'on')
                    uialert(app.UIFigure,exception.message,'Calculation error');
                else
                    rethrow(exception);
                end
            end
        end

        function loadSheet(app)
            [file, folder] = uigetfile('*.sheet','Select Sheet File');
            if isequal(file,0), return; end
            loaded = load(fullfile(folder,file),'-mat');
            assert(isfield(loaded,'Sheet'),'Leveler:SheetFile','Il file non contiene Sheet.');
            sheet = normalizeSheet(loaded.Sheet);
            if strcmp(sheet.Initial.Reference,'legacy-loaded')
                sheet = app.reviewLegacySheet(sheet);
                if isempty(sheet), return; end
            end
            app.setSheet(sheet);
        end

        function sheet = reviewLegacySheet(app, sheet)
            % Prepariamo il risultato prima della scelta: la conversione
            % cambia lo stato fisico e non equivale a cambiare etichetta.
            released = releaseSheetState(sheet);
            before = diagnoseInitialStress(sheet.State.Sigma_Res,sheet.Geo.t,sheet.Geo.W);
            after = diagnoseInitialStress(released.State.Sigma_Res,released.Geo.t,released.Geo.W);
            message = sprintf(['This file contains an initial force or bending moment.\n' ...
                'A free release would change:\nK0: %.5g -> %.5g 1/m\n' ...
                'RMS: %.5g -> %.5g MPa\n\n' ...
                'Apply the released state, or open the sheet editor to define a residual profile. ' ...
                'The original file will not be overwritten.'], ...
                sheet.Defects.K0_Geo*1000,released.Defects.K0_Geo*1000,before.RMS,after.RMS);
            choice = uiconfirm(app.UIFigure,message,'Initial state needs review', ...
                'Options',{'Apply free state','Open sheet editor','Cancel'}, ...
                'DefaultOption',2,'CancelOption',3);
            if strcmp(choice,'Apply free state')
                sheet = released;
            elseif strcmp(choice,'Open sheet editor')
                SheetSpecApp(sheet);
                sheet = [];
            else
                sheet = [];
            end
        end

        function requireFreeSheet(~, sheet)
            assert(strcmp(sheet.Initial.Reference,'free'), 'Leveler:InitialStateNeedsReview', ...
                ['La lamiera contiene forza o momento iniziale. Aprirla in SheetSpecApp ' ...
                 'e definire il profilo libero oppure usare esplicitamente releaseSheetState(Sheet).']);
        end

        function invalidateResults(app)
            % Invalidare i dati non equivale a chiudere le viste dell'utente.
            % Le stesse finestre tornano in attesa e ricevono il run successivo.
            app.GridResults = [];
            app.CurrentDetailData = [];
            app.LogManifest = [];
            app.SelectedLogID = '';
            app.LastEvaluationData = [];
            app.PendingDetailData = [];
            app.StreamRunCounter = app.StreamRunCounter+1;
            app.StreamingRunID = sprintf('live-results-%d',app.StreamRunCounter);
            app.ManualPointID = '';
            app.StreamPointTraces = {};
            app.StreamLogEntries = [];
            app.LogSummaryCache = [];
            app.KnownLogEntryCounts = [];
            app.LastPlotRefreshClock = [];
            app.LastPlotRenderSeconds = 0;
            app.LastDetailRefreshClock = [];
            app.LastDetailRenderSeconds = 0;
            app.PlotsRedrawnSinceFlush = false;
            app.DetailRedrawnSinceFlush = false;
            app.LastRenderedDetailKey = [];
            app.DetailPlotGraphics = [];
            app.MapGraphics = {[],[],[]};
            app.Lbl_Result.Text = 'Run a simulation or optimize the intermeshes.';
            axesList = [app.Ax_Machine app.Ax_Curvature app.Ax_Plastic ...
                app.Ax_StressMap app.Ax_CurvMap app.Ax_EnergyMap];
            for ax = axesList, cla(ax); colorbar(ax,'off'); end
            if ~isempty(app.ParetoWindow) && isvalid(app.ParetoWindow)
                app.ParetoWindow.updateResult(app.viewResult(),true);
            end
            app.refreshPointLogWindow();
            app.refreshDetailWindows();
            app.updateViewButtons();
        end

        function closePareto(app)
            if ~isempty(app.ParetoWindow) && isvalid(app.ParetoWindow)
                delete(app.ParetoWindow);
            end
            app.ParetoWindow = [];
        end

        function setControlsEnabled(app, enabled)
            if enabled, state = 'on'; else, state = 'off'; end
            controls = [app.Edit_N app.Edit_P app.Edit_R app.Edit_L_before ...
                app.Edit_L_after app.Edit_I_in app.Edit_I_out ...
                app.Edit_MinX app.Edit_MaxX app.Edit_MinY app.Edit_MaxY];
            for control = controls, control.Enable = state; end
            app.Check_Live.Enable = state;
            app.Btn_LoadSheet.Enable = matlab.lang.OnOffSwitchState(enabled && ~app.Check_Live.Value);
            ready = enabled && ~isempty(app.CurrentSheetData) && ...
                (~app.Check_Live.Value || app.LiveSheetValid);
            app.Btn_Run.Enable = matlab.lang.OnOffSwitchState(ready);
            app.Btn_Simulate.Enable = matlab.lang.OnOffSwitchState(ready);
            app.SessionMenu.Enable = state;
            app.updateViewButtons();
        end

        function updateViewButtons(app)
            early = app.Check_Live.Value;
            hasResult = ~isempty(app.GridResults) && app.GridResults.EvaluationCount>0;
            hasFront = hasResult && ~isempty(app.GridResults.ParetoIndices);
            hasDetail = ~isempty(app.CurrentDetailData);
            app.Btn_Pareto.Enable = matlab.lang.OnOffSwitchState(early || hasFront);
            app.Btn_PointLog.Enable = matlab.lang.OnOffSwitchState(early || hasResult || hasDetail || ~isempty(app.LogManifest));
            app.Btn_ShowStress.Enable = matlab.lang.OnOffSwitchState(early || hasDetail);
            app.Btn_ShowHysteresis.Enable = matlab.lang.OnOffSwitchState(early || hasDetail);
        end

        function finishCalculation(app)
            if isvalid(app) && isgraphics(app.UIFigure)
                app.IsRunning = false;
                if app.LiveRefreshPending, app.refreshLiveSheet(); end
                app.setControlsEnabled(true);
                app.publishResultViews(true);
            end
        end

        function closeProgress(~, progress)
            if ~isempty(progress) && isvalid(progress), delete(progress); end
        end

        function requestClose(app)
            if app.IsRunning
                uialert(app.UIFigure,'Cancel the optimization before closing the window.','Calculation running');
            else
                delete(app);
            end
        end

        function drawObjectiveMaps(app, selected)
            r = app.GridResults;
            % Solo i nodi gia valutati hanno un motivo di esclusione.
            evaluated = min([numel(r.Fail), numel(r.Status), r.GridEvaluationCount]);
            stressLimit = false(size(r.Fail));
            notConverged = false(size(r.Fail));
            otherFailure = false(size(r.Fail));
            failed = r.Fail(1:evaluated);
            failed = failed(:);
            aboveRm = strcmp(r.Status(1:evaluated),'stress_limit');
            aboveRm = aboveRm(:);
            noConvergence = strcmp(r.Status(1:evaluated),'not_converged');
            noConvergence = noConvergence(:);
            stressLimit(1:evaluated) = failed & aboveRm;
            notConverged(1:evaluated) = failed & noConvergence;
            otherFailure(1:evaluated) = failed & ~aboveRm & ~noConvergence;
            drawMap(app.Ax_StressMap,r.S,'Residual stress RMS [MPa]',1);
            drawMap(app.Ax_CurvMap,abs(r.C)*1000,'Final |curvature| [1/m]',2);
            if size(r.Objectives,2)>=3 && isfield(r,'E')
                drawMap(app.Ax_EnergyMap,r.E,'Plastic work [J/m]',3);
            else
                % Non assegnare energia zero a un risultato mai misurato.
                cla(app.Ax_EnergyMap); colorbar(app.Ax_EnergyMap,'off');
                app.MapGraphics{3} = [];
                title(app.Ax_EnergyMap,'Plastic work unavailable | run again');
            end
            function drawMap(ax, values, label, slot)
                h = app.MapGraphics{slot};
                if isempty(h) || ~isgraphics(h.Grid)
                    cla(ax); hold(ax,'on'); grid(ax,'on');
                    h.Surface = gobjects(0); h.Kind = ''; h.Colorbar = gobjects(0);
                    h.Grid = plot(ax,NaN,NaN,'k.','MarkerSize',4,'HitTest','off');
                    h.Stress = plot(ax,NaN,NaN,'kx','MarkerSize',7,'HitTest','off');
                    h.Convergence = plot(ax,NaN,NaN,'^','Color',[0.85 0.2 0], ...
                        'MarkerSize',7,'LineWidth',1.3,'HitTest','off');
                    h.Other = plot(ax,NaN,NaN,'o','Color',[0.65 0 0.65], ...
                        'MarkerSize',7,'LineWidth',1.3,'HitTest','off');
                    h.Pareto = plot(ax,NaN,NaN,'wo','MarkerEdgeColor',[0 0.4 0], ...
                        'MarkerFaceColor','w','MarkerSize',6,'HitTest','off');
                    h.Selected = plot(ax,NaN,NaN,'rp','MarkerFaceColor','r', ...
                        'MarkerSize',13,'HitTest','off');
                    xlabel(ax,'Intermesh IN [mm]'); ylabel(ax,'Intermesh OUT [mm]');
                    xlim(ax,[min(r.X(:)) max(r.X(:))]); ylim(ax,[min(r.Y(:)) max(r.Y(:))]);
                    colormap(ax,'parula'); hold(ax,'off');
                    ax.ButtonDownFcn = @(~,event) app.onMapClick(event);
                end
                values(r.Fail) = NaN;
                finiteValues = values(isfinite(values));
                if ~isempty(finiteValues)
                    finite = isfinite(values);
                    cells = finite(1:end-1,1:end-1) & finite(2:end,1:end-1) & ...
                        finite(1:end-1,2:end) & finite(2:end,2:end);
                    liveMap = isfield(r,'IsPartial') && r.IsPartial;
                    useContour = ~liveMap && max(finiteValues)-min(finiteValues)>1e-12 && any(cells,'all');
                    if liveMap
                        kind = 'image';
                    elseif useContour
                        kind = 'contour';
                    else
                        kind = 'scatter';
                    end
                    if ~strcmp(kind,h.Kind) || ~isgraphics(h.Surface)
                        if isgraphics(h.Surface), delete(h.Surface); end
                        hold(ax,'on');
                        if liveMap
                            % Nel run ogni cella mostra il suo campione reale.
                            % Le celle non calcolate restano trasparenti: si
                            % aggiorna una texture, senza rifare i contorni.
                            h.Surface = image(ax,'XData',[r.X(1,1) r.X(1,end)], ...
                                'YData',[r.Y(1,1) r.Y(end,1)],'CData',values, ...
                                'CDataMapping','scaled','AlphaData',isfinite(values), ...
                                'AlphaDataMapping','none','HitTest','off');
                        elseif useContour
                            [~,h.Surface] = contourf(ax,r.X,r.Y,values,20, ...
                                'LineStyle','none','HitTest','off');
                        else
                            h.Surface = scatter(ax,r.X(:),r.Y(:),24,values(:), ...
                                'filled','HitTest','off');
                        end
                        hold(ax,'off');
                        uistack(h.Surface,'bottom');
                        h.Kind = kind;
                    elseif liveMap
                        if ~isequaln(h.Surface.CData,values)
                            set(h.Surface,'CData',values,'AlphaData',isfinite(values));
                        end
                    elseif useContour
                        if ~isequaln(h.Surface.ZData,values)
                            h.Surface.ZData = values;
                            h.Surface.LevelList = linspace(min(finiteValues),max(finiteValues),20);
                        end
                    else
                        if ~isequaln(h.Surface.CData,values(:)), h.Surface.CData = values(:); end
                    end
                    h.Surface.Visible = 'on';
                    if isempty(h.Colorbar) || ~isgraphics(h.Colorbar)
                        h.Colorbar = colorbar(ax);
                    end
                    h.Colorbar.Visible = 'on';
                else
                    if isgraphics(h.Surface), h.Surface.Visible = 'off'; end
                    if isgraphics(h.Colorbar), h.Colorbar.Visible = 'off'; end
                end
                updateLine(h.Grid,r.X(1:evaluated),r.Y(1:evaluated),'');
                updateLine(h.Stress,r.X(stressLimit),r.Y(stressLimit),'OptimizationStressLimit');
                updateLine(h.Convergence,r.X(notConverged),r.Y(notConverged),'OptimizationNotConverged');
                updateLine(h.Other,r.X(otherFailure),r.Y(otherFailure),'OptimizationOtherFailure');
                points = zeros(0,2);
                if ~isempty(r.ParetoIndices)
                    points = r.Points(r.ParetoIndices,:);
                end
                updateLine(h.Pareto,points(:,1),points(:,2),'OptimizationParetoMarkers');
                h.Pareto.Visible = matlab.lang.OnOffSwitchState(app.Check_ShowParetoMarkers.Value);
                if isempty(selected)
                    updateLine(h.Selected,[],[],'OptimizationSelection');
                else
                    updateLine(h.Selected,selected(1),selected(2),'OptimizationSelection');
                end
                if isfield(r,'IsPartial') && r.IsPartial
                    label = sprintf('%s | partial: %d points',label,r.EvaluationCount);
                end
                if ~strcmp(ax.Title.String,label), ax.Title.String = label; end
                app.MapGraphics{slot} = h;
            end
            function updateLine(line,x,y,tag)
                x = x(:)'; y = y(:)';
                if ~isequaln(line.XData,x) || ~isequaln(line.YData,y)
                    set(line,'XData',x,'YData',y);
                end
                if isempty(x), tag = ''; end
                if ~strcmp(line.Tag,tag), line.Tag = tag; end
            end
        end

        function toggleParetoMarkers(app)
            markerVisibility = 'on';
            if ~app.Check_ShowParetoMarkers.Value
                markerVisibility = 'off';
            end
            for ax = [app.Ax_StressMap app.Ax_CurvMap app.Ax_EnergyMap]
                markers = findall(ax,'Tag','OptimizationParetoMarkers');
                if ~isempty(markers)
                    set(markers,'Visible',markerVisibility);
                end
            end
        end

        function onMapClick(app, event)
            if isempty(app.GridResults), return; end
            % Selezione del campione ammissibile piu vicino, mai interpolato.
            r = app.GridResults;
            candidates = find(r.Feasible);
            if isempty(candidates), return; end
            span = [max(r.X(:))-min(r.X(:)) max(r.Y(:))-min(r.Y(:))];
            distance = sum(((r.Points(candidates,:)-event.IntersectionPoint(1:2))./span).^2,2);
            [~,nearest] = min(distance);
            point = r.Points(candidates(nearest),:);
            app.runSafely(@() app.selectIntermesh(point(1),point(2),'map_selection'));
        end

        function drawDetailPlots(app)
            d = app.CurrentDetailData; p = d.p;
            ax = app.Ax_Machine;
            h = app.DetailPlotGraphics;
            if isempty(h) || numel(h.Rollers)~=p.N || ~isgraphics(h.Sheet)
                cla(ax); hold(ax,'on'); grid(ax,'on'); axis(ax,'equal');
                h.Sheet = patch(ax,'XData',NaN,'YData',NaN, ...
                    'FaceColor',[0.4 0.7 1],'EdgeColor','b','FaceAlpha',0.8);
                h.Rollers = gobjects(1,p.N);
                h.Angles = gobjects(1,p.N);
                for k = 1:p.N
                    h.Rollers(k) = patch(ax,'XData',NaN,'YData',NaN, ...
                        'FaceColor',[0.85 0.85 0.85],'EdgeColor','k');
                end
                h.Contacts = plot(ax,NaN,NaN,'ro','MarkerFaceColor','r');
                for k = 1:p.N
                    h.Angles(k) = text(ax,0,0,'','HorizontalAlignment','center', ...
                        'Color','r','FontSize',8,'Visible','off');
                end
                h.Clamps = gobjects(1,2);
                h.ClampPoints = gobjects(1,2);
                h.ClampLabels = gobjects(1,2);
                for k = 1:2
                    h.Clamps(k) = plot(ax,NaN,NaN,'k-','LineWidth',4,'Tag','SheetClamp');
                    h.ClampPoints(k) = plot(ax,NaN,NaN,'ks','MarkerFaceColor','k', ...
                        'MarkerSize',5,'Tag','SheetClampPoint');
                    h.ClampLabels(k) = text(ax,0,0,'','HorizontalAlignment','center');
                end
                xlabel(ax,'Length [mm]'); ylabel(ax,'Height [mm]'); hold(ax,'off');
                curveAx = app.Ax_Curvature;
                cla(curveAx); hold(curveAx,'on'); grid(curveAx,'on');
                h.CurveArea = area(curveAx,NaN,NaN,'FaceColor','c', ...
                    'FaceAlpha',0.2,'EdgeColor','none');
                h.CurveLine = plot(curveAx,NaN,NaN,'b-','LineWidth',1.5);
                yline(curveAx,0,'k-');
                h.FreeCurvature = yline(curveAx,0,'r--','');
                title(curveAx,'Clamped path curvature');
                ylabel(curveAx,'Curvature [1/m]'); xlabel(curveAx,'Position [mm]');
                hold(curveAx,'off');
                plasticAx = app.Ax_Plastic;
                cla(plasticAx); hold(plasticAx,'on'); grid(plasticAx,'on');
                h.Plastic = area(plasticAx,NaN,NaN,'FaceColor',[1 0.5 0.2],'FaceAlpha',0.4);
                yline(plasticAx,80,'g--','Reference 80%');
                title(plasticAx,'Plastic penetration'); ylabel(plasticAx,'Yielded layers [%]');
                xlabel(plasticAx,'Position [mm]'); ylim(plasticAx,[0 100]); hold(plasticAx,'off');
                app.DetailPlotGraphics = h;
            end
            % Le deformate sono gia integrate nel kernel: nessun secondo
            % calcolo geometrico e nessuna ricostruzione degli assi nel run.
            x = vertcat(d.Segments.x_global);
            y = vertcat(d.Segments.Deflection);
            set(h.Sheet,'XData',[x;flipud(x)],'YData',[y+p.t/2;flipud(y-p.t/2)]);
            angle = linspace(0,2*pi,80);
            for k = 1:p.N
                set(h.Rollers(k),'XData',d.Machine.Xc(k)+p.R*cos(angle), ...
                    'YData',d.Machine.Yc(k)+p.R*sin(angle));
                if d.Machine.Active(k)
                    contactX = d.Machine.Contact_X(k);
                    contactY = d.Machine.Contact_Y(k);
                    set(h.Angles(k),'Position',[contactX contactY+(-1)^(k+1)*p.R/2 0], ...
                        'String',sprintf('%.4f rad',atan(d.Machine.Contact_Slope(k))), ...
                        'Visible','on');
                else
                    h.Angles(k).Visible = 'off';
                end
            end
            active = d.Machine.Active;
            set(h.Contacts,'XData',d.Machine.Contact_X(active), ...
                'YData',d.Machine.Contact_Y(active),'Tag','RollContact');
            % Gli estremi della linea sono incastrati: la curva del kernel
            % arriva ai due riferimenti con quota e pendenza nulle.
            clampHalfHeight = max(p.t,0.12*p.R);
            ends = [x(1) x(end)];
            lengths = [p.L_before p.L_after];
            names = {'L_{in}','L_{out}'};
            for k = 1:2
                set(h.Clamps(k),'XData',[ends(k) ends(k)], ...
                    'YData',[-clampHalfHeight clampHalfHeight]);
                set(h.ClampPoints(k),'XData',ends(k),'YData',0);
                set(h.ClampLabels(k),'Position',[ends(k) -clampHalfHeight-0.12*p.R 0], ...
                    'String',sprintf('%s = %.4g mm',names{k},lengths(k)));
            end
            if ~d.Metrics.Contact_Feasible
                title(ax,'Roll contact geometry not admissible');
            elseif d.Metrics.No_Contact
                title(ax,'Clamped path - no roll contact');
            else
                title(ax,'Clamped machine geometry and roll contacts');
            end
            xlim(ax,[min(x)-0.2*p.P max(x)+0.2*p.P]);
            ylim(ax,[min([y-p.t/2;d.Machine.Yc-1.1*p.R]) ...
                max([y+p.t/2;d.Machine.Yc+1.1*p.R])]);
            ax = app.Ax_Curvature;
            set(h.CurveArea,'XData',d.x,'YData',d.Kappa*1000);
            set(h.CurveLine,'XData',d.x,'YData',d.Kappa*1000);
            h.FreeCurvature.Value = d.Curvature*1000;
            h.FreeCurvature.Label = sprintf('Free after release %.4g 1/m',d.Curvature*1000);
            xlim(ax,[min(d.x) max(d.x)]);
            ax = app.Ax_Plastic;
            set(h.Plastic,'XData',d.x,'YData',d.Plastic_Profile);
            xlim(ax,[min(d.x) max(d.x)]);
        end

        function openStressWindow(app)
            if isempty(app.StressWindow) || ~isgraphics(app.StressWindow)
                app.StressWindow = uifigure('Name','Stress Analysis by Roller', ...
                    'Position',[100 100 1100 650], ...
                    'Tag','StressAnalysisByRoller','Visible',app.UIFigure.Visible);
                app.DetailWindows(end+1) = app.StressWindow;
            end
            app.refreshStressWindow();
        end

        function refreshDetailWindows(app)
            if ~isempty(app.StressWindow) && isgraphics(app.StressWindow)
                app.refreshStressWindow();
            end
            if ~isempty(app.HysteresisWindow) && isgraphics(app.HysteresisWindow)
                app.refreshHysteresisWindow();
            end
        end

        function refreshStressWindow(app)
            d = app.CurrentDetailData;
            if isempty(d)
                if isempty(findall(app.StressWindow,'Tag','StressWaiting'))
                    delete(app.StressWindow.Children);
                    app.StressAxes = gobjects(0);
                    app.StressLayout = gobjects(0);
                    waiting = uigridlayout(app.StressWindow,[1 1]);
                    uilabel(waiting,'Text','Waiting for a completed simulation point.', ...
                        'HorizontalAlignment','center','Tag','StressWaiting');
                end
                return;
            end
            d = completeRollStressData(d,d.p);
            app.CurrentDetailData = d;
            if ~isempty(app.LastEvaluationData) && isequal(app.LastEvaluationData.p,d.p)
                app.LastEvaluationData = d;
            end
            % Nel run N non cambia: gli stessi assi e le stesse linee ricevono
            % i nuovi array. Ricreiamo il layout solo se cambia la macchina.
            if numel(app.StressAxes)~=d.p.N+1 || ~all(isgraphics(app.StressAxes))
                delete(app.StressWindow.Children);
                app.StressLayout = tiledlayout(app.StressWindow,'flow', ...
                    'Padding','compact','TileSpacing','compact');
                app.StressAxes = gobjects(1,d.p.N+1);
                for k = 1:d.p.N
                    ax = nexttile(app.StressLayout);
                    app.StressAxes(k) = ax;
                    hold(ax,'on'); grid(ax,'on');
                    plot(ax,NaN,NaN,'--','Color',[0.5 0.5 0.5], ...
                        'Tag','LoadedStressProfile');
                    plot(ax,NaN,NaN,'b.-','Tag','RollResidualStressProfile');
                    plot(ax,NaN,NaN,'r.','Tag','YieldedFibers');
                    xline(ax,0,'k-');
                    title(ax,sprintf('Roller %d',k));
                    xlabel(ax,'Stress [MPa]'); ylabel(ax,'z [mm]');
                    hold(ax,'off');
                end
                ax = nexttile(app.StressLayout);
                app.StressAxes(end) = ax;
                ax.Tag = 'ExitResidualStress';
                plot(ax,NaN,NaN,'b.-','Tag','ExitResidualStressProfile');
                grid(ax,'on'); title(ax,'Exit - residual stress');
                xlabel(ax,'Stress [MPa]'); ylabel(ax,'z [mm]');
            end
            title(app.StressLayout,sprintf('IN %.4g mm | OUT %.4g mm',d.p.I_in,d.p.I_out));
            % Il kernel campiona tutti e tre i dati del rullo nello stesso
            % punto: contatto effettivo, oppure centro se non e' attivo.
            loadedStress = d.Roll_Loaded_Stress;
            limit = max(10,1.1*max(abs([loadedStress(:);d.Roll_Residuals(:);d.Sigma_Res(:)])));
            for k = 1:d.p.N
                ax = app.StressAxes(k);
                set(findall(ax,'Tag','LoadedStressProfile'), ...
                    'XData',loadedStress(:,k),'YData',d.z);
                set(findall(ax,'Tag','RollResidualStressProfile'), ...
                    'XData',d.Roll_Residuals(:,k),'YData',d.z);
                yielded = d.Yield_Rolls(:,k)>0;
                set(findall(ax,'Tag','YieldedFibers'), ...
                    'XData',loadedStress(yielded,k),'YData',d.z(yielded));
                xlim(ax,[-limit limit]); ylim(ax,[-d.p.t/2 d.p.t/2]);
            end
            ax = app.StressAxes(end);
            set(findall(ax,'Tag','ExitResidualStressProfile'), ...
                'XData',d.Sigma_Res,'YData',d.z);
            xlim(ax,[-limit limit]); ylim(ax,[-d.p.t/2 d.p.t/2]);
        end

        function openHysteresisWindow(app)
            if isempty(app.HysteresisWindow) || ~isgraphics(app.HysteresisWindow)
                halfThickness = 1;
                if ~isempty(app.CurrentDetailData)
                    halfThickness = app.CurrentDetailData.p.t/2;
                elseif ~isempty(app.CurrentSheetData)
                    halfThickness = app.CurrentSheetData.Geo.t/2;
                end
                app.HysteresisWindow = uifigure('Name','Interactive Hysteresis Cycle', ...
                    'Position',[150 150 850 600], ...
                    'Tag','HardeningCycle','Visible',app.UIFigure.Visible);
                app.DetailWindows(end+1) = app.HysteresisWindow;
                gl = uigridlayout(app.HysteresisWindow,[3 1]);
                gl.RowHeight = {'1x',24,60};
                app.HysteresisAxes = uiaxes(gl);
                app.HysteresisLabel = uilabel(gl, ...
                    'Text','Fiber position through thickness [mm]');
                app.HysteresisSlider = uislider(gl, ...
                    'Limits',[-halfThickness halfThickness],'Value',halfThickness, ...
                    'ValueChangedFcn',@(~,~) app.drawHysteresisFiber());
            end
            app.refreshHysteresisWindow();
        end

        function refreshHysteresisWindow(app)
            if isempty(app.CurrentDetailData)
                cla(app.HysteresisAxes);
                app.HysteresisGraphics = [];
                title(app.HysteresisAxes,'Waiting for a completed simulation point.');
                app.HysteresisLabel.Text = 'The material history appears when data are available.';
                app.HysteresisSlider.Enable = 'off';
                return;
            end
            halfThickness = app.CurrentDetailData.p.t/2;
            slider = app.HysteresisSlider;
            slider.Enable = 'on';
            % Il valore scelto resta fisso finche' rientra nel nuovo spessore.
            slider.Value = min(max(slider.Value,-halfThickness),halfThickness);
            slider.Limits = [-halfThickness halfThickness];
            app.drawHysteresisFiber();
        end

        function drawHysteresisFiber(app)
            d = app.CurrentDetailData;
            if isempty(d), return; end
            ax = app.HysteresisAxes;
            [~,index] = min(abs(d.z-app.HysteresisSlider.Value));
            z = d.z(index);
            strain = d.Axial_Strain_History-z*(d.Kappa-d.Initial_Kappa);
            stress = d.Stress_History(:,index);
            h = app.HysteresisGraphics;
            if isempty(h) || numel(h.Rolls)~=d.p.N || ~isgraphics(h.Line)
                cla(ax); hold(ax,'on'); grid(ax,'on');
                h.Line = plot(ax,NaN,NaN,'b-','LineWidth',1.5);
                h.Rolls = gobjects(1,d.p.N);
                h.Labels = gobjects(1,d.p.N);
                for k = 1:d.p.N
                    h.Rolls(k) = plot(ax,NaN,NaN,'ro','MarkerFaceColor','r');
                    h.Labels(k) = text(ax,0,0,sprintf(' R%d',k));
                end
                xlabel(ax,'Strain increment from input state [-]'); ylabel(ax,'Stress [MPa]');
                hold(ax,'off');
                app.HysteresisGraphics = h;
            end
            set(h.Line,'XData',strain,'YData',stress);
            for k = 1:d.p.N
                [~,peak] = min(abs(d.x-d.Machine.Xc(k)));
                set(h.Rolls(k),'XData',strain(peak),'YData',stress(peak));
                h.Labels(k).Position = [strain(peak) stress(peak) 0];
            end
            title(ax,sprintf('IN %.4g mm | OUT %.4g mm | Fiber z = %.3g mm', ...
                d.p.I_in,d.p.I_out,z));
            app.HysteresisLabel.Text = sprintf('Fiber position: %.4g mm',z);
        end

        function validateSavedResults(~, r, bounds)
            fields = {'X','Y','S','C','Fail','Base','Points','Objectives','Feasible','ParetoIndices'};
            assert(isstruct(r) && all(isfield(r,fields)), 'Leveler:SessionResults','Risultati incompleti.');
            validateLevelerParameters(r.Base);
            assert(isequal(size(r.X),size(r.Y),size(r.S),size(r.C),size(r.Fail)), ...
                'Leveler:SessionResults','Dimensioni delle mappe incoerenti.');
            validateattributes(r.Points,{'numeric'},{'2d','ncols',2,'finite','real'});
            validateattributes(r.Objectives,{'numeric'},{'2d','real'});
            assert(size(r.Objectives,1)==size(r.Points,1) && ...
                any(size(r.Objectives,2)==[2 3]), ...
                'Leveler:SessionResults','Occorrono due o tre obiettivi per campione.');
            if size(r.Objectives,2)==3
                assert(isfield(r,'E') && isnumeric(r.E) && isreal(r.E) && ...
                    isequal(size(r.E),size(r.X)), ...
                    'Leveler:SessionResults','Mappa del lavoro plastico assente o incoerente.');
                assert(isfield(r,'GridEvaluationCount') && ...
                    isnumeric(r.GridEvaluationCount) && isreal(r.GridEvaluationCount) && ...
                    isscalar(r.GridEvaluationCount) && isfinite(r.GridEvaluationCount) && ...
                    r.GridEvaluationCount==fix(r.GridEvaluationCount) && ...
                    r.GridEvaluationCount>=0 && ...
                    r.GridEvaluationCount<=min(numel(r.E),size(r.Objectives,1)), ...
                    'Leveler:SessionResults','Numero dei campioni della griglia non valido.');
                energyNodes = r.E(1:r.GridEvaluationCount);
                assert(isequaln(energyNodes(:),r.Objectives(1:r.GridEvaluationCount,3)), ...
                    'Leveler:SessionResults','Mappa e obiettivo del lavoro plastico non corrispondono.');
            end
            assert(numel(r.Feasible)==size(r.Points,1), 'Leveler:SessionResults','Maschera non valida.');
            assert(all(r.Points>=bounds(:,1)' & r.Points<=bounds(:,2)','all'), ...
                'Leveler:SessionResults','Punti fuori dagli intervalli.');
            valid = r.Feasible(:);
            % Il lavoro firmato puo' includere rilascio della memoria
            % cinematica; solo RMS e |curvatura| devono essere non negativi.
            assert(all(isfinite(r.Objectives(valid,:)),'all') && ...
                all(r.Objectives(valid,1:2)>=0,'all'), ...
                'Leveler:SessionResults','Obiettivi non validi.');
            assert(isequal(sort(r.ParetoIndices(:)),find(paretoMask(r.Objectives,valid))), ...
                'Leveler:SessionResults','Frontiera di Pareto incoerente.');
        end

        function createComponents(app, visibility)
            app.UIFigure = uifigure('Name','Leveler Pro - Coilset v3','Position',[50 50 1450 850], ...
                'Visible',visibility,'CloseRequestFcn',@(~,~) app.requestClose());
            menu = uimenu(app.UIFigure,'Text','Session');
            app.SessionMenu = menu;
            uimenu(menu,'Text','Save...','MenuSelectedFcn',@(~,~) app.runSafely(@() app.saveSession()));
            uimenu(menu,'Text','Open...','MenuSelectedFcn',@(~,~) app.runSafely(@() app.loadSession()));
            uimenu(menu,'Text','Export exit sheet...', ...
                'MenuSelectedFcn',@(~,~) app.runSafely(@() app.exportExitSheet()));
            uimenu(menu,'Text','Logging settings...', ...
                'MenuSelectedFcn',@(~,~) app.openLoggingSettings());
            app.GridLayoutMain = uigridlayout(app.UIFigure,[1 2]);
            app.GridLayoutMain.ColumnWidth = {310,'1x'};
            app.LeftSidebar = uipanel(app.GridLayoutMain,'Title','Machine Controls');
            sl = uigridlayout(app.LeftSidebar,[26 4]);
            sl.ColumnWidth = {'1x','1x',48,48};
            sl.RowHeight = [repmat({24},1,11),{118},repmat({27},1,10),{20,20,124,'1x'}];
            sl.RowHeight{19} = 48;
            sl.RowSpacing = 4; sl.Scrollable = 'on';
            labelAt('MACHINE',1,[1 4],true);
            app.Edit_N = numberAt('Rollers N:',2,11,[3 Inf]);
            app.Edit_N.RoundFractionalValues = 'on';
            app.Edit_P = numberAt('Pitch P [mm]:',3,90,[eps Inf]);
            app.Edit_R = numberAt('Radius R [mm]:',4,80,[eps Inf]);
            app.Edit_L_before = numberAt('L before [mm]:',5,90,[eps Inf]);
            app.Edit_L_after = numberAt('L after [mm]:',6,90,[eps Inf]);
            app.Edit_L_before.Tooltip = ...
                'Distance from the entry clamp to the first roller center.';
            app.Edit_L_after.Tooltip = ...
                'Distance from the last roller center to the exit clamp.';
            for control = [app.Edit_N app.Edit_P app.Edit_R ...
                    app.Edit_L_before app.Edit_L_after]
                control.ValueChangedFcn = @(~,~) app.invalidateResults();
            end
            labelAt('PROCESS',7,[1 4],true);
            app.Edit_I_in = numberAt('I_in [mm]:',8,4,[-Inf Inf]);
            app.Edit_I_out = numberAt('I_out [mm]:',9,0.5,[-Inf Inf]);
            app.Btn_Simulate = buttonAt('SIMULATE POINT',10,[1 4], ...
                @() app.runSafely(@() app.selectIntermesh( ...
                    app.Edit_I_in.Value,app.Edit_I_out.Value,'manual')));
            app.Btn_Simulate.Enable = 'off';
            loadRow = uigridlayout(sl,[1 3]);
            loadRow.Layout.Row = 11; loadRow.Layout.Column = [1 4];
            loadRow.ColumnWidth = {'1x',64,18}; loadRow.RowHeight = {'1x'};
            loadRow.Padding = [0 0 0 0]; loadRow.ColumnSpacing = 6;
            app.Btn_LoadSheet = uibutton(loadRow,'Text','Load Sheet', ...
                'ButtonPushedFcn',@(~,~) app.runSafely(@() app.loadSheet()));
            app.Btn_LoadSheet.BackgroundColor = [1 0.8 0.4];
            app.Check_Live = uicheckbox(loadRow,'Text','Live','Value',false, ...
                'Tag','LiveSheetToggle','FontSize',11, ...
                'ValueChangedFcn',@(~,~) app.runSafely(@() app.toggleLiveSheet()));
            app.Lamp_Live = uilamp(loadRow,'Color',[0.75 0.1 0.1],'Tag','LiveSheetLamp');
            app.setLiveIndicator(false,'Live off: load a file or connect the Sheet page.');
            app.Lbl_SheetInfo = labelAt('No sheet loaded.',12,[1 4],false);
            app.Lbl_SheetInfo.WordWrap = 'on'; app.Lbl_SheetInfo.FontSize = 10;
            app.Lbl_SheetInfo.VerticalAlignment = 'top';
            labelAt('OPTIMIZATION',13,[1 2],true);
            labelAt('Min',13,3,false); labelAt('Max',13,4,false);
            app.Drop_AxisX = uidropdown(sl,'Items',{'Intermesh IN [mm]'});
            app.Drop_AxisX.Layout.Row = 14; app.Drop_AxisX.Layout.Column = [1 2];
            app.Drop_AxisY = uidropdown(sl,'Items',{'Intermesh OUT [mm]'});
            app.Drop_AxisY.Layout.Row = 15; app.Drop_AxisY.Layout.Column = [1 2];
            app.Edit_MinX = boundAt(14,3,0); app.Edit_MaxX = boundAt(14,4,6);
            app.Edit_MinY = boundAt(15,3,0); app.Edit_MaxY = boundAt(15,4,2);
            app.Btn_Run = buttonAt('RUN OPTIMIZATION',16,[1 4],@() app.prepareAnalysis());
            app.Btn_Run.BackgroundColor = [0 0.6 0]; app.Btn_Run.FontColor = 'w';
            app.Btn_Run.Enable = 'off';
            app.Btn_Pareto = buttonAt('OPEN PARETO FRONT',17,[1 4],@() app.openPareto());
            app.Btn_Pareto.Enable = 'off';
            app.Btn_PointLog = buttonAt('LOG DEL PUNTO',18,[1 4], ...
                @() app.openPointLog());
            app.Btn_PointLog.Enable = 'off';
            viewOptions = uigridlayout(sl,[2 1]);
            viewOptions.Layout.Row = 19; viewOptions.Layout.Column = [1 4];
            viewOptions.RowHeight = {22,22}; viewOptions.Padding = [0 0 0 0];
            viewOptions.RowSpacing = 2;
            app.Check_ShowParetoMarkers = uicheckbox(viewOptions, ...
                'Text','Show Pareto circles on maps','Value',true, ...
                'ValueChangedFcn',@(~,~) app.toggleParetoMarkers());
            app.Check_FollowLatest = uicheckbox(viewOptions, ...
                'Text','Follow latest evaluated point','Value',true, ...
                'Tag','FollowLatestPoint', ...
                'ValueChangedFcn',@(~,~) app.followLatestPoint());
            labelAt('DETAILS',20,[1 4],true);
            app.Btn_ShowStress = buttonAt('Roll Stress',21,[1 4],@() app.openStressWindow());
            app.Btn_ShowHysteresis = buttonAt('Hardening Cycle',22,[1 4],@() app.openHysteresisWindow());
            app.Btn_ShowStress.Enable = 'off'; app.Btn_ShowHysteresis.Enable = 'off';
            labelAt('X: above Rm.  ^: not converged.',23,[1 4],false);
            labelAt('O: other failure. Green circles: Pareto.',24,[1 4],false);
            app.Lbl_Result = labelAt('Run a simulation or optimize the intermeshes.',25,[1 4],false);
            app.Lbl_Result.WordWrap = 'on'; app.Lbl_Result.FontSize = 10;

            app.DashboardGrid = uigridlayout(app.GridLayoutMain,[1 2]);
            app.DashboardGrid.ColumnWidth = {'1.5x','1x'};
            left = uigridlayout(app.DashboardGrid,[3 1]); left.RowHeight = {'1.2x','1x','1x'};
            app.Ax_Machine = uiaxes(left); title(app.Ax_Machine,'Machine geometry and elastic line');
            app.Ax_Curvature = uiaxes(left); title(app.Ax_Curvature,'Longitudinal curvature');
            app.Ax_Plastic = uiaxes(left); title(app.Ax_Plastic,'Plastic penetration');
            right = uigridlayout(app.DashboardGrid,[3 1]);
            app.Ax_CurvMap = uiaxes(right); title(app.Ax_CurvMap,'Final |curvature| [1/m]');
            app.Ax_StressMap = uiaxes(right); title(app.Ax_StressMap,'Residual stress RMS [MPa]');
            app.Ax_EnergyMap = uiaxes(right); title(app.Ax_EnergyMap,'Plastic work [J/m]');
            app.Ax_EnergyMap.Tag = 'PlasticWorkMap';

            function label = labelAt(text,row,column,bold)
                label = uilabel(sl,'Text',text,'FontSize',11);
                label.Layout.Row = row; label.Layout.Column = column;
                if bold, label.FontWeight = 'bold'; end
            end
            function edit = numberAt(text,row,value,limits)
                labelAt(text,row,[1 2],false);
                edit = uieditfield(sl,'numeric','Value',value,'Limits',limits);
                edit.Layout.Row = row; edit.Layout.Column = [3 4];
            end
            function edit = boundAt(row,column,value)
                edit = uieditfield(sl,'numeric','Value',value, ...
                    'ValueChangedFcn',@(~,~) app.invalidateResults());
                edit.Layout.Row = row; edit.Layout.Column = column;
            end
            function button = buttonAt(text,row,column,callback)
                button = uibutton(sl,'Text',text,'ButtonPushedFcn',@(~,~) callback());
                button.Layout.Row = row; button.Layout.Column = column;
            end
        end
    end
end
