function tests = test_logging
%TEST_LOGGING Checks that traces explain a point without changing its physics.
    tests = functiontests(localfunctions);
end

function testPointTraceAndSampling(testCase)
    root = tempname;
    cleanup = onCleanup(@() removeTestFolder(root));
    settings = normalizeLoggingOptions(struct('Enabled',true, ...
        'Folder',root,'Level','diagnostics','EveryN',2, ...
        'MaxDetailMB',64));
    p = parameters();
    logger = LevelerRunLogger(settings,struct('Base',p));
    closeLogger = onCleanup(@() delete(logger));

    logger.startPoint(1,p,'grid','optimization');
    [recorded,data] = Leveler_Kernel(p,logger.traceSpec());
    logger.finishPoint('ok','',recorded);
    original = Leveler_Kernel(p);
    verifyEqual(testCase,recorded.Curvature,original.Curvature,'AbsTol',1e-12);
    verifyEqual(testCase,recorded.Residual_Stress_RMS, ...
        original.Residual_Stress_RMS,'AbsTol',1e-9);
    verifyEqual(testCase,recorded.Plastic_Work_Per_Length, ...
        original.Plastic_Work_Per_Length,'AbsTol',1e-9);

    p.I_in = 1.2;
    logger.startPoint(2,p,'grid','optimization');
    second = Leveler_Kernel(p,logger.traceSpec());
    logger.finishPoint('ok','',second);
    logger.close('completed');
    manifest = logger.manifest();
    verifyNumElements(testCase,manifest.Entries,2);

    saved = load(manifest.Entries(1).File,'PointTrace');
    first = saved.PointTrace;
    verifyEqual(testCase,first.X,data.x);
    verifyEqual(testCase,first.Kappa,data.Kappa);
    types = string(cellfun(@(event) char(string(event.Type)), ...
        first.Events,'UniformOutput',false));
    verifyTrue(testCase,any(startsWith(types,'contact_')));
    verifyTrue(testCase,any(startsWith(types,'material_')));
    verifyTrue(testCase,any(startsWith(types,'unload_')));
    energyIndex = find(types=="material_plastic_work_result",1);
    verifyNotEmpty(testCase,energyIndex);
    work = first.Events{energyIndex};
    verifyEqual(testCase,work.PlasticWorkPerLength_J_per_m, ...
        recorded.Plastic_Work_Per_Length,'AbsTol',1e-9);
    lines = splitlines(strtrim(fileread(fullfile(logger.Folder,'events.jsonl'))));
    records = cellfun(@jsondecode,cellstr(lines),'UniformOutput',false);
    completion = records(cellfun(@(e) strcmp(e.Type,'evaluation_complete'),records));
    verifyEqual(testCase,completion{1}.PlasticWork_J_per_m, ...
        recorded.Plastic_Work_Per_Length,'AbsTol',1e-9);

    saved = load(manifest.Entries(2).File,'PointTrace');
    verifyEmpty(testCase,saved.PointTrace.Events);
    verifyNotEmpty(testCase,saved.PointTrace.X);
    verifyEqual(testCase,numel(saved.PointTrace.X),numel(saved.PointTrace.Kappa));
    clear closeLogger cleanup;
end

function testHollomonIterationEvidence(testCase)
    p = struct('ModelType',2,'E',210000,'Sy',250,'H_kin',1800, ...
        'K_hol',700,'n_hol',0.2);
    events = {};
    [~,~,~,yielded,~,converged] = linearMaterialStep( ...
        0.005,0,0,0,p,@collect,struct('Station',3,'Z',0));
    verifyTrue(testCase,yielded);
    verifyTrue(testCase,converged);
    types = string(cellfun(@(event) char(string(event.Type)), ...
        events,'UniformOutput',false));
    verifyTrue(testCase,any(types == "material_hollomon_iteration"));
    index = find(types == "material_hollomon_result",1);
    verifyNotEmpty(testCase,index);
    result = events{index};
    verifyTrue(testCase,all(result.Converged));
    verifyEqual(testCase,result.StopReason,{'tolerance'});
    verifyLessThanOrEqual(testCase,max(abs(result.Residual)),1e-10*p.Sy);

    function collect(event)
        events{end+1,1} = event;
    end
