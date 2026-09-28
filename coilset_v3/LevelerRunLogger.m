classdef LevelerRunLogger < handle
    %LEVELERRUNLOGGER Store one calculation's point-indexed diagnostic trace.
    % The JSONL file is a readable index. Large numeric events stay in the
    % MAT file of their evaluation so the UI can open one point at a time.

    properties (SetAccess = private)
        Options
        Folder
        RunID
        Entries
    end

    properties (Access = private)
        FileID = -1
        Current = []
        DetailBytes = 0
        DetailTruncated = false
        Clock
    end

    methods
        function logger = LevelerRunLogger(options,runInput)
            logger.Options = normalizeLoggingOptions(options);
            assert(logger.Options.Enabled,'Leveler:InvalidLogOptions', ...
                'Il log deve essere abilitato per creare un logger.');
            logger.Entries = repmat(logger.emptyEntry(),0,1);
            logger.Clock = tic;
            root = logger.Options.Folder;
            if ~isfolder(root)
                [ok,message] = mkdir(root);
                assert(ok,'Leveler:LogIO','Impossibile creare la cartella del log: %s',message);
            end
            stamp = char(datetime('now','Format','yyyyMMdd_HHmmss_SSS'));
            for suffix = 1:1000
                name = sprintf('leveler_%s_%03d',stamp,suffix);
                folder = fullfile(root,name);
                if ~isfolder(folder), break; end
            end
            assert(~isfolder(folder),'Leveler:LogIO', ...
                'Impossibile trovare un nome libero per il log.');
            [ok,message] = mkdir(folder);
            assert(ok,'Leveler:LogIO','Impossibile creare la cartella del log: %s',message);
            logger.Folder = folder;
            logger.RunID = name;
            try
                RunInput = runInput;
                save(fullfile(folder,'input.mat'),'RunInput','-mat');
                logger.FileID = fopen(fullfile(folder,'events.jsonl'),'w','n','UTF-8');
                assert(logger.FileID >= 0,'Leveler:LogIO', ...
                    'Impossibile aprire events.jsonl.');
                logger.writeEvent(struct('Type','run_start','Level',logger.Options.Level, ...
                    'EveryN',logger.Options.EveryN));
                logger.saveManifest();
            catch exception
                if logger.FileID >= 0, fclose(logger.FileID); logger.FileID = -1; end
                error('Leveler:LogIO','Impossibile avviare il log: %s',exception.message);
            end
        end

        function startPoint(logger,evaluationID,p,phase,source)
            assert(isempty(logger.Current),'Leveler:LogState', ...
                'Il punto precedente non e stato chiuso.');
            if nargin < 5 || isempty(source), source = 'optimization'; end
            if nargin < 4 || isempty(phase), phase = 'manual'; end
            detailed = logger.wantsDetails(evaluationID,source);
            logger.Current = struct('EvaluationID',evaluationID,'Input',[p.I_in p.I_out], ...
                'Phase',char(string(phase)),'Source',char(string(source)), ...
                'Detailed',detailed,'Events',{{}},'X',[],'Kappa',[], ...
                'Truncated',logger.DetailTruncated && detailed);
        end

        function spec = traceSpec(logger)
            assert(~isempty(logger.Current),'Leveler:LogState','Nessun punto attivo.');
            spec = struct('Record',@(event) logger.recordTrace(event), ...
                'Detailed',logger.Current.Detailed, ...
                'Contact',logger.Options.TraceContact, ...
                'Material',logger.Options.TraceMaterial, ...
                'Unloading',logger.Options.TraceUnloading);
        end

        function recordTrace(logger,event)
            if isempty(logger.Current), return; end
            assert(isstruct(event) && isscalar(event) && isfield(event,'Type'), ...
                'Leveler:LogEvent','Evento di log non valido.');
            kind = char(string(event.Type));
            if strcmp(kind,'curvature_array')
                logger.Current.X = event.X(:);
                logger.Current.Kappa = event.Kappa(:);
                return;
            end
            if ~logger.Current.Detailed || logger.DetailTruncated, return; end
            if startsWith(kind,'contact_') && ~logger.Options.TraceContact, return; end
            if startsWith(kind,'material_') && ~logger.Options.TraceMaterial, return; end
            if startsWith(kind,'unload_') && ~logger.Options.TraceUnloading, return; end
            sizeInfo = whos('event');
            estimated = sizeInfo.bytes;
            if logger.DetailBytes+estimated > logger.Options.MaxDetailMB*1024^2
                logger.DetailTruncated = true;
                logger.Current.Truncated = true;
                logger.writeEvent(struct('Type','detail_truncated', ...
                    'EvaluationID',logger.Current.EvaluationID, ...
                    'LimitMB',logger.Options.MaxDetailMB));
                return;
            end
            logger.DetailBytes = logger.DetailBytes+estimated;
            logger.Current.Events{end+1,1} = event;
        end

        function entry = finishPoint(logger,status,message,metrics)
            assert(~isempty(logger.Current),'Leveler:LogState','Nessun punto attivo.');
            if nargin < 4 || isempty(metrics), metrics = struct(); end
            if nargin < 3, message = ''; end
            point = logger.Current;
            entry = logger.emptyEntry();
            entry.ID = sprintf('%s:%d',logger.RunID,point.EvaluationID);
            entry.RunID = logger.RunID;
            entry.EvaluationID = point.EvaluationID;
            entry.Input = point.Input;
            entry.Status = char(string(status));
            entry.Source = point.Source;
            if strcmp(point.Source,'replay')
                entry.Provenance = 'replay';
            else
                entry.Provenance = 'original';
            end
            entry.Message = char(string(message));
            entry.File = fullfile(logger.Folder, ...
                sprintf('point_%06d.mat',point.EvaluationID));
            PointTrace = struct('ID',entry.ID,'RunID',logger.RunID, ...
                'EvaluationID',point.EvaluationID,'Input',point.Input, ...
                'Status',entry.Status,'Source',entry.Source,'Phase',point.Phase, ...
                'Provenance',entry.Provenance,'Metrics',metrics, ...
                'X',point.X,'Kappa',point.Kappa,'Events',{point.Events}, ...
                'Message',entry.Message,'Truncated',point.Truncated);
            try
                if point.Detailed
                    save(entry.File,'PointTrace','-v7.3');
                else
                    save(entry.File,'PointTrace','-mat');
                end
                logger.Entries(end+1,1) = entry;
                sample = strcmp(logger.Options.Level,'full') || ...
                    ~strcmp(point.Source,'optimization') || ...
                    mod(point.EvaluationID-1,logger.Options.EveryN)==0;
                if ~strcmp(entry.Status,'ok') || ...
                        (~strcmp(logger.Options.Level,'results') && sample)
                    completion = struct('Type','evaluation_complete', ...
                        'EvaluationID',point.EvaluationID,'Phase',point.Phase, ...
                        'Source',point.Source,'I_in_mm',point.Input(1), ...
                        'I_out_mm',point.Input(2),'Status',entry.Status, ...
                        'Message',entry.Message,'Detailed',point.Detailed, ...
                        'Truncated',point.Truncated);
                    % Valori con unita' esplicite anche nel registro leggibile.
                    if isfield(metrics,'Residual_Stress_RMS')
                        completion.ResidualStressRMS_MPa = metrics.Residual_Stress_RMS;
                    end
                    if isfield(metrics,'Curvature')
                        completion.FinalCurvature_per_m = 1000*metrics.Curvature;
                    end
                    if isfield(metrics,'Plastic_Work_Per_Length')
                        completion.PlasticWork_J_per_m = metrics.Plastic_Work_Per_Length;
                    end
                    logger.writeEvent(completion);
                end
                logger.saveManifest();
                logger.Current = [];
            catch exception
                error('Leveler:LogIO','Impossibile salvare il punto %d: %s', ...
                    point.EvaluationID,exception.message);
            end
        end

        function manifest = manifest(logger)
            manifest = struct('Version',1,'Folder',logger.Folder, ...
                'RunID',logger.RunID,'Entries',logger.Entries, ...
                'InputFile',fullfile(logger.Folder,'input.mat'));
        end

        function writeEvent(logger,event)
            assert(logger.FileID >= 0,'Leveler:LogIO','Il file del log non e aperto.');
            event.Schema = 1;
            event.RunID = logger.RunID;
            event.Elapsed_s = toc(logger.Clock);
            event.TimestampUTC = char(datetime('now','TimeZone','UTC', ...
                'Format',"yyyy-MM-dd'T'HH:mm:ss.SSS'Z'"));
            try
                line = jsonencode(event);
                count = fprintf(logger.FileID,'%s\n',line);
                assert(count > 0,'Leveler:LogIO','Scrittura del log non riuscita.');
            catch exception
                error('Leveler:LogIO','Errore di scrittura del log: %s',exception.message);
            end
        end

        function close(logger,reason)
            if logger.FileID < 0, return; end
            if nargin < 2, reason = 'completed'; end
            try
                logger.writeEvent(struct('Type','run_end','Reason',char(string(reason)), ...
                    'PointCount',numel(logger.Entries)));
                logger.saveManifest();
            catch exception
                fclose(logger.FileID);
                logger.FileID = -1;
                rethrow(exception);
            end
            fclose(logger.FileID);
            logger.FileID = -1;
        end

        function delete(logger)
            if logger.FileID >= 0
                fclose(logger.FileID);
                logger.FileID = -1;
            end
        end
    end

    methods (Access = private)
        function yes = wantsDetails(logger,evaluationID,source)
            level = logger.Options.Level;
            if strcmp(level,'full')
                yes = true;
            elseif ismember(level,{'diagnostics','custom'})
                if strcmp(source,'optimization_preview')
                    yes = false;
                else
                    yes = ~strcmp(source,'optimization') || ...
                        mod(evaluationID-1,logger.Options.EveryN)==0;
                end
            else
                yes = false;
            end
        end

        function saveManifest(logger)
            LogManifest = logger.manifest();
            try
                save(fullfile(logger.Folder,'manifest.mat'),'LogManifest','-mat');
            catch exception
                error('Leveler:LogIO','Impossibile salvare manifest.mat: %s',exception.message);
            end
        end
    end

    methods (Static, Access = private)
        function entry = emptyEntry()
            entry = struct('ID','','RunID','','EvaluationID',0, ...
                'Input',[NaN NaN],'Status','','Source','', ...
                'Provenance','','Message','','File','');
        end
    end
end
