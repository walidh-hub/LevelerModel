function trace = replayPoint(app,entry)
%REPLAYPOINT Ricalcola un punto con acquisizione di dettaglio e provenienza esplicita.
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