end

function testSessionLogBundleMovesWithSession(testCase)
    root = tempname;
    mkdir(root);
    cleanup = onCleanup(@() removeTestFolder(root));
    app = LevelerApp('off');
    cleanupApp = onCleanup(@() delete(app));
    sheet = normalizeSheet();
    sheet.Mat.Rm = 5000;
    app.setSheet(sheet);
    app.LoggingOptions = normalizeLoggingOptions(struct('Enabled',true, ...
        'Folder',fullfile(root,'runs'),'Level','results'));
    app.selectIntermesh(0.3,0.1);
    original = fullfile(root,'sample.mat');
    app.saveSession(original);
    saved = load(original,'Session');
    relative = saved.Session.LogManifest.Entries(1).File;
    verifyFalse(testCase,startsWith(relative,root));

    moved = fullfile(root,'moved');
    mkdir(moved);
    movefile(original,fullfile(moved,'sample.mat'));
    movefile(fullfile(root,'sample_logs'),fullfile(moved,'sample_logs'));
    reopened = LevelerApp('off');
    cleanupReopened = onCleanup(@() delete(reopened));
    reopened.loadSession(fullfile(moved,'sample.mat'));
    verifyEqual(testCase,reopened.LogManifest.Folder,moved);
    verifyTrue(testCase,isfile(fullfile(reopened.LogManifest.Folder, ...
        reopened.LogManifest.Entries(1).File)));
    clear cleanupReopened cleanupApp cleanup;
end

function testViewerUsesNamedColumnsAndIndexedArrays(testCase)
    root = tempname;
    mkdir(root);
    cleanup = onCleanup(@() removeTestFolder(root));
    event = struct('Type','contact_qp_iteration','Cycle',1, ...
        'Iteration',2,'PrimalResidualMm',0.025,'KKTResidual',0.5, ...
        'StateQ',[3;4]);
    PointTrace = struct('ID','sample:1','RunID','sample', ...
        'EvaluationID',1,'Input',[1 0.2],'Status','ok', ...
        'Provenance','original','Events',{{event}}, ...
        'X',[0;1],'Kappa',[0;0]);
    file = fullfile(root,'point_000001.mat');
    save(file,'PointTrace','-mat');
    entry = struct('ID','sample:1','RunID','sample', ...
        'EvaluationID',1,'Input',[1 0.2],'Status','ok', ...
        'Source','optimization','Provenance','original', ...
        'Message','','File',file);
    manifest = struct('Folder',root,'RunID','sample','Entries',entry);
    viewer = PointLogViewer(manifest,1,[]);
    cleanupViewer = onCleanup(@() delete(viewer));
    viewer.UIFigure.Visible = 'off';
    selectViewerTab(viewer,'LogContactTab');
    events = findall(viewer.UIFigure,'Tag','LogContactEvents');
    names = events.ColumnName;
    verifyTrue(testCase,any(strcmp(names,'PrimalResidualMm')));
    verifyTrue(testCase,any(strcmp(names,'KKTResidual')));
    verifyFalse(testCase,any(strcmp(names,'Dettagli')));
    verifyEqual(testCase,events.Data{1,strcmp(names,'PrimalResidualMm')},'0.025');
    events.CellSelectionCallback(events,struct('Indices',[1 1]));
    details = findall(viewer.UIFigure,'Tag','LogContactDetails');
    stateRows = strcmp(details.Data(:,1),'StateQ');
    verifyEqual(testCase,str2double(details.Data(stateRows,3)),[3;4]);
    clear cleanupViewer cleanup;
end

