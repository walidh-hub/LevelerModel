function result = runOptimization(app, options)
%RUNOPTIMIZATION Coordina ottimizzatore, avanzamento, annullamento, log e viste progressive.
    % API utilizzabile anche da uno script, oltre al pulsante RUN.
    if nargin < 2, options = struct(); end
    assert(~app.IsRunning, 'Leveler:Busy', 'Un calcolo e gia in corso.');
    base = app.readParameters();
    bounds = [app.Edit_MinX.Value app.Edit_MaxX.Value; ...
              app.Edit_MinY.Value app.Edit_MaxY.Value];
    % Rifiutare gli intervalli prima di cancellare i risultati o
    % bloccare i comandi. Il solver mantiene anche la sua verifica.
    validateattributes(bounds, {'numeric'}, {'real','finite','size',[2 2]});
    if any(bounds(:,1) >= bounds(:,2))
        error('Leveler:InvalidBounds', ...
            'Ogni limite minimo di intermesh deve essere inferiore al massimo.');
    end
    validateattributes(options, {'struct'}, {'scalar'});
    progress = [];
    progressValue = [];
    progressMessage = [];
    lastProgressRefreshClock = [];
    cancelRequested = false;
    previousProgress = [];
    logger = [];
    restore = onCleanup(@() app.finishCalculation());
    try
        % I risultati cambiano, le finestre restano le stesse. Si parte
        % da un campione vuoto e si pubblica ogni valutazione completata.
        app.invalidateResults();
        app.Check_FollowLatest.Value = true;
        app.IsRunning = true;
        app.setControlsEnabled(false);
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
        result = optimizeIntermesh(base, bounds, options);
        if ~isempty(logger)
            logger.close(result.StopReason);
            result.LogRunID = logger.RunID;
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
    catch exception
        if ~isempty(logger)
            try
                logger.close('error');
            catch logException
                exception = addCause(exception,logException);
            end
        end
        app.ActiveLogger = [];
        % Le callback annidate della finestra trattengono questo
        % workspace: non affidarsi alla sola uscita dallo scope per
        % eseguire onCleanup. Eliminare prima la finestra, poi
        % ripristinare esplicitamente i comandi anche su errore.
        app.closeProgress(progress);
        clear closeProgress restore;
        rethrow(exception);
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
            message = sprintf('%s\nGradient search %d / 3, iteration %d', ...
                message,state.GradientRun,state.GradientIteration);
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
        if ~isvalid(app) || ~app.IsRunning
            if ~isempty(progress) && isgraphics(progress), delete(progress); end
            return;
        end
        cancelRequested = true;
        if ~isempty(progressMessage) && isvalid(progressMessage)
            progressMessage.Text = 'Cancellation requested. Finishing the current evaluation...';
        end
    end
end
