function selectIntermesh(app, inlet, outlet, source)
%SELECTINTERMESH Simula o riusa il punto richiesto e sincronizza la selezione nelle viste.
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