function testViewerShowsEnergyUnitsForSignedWorkAndFiberDensity(testCase)
    root = tempname; mkdir(root);
    cleanup = onCleanup(@() removeTestFolder(root));
    event = struct('Type','material_plastic_work_result','Stage','process_work', ...
        'PlasticWorkPerLength_J_per_m',-12, ...
        'WorkDensityProfile_MJ_per_m3',[0.2;-0.1],'Z_mm',[-1;1]);
    manifest = recordedManifest(root,{event});
    viewer = PointLogViewer(manifest,1,[]);
    cleanupViewer = onCleanup(@() delete(viewer));
    viewer.UIFigure.Visible = 'off'; selectViewerTab(viewer,'LogMaterialTab');
    events = findall(viewer.UIFigure,'Tag','LogMaterialEvents');
    verifySize(testCase,events.Data,[1 numel(events.ColumnName)]);
    events.CellSelectionCallback(events,struct('Indices',[1 1]));
    details = findall(viewer.UIFigure,'Tag','LogMaterialDetails');
    workRows = strcmp(details.Data(:,1),'PlasticWorkPerLength_J_per_m');
    densityRows = strcmp(details.Data(:,1),'WorkDensityProfile_MJ_per_m3');
    verifyEqual(testCase,details.Data(workRows,4),{'J/m'});
    verifyEqual(testCase,str2double(details.Data(workRows,3)),-12);
    verifyEqual(testCase,details.Data(densityRows,4),{'MJ/m^3';'MJ/m^3'});
    clear cleanupViewer cleanup;
end

function testViewerAcceptsEmptyAndIncrementalResults(testCase)
    viewer = PointLogViewer(struct(),[],[]);
    cleanup = onCleanup(@() delete(viewer));
    viewer.UIFigure.Visible = 'off';
    originalFigure = viewer.UIFigure;
    verifyEmpty(testCase,viewer.SelectedIndex);
    verifyEqual(testCase,viewer.PointSelector.Items,{'In attesa di valutazioni'});
    verifyEqual(testCase,char(viewer.PointSelector.Enable),'off');

    manifest = liveManifest([1 2]);
    viewer.updateManifest(manifest,true);
    verifyEqual(testCase,viewer.UIFigure,originalFigure);
    verifyEqual(testCase,viewer.SelectedIndex,2);
    verifyTrue(testCase,viewer.IsRunning);
    curve = findall(viewer.UIFigure,'Tag','LogCurvatureArray');
    verifyEqual(testCase,curve.Data(:,2),[2;2]);
    metrics = findall(viewer.UIFigure,'Tag','LogPointMetrics');
    verifyEqual(testCase,metrics.Data{1,2},'2');
    raw = findall(viewer.UIFigure,'Tag','LogRawPreview');
    verifyTrue(testCase,any(contains(raw.Value,'unrecorded/live-results')));
    verifyFalse(testCase,any(contains(raw.Value,'Traccia originale')));
    status = findall(viewer.UIFigure,'Tag','LogPointStatus');
    verifyTrue(testCase,contains(status.Text,'2 valutazioni concluse'));
    viewer.updateManifest(liveManifest(1:3),false);
    verifyEqual(testCase,viewer.SelectedIndex,3);
    verifyFalse(testCase,viewer.IsRunning);
    clear cleanup;
end

function testViewerKeepsEarlierPointAndExistingDetails(testCase)
    viewer = PointLogViewer(liveManifest([1 2]),1,[]);
    cleanup = onCleanup(@() delete(viewer));
    viewer.UIFigure.Visible = 'off';
    viewer.PointSelector.Value = 1;
    viewer.PointSelector.ValueChangedFcn(viewer.PointSelector,struct());
    verifyFalse(testCase,viewer.FollowLatest);
    % A retained detail cell also detects an unwanted full redraw. In the
    % viewer it would normally be populated by selecting an event row.
    details = findall(viewer.UIFigure,'Tag','LogContactDetails');
    details.Data = {'retained','-',7,''};
    viewer.updateManifest(liveManifest(1:3),true);
    verifyEqual(testCase,viewer.SelectedIndex,1);
    verifyEqual(testCase,details.Data,{'retained','-',7,''});
    verifyNumElements(testCase,viewer.PointSelector.Items,3);
    follow = findall(viewer.UIFigure,'Tag','LogFollowLatest');
    follow.Value = true;
    follow.ValueChangedFcn(follow,struct());
    verifyTrue(testCase,viewer.FollowLatest);
    verifyEqual(testCase,viewer.SelectedIndex,3);
    clear cleanup;
end

function testViewerReplayCacheUsesStablePointID(testCase)
    viewer = PointLogViewer(liveManifest([1 2]),1,@replay);
    cleanup = onCleanup(@() delete(viewer));
    viewer.UIFigure.Visible = 'off';
    viewer.FollowLatest = false;
    button = findall(viewer.UIFigure,'Tag','ReplayPointTrace');
    button.ButtonPushedFcn(button,struct());
    curve = findall(viewer.UIFigure,'Tag','LogCurvatureArray');
    verifyEqual(testCase,curve.Data(:,2),[101;101]);
    % The same ID is now at a different manifest index.
    viewer.updateManifest(liveManifest([2 1 3]),true);
    verifyEqual(testCase,viewer.SelectedIndex,2);
    verifyEqual(testCase,curve.Data(:,2),[101;101]);
    viewer.selectPoint(1);
    verifyEqual(testCase,curve.Data(:,2),[2;2]);
    viewer.selectPoint(2);
    verifyEqual(testCase,curve.Data(:,2),[101;101]);
    % Invalidare il run elimina i ricalcoli precedenti: caricare di nuovo
    % gli esiti originali deve mostrare gli esiti, non la vecchia diagnostica.
    viewer.updateManifest(struct(),false);
    viewer.updateManifest(liveManifest(1),false);
    verifyEqual(testCase,curve.Data(:,2),[1;1]);
    clear cleanup;

    function trace = replay(entry)
        trace = struct('Metrics',struct(),'X',[0;1], ...
            'Kappa',repmat(entry.EvaluationID+100,2,1),'Events',{{}});
    end
end

function testViewerBlocksReplayDuringRun(testCase)
    calls = 0;
    viewer = PointLogViewer(liveManifest(1),1,@replay);
    cleanup = onCleanup(@() delete(viewer));
    viewer.UIFigure.Visible = 'off';
    button = findall(viewer.UIFigure,'Tag','ReplayPointTrace');
    viewer.updateManifest(liveManifest(1),true);
    verifyEqual(testCase,char(button.Enable),'off');
    button.ButtonPushedFcn(button,struct());
    verifyEqual(testCase,calls,0);
    viewer.updateManifest(liveManifest(1),false);
    verifyEqual(testCase,char(button.Enable),'on');
    button.ButtonPushedFcn(button,struct());
    verifyEqual(testCase,calls,1);
    clear cleanup;

    function trace = replay(~)
        calls = calls+1;
        trace = struct('Metrics',struct(),'X',[0;1], ...
            'Kappa',[0;0],'Events',{{}});
    end
end

function testViewerBuildsOnlyTheRequestedEventTab(testCase)
    root = tempname;
    mkdir(root);
    cleanup = onCleanup(@() removeTestFolder(root));
    contact = struct('Type','contact_qp_iteration','Cycle',1, ...
        'Iteration',1,'KKTResidual',0.2,'StateQ',[3;4]);
    otherCycle = contact;
    otherCycle.Cycle = 2;
    material = struct('Type','material_linear_step','Station',3, ...
        'FiberIndex',[1;2],'SigmaNew_MPa',[20;30]);
    manifest = recordedManifest(root,{contact,otherCycle,material});
    viewer = PointLogViewer(manifest,1,[]);
    cleanupViewer = onCleanup(@() delete(viewer));
    viewer.UIFigure.Visible = 'off';
    viewer.FollowLatest = false;
    contactTable = findall(viewer.UIFigure,'Tag','LogContactEvents');
    materialTable = findall(viewer.UIFigure,'Tag','LogMaterialEvents');
    raw = findall(viewer.UIFigure,'Tag','LogRawPreview');
    verifyEmpty(testCase,contactTable.Data);
    verifyEmpty(testCase,materialTable.Data);
    verifyFalse(testCase,any(contains(raw.Value,'contact_qp_iteration')));
    curve = findall(viewer.UIFigure,'Tag','LogCurvatureLine');

    selectViewerTab(viewer,'LogContactTab');
    verifyEqual(testCase,size(contactTable.Data,1),2);
    verifyEmpty(testCase,materialTable.Data);
    cycle = findall(viewer.UIFigure,'Tag','LogContactCycle');
    cycle.Value = '2';
    cycle.ValueChangedFcn(cycle,struct());
    verifyEqual(testCase,size(contactTable.Data,1),1);
    contactTable.CellSelectionCallback(contactTable,struct('Indices',[1 1]));
    details = findall(viewer.UIFigure,'Tag','LogContactDetails');
    previousDetails = details.Data;
    next = recordedManifest(root,{contact,otherCycle,material},2);
    viewer.updateManifest(next,true);
    verifyEqual(testCase,viewer.SelectedIndex,1);
    verifyEqual(testCase,cycle.Value,'2');
    verifyEqual(testCase,details.Data,previousDetails);

    selectViewerTab(viewer,'LogMaterialTab');
    verifyEqual(testCase,size(materialTable.Data,1),1);
    selectViewerTab(viewer,'LogRawTab');
    verifyTrue(testCase,any(contains(raw.Value,'contact_qp_iteration')));

    % Seguire un nuovo punto aggiorna la curva mantenendo la linea e libera
    % le grandi tabelle nascoste invece di costruirle per tutte le tab.
    selectViewerTab(viewer,'LogSummaryTab');
    viewer.FollowLatest = true;
    viewer.updateManifest(next,true);
    verifyEqual(testCase,viewer.SelectedIndex,2);
    verifyEqual(testCase,findall(viewer.UIFigure,'Tag','LogCurvatureLine'),curve);
    verifyEmpty(testCase,contactTable.Data);
    verifyEmpty(testCase,materialTable.Data);
    selectViewerTab(viewer,'LogMaterialTab');
    verifyEqual(testCase,size(materialTable.Data,1),1);
    clear cleanupViewer cleanup;
end

function testViewerUsesLiveSummaryUntilOriginalDetailIsRequested(testCase)
    root = tempname;
    mkdir(root);
    cleanup = onCleanup(@() removeTestFolder(root));
    contact = struct('Type','contact_qp_iteration','Cycle',2, ...
        'Iteration',1,'KKTResidual',0.2);
    manifest = recordedManifest(root,{contact});
    manifest = addLiveSummaries(manifest);
    viewer = PointLogViewer(struct(),[],[]);
    cleanupViewer = onCleanup(@() delete(viewer));
    viewer.UIFigure.Visible = 'off';
    viewer.updateManifest(manifest,true);
    status = findall(viewer.UIFigure,'Tag','LogPointStatus');
    verifyTrue(testCase,contains(status.Text, ...
        'Riepilogo originale del punto; dettagli disponibili nel file'));
    verifyFalse(testCase,contains(status.Text,'iterazioni non registrate'));
    contactTable = findall(viewer.UIFigure,'Tag','LogContactEvents');
    verifyEmpty(testCase,contactTable.Data);
    curve = findall(viewer.UIFigure,'Tag','LogCurvatureArray');
    verifyEqual(testCase,curve.Data(:,2),[1;1]);
    metrics = findall(viewer.UIFigure,'Tag','LogPointMetrics');
    verifyEqual(testCase,metrics.Data{1,2},'1');

    selectViewerTab(viewer,'LogContactTab');
    verifyTrue(testCase,contains(status.Text,'Traccia originale del run'));
    verifyEqual(testCase,size(contactTable.Data,1),1);
    cycle = findall(viewer.UIFigure,'Tag','LogContactCycle');
    cycle.Value = '2';
    cycle.ValueChangedFcn(cycle,struct());
    selectViewerTab(viewer,'LogSummaryTab');
    viewer.FollowLatest = false;
    next = addLiveSummaries(recordedManifest(root,{contact},2));
    viewer.updateManifest(next,true);
    verifyEqual(testCase,viewer.SelectedIndex,1);
    verifyTrue(testCase,contains(status.Text,'Traccia originale del run'));
    verifyEqual(testCase,cycle.Value,'2');

    viewer.FollowLatest = true;
    viewer.updateManifest(next,true);
    verifyEqual(testCase,viewer.SelectedIndex,2);
    verifyTrue(testCase,contains(status.Text,'Riepilogo originale del punto'));
    verifyEqual(testCase,curve.Data(:,2),[2;2]);
    viewer.updateManifest(next,false);
    verifyTrue(testCase,contains(status.Text,'Traccia originale del run'));
    verifyFalse(testCase,contains(status.Text,'Riepilogo originale del punto'));
    selectViewerTab(viewer,'LogContactTab');
    verifyEqual(testCase,size(contactTable.Data,1),1);
    cycle.Value = '2';
    cycle.ValueChangedFcn(cycle,struct());
    viewer.updateManifest(next,false);
    verifyEqual(testCase,cycle.Value,'2');
    clear cleanupViewer cleanup;
end

function manifest = addLiveSummaries(manifest)
    manifest.LiveSummaries = cell(numel(manifest.Entries),1);
    for k = 1:numel(manifest.Entries)
        stored = load(manifest.Entries(k).File,'PointTrace');
        summary = stored.PointTrace;
        summary.Provenance = 'original/live-summary';
        summary.Events = {};
        manifest.LiveSummaries{k} = summary;
    end
end

function selectViewerTab(viewer,tag)
    tabs = findall(viewer.UIFigure,'Tag','PointLogTabs');
    tabs.SelectedTab = findall(viewer.UIFigure,'Tag',tag);
    tabs.SelectionChangedFcn(tabs,struct());
end

function manifest = recordedManifest(root,events,count)
    if nargin < 3, count = 1; end
    manifest = liveManifest(1:count);
    manifest = rmfield(manifest,'InMemoryTraces');
    manifest.Folder = root;
    for k = 1:count
        PointTrace = struct('ID',manifest.Entries(k).ID,'RunID','live-test', ...
            'EvaluationID',k,'Input',manifest.Entries(k).Input,'Status','ok', ...
            'Provenance','original','Metrics',struct('Residual_Stress_RMS',k), ...
            'Events',{events},'X',[0;1],'Kappa',repmat(k,2,1));
        filename = fullfile(root,sprintf('point_%d.mat',k));
        % Preservare il file originale rende l'identita' della prima traccia
        % invariata quando il manifest riceve un altro punto.
        if ~isfile(filename), save(filename,'PointTrace','-mat'); end
        manifest.Entries(k).File = filename;
        manifest.Entries(k).Provenance = 'original';
    end
end

function manifest = liveManifest(ids)
    entries = repmat(struct('ID','','RunID','live-test', ...
        'EvaluationID',0,'Input',[0 0],'Status','ok', ...
        'Source','optimization','Provenance','unrecorded/live-results', ...
        'Message','','File',''),numel(ids),1);
    traces = cell(numel(ids),1);
    for k = 1:numel(ids)
        entries(k).ID = sprintf('live-test:%d',ids(k));
        entries(k).EvaluationID = ids(k);
        entries(k).Input = [ids(k) 0];
        traces{k} = struct('Metrics',struct('Residual_Stress_RMS',ids(k)), ...
            'X',[0;1],'Kappa',repmat(ids(k),2,1),'Events',{{}});
    end
    manifest = struct('Folder','','RunID','live-test','Entries',entries, ...
        'InMemoryTraces',{traces});
end

function p = parameters()
    p = struct('N',7,'P',80,'R',30,'I_in',1.5,'I_out',0.25, ...
        't',2,'W',1000,'E',210000,'Sy',250,'Rm',600, ...
        'H_iso',1200,'H_kin',1800,'K0',0.003);
end

function removeTestFolder(root)
    % root is created by tempname; never remove an arbitrary path.
    if startsWith(root,tempdir) && isfolder(root)
        rmdir(root,'s');
    end
end
