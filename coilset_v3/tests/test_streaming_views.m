function tests = test_streaming_views
%TEST_STREAMING_VIEWS Le viste ricevono i risultati dei kernel reali in corso.
% Una griglia minima e una lamiera piatta limitano il costo dei test UI.
tests = functiontests(localfunctions);
end

function setupOnce(testCase)
folder = fileparts(fileparts(mfilename('fullpath')));
testCase.TestData.PreviousPath = path;
addpath(folder,'-begin');
end

function teardownOnce(testCase)
path(testCase.TestData.PreviousPath);
end

function testViewsOpenBeforeRunAndUpdateAtFirstEvaluation(testCase)
[app,source] = liveApps();
cleanup = onCleanup(@() closeApps(app,source));
verifyViewButtonsEnabled(testCase,app);
views = openViews(app);
verifyEmptyViews(testCase,app,views);
firstSeen = false;
firstStressAxes = gobjects(0);
firstCurvatureLine = gobjects(0);
firstHysteresisLine = gobjects(0);
options = gridOptions(@inspectProgress);
result = app.runOptimization(options);
verifyTrue(testCase,firstSeen);
verifyEqual(testCase,result.EvaluationCount,4);
for ax = [app.Ax_StressMap app.Ax_CurvMap app.Ax_EnergyMap]
    verifyEmpty(testCase,findall(ax,'Type','image'));
end
verifySameViews(testCase,app,views);
verifyPointViews(testCase,app,views);
verifyEqual(testCase,findall(views.Stress,'Type','axes'),firstStressAxes);
verifyEqual(testCase,findall(app.Ax_Curvature,'Type','line'),firstCurvatureLine);
paths = findall(views.Hysteresis,'Type','line');
verifyEqual(testCase,paths(arrayfun(@(item) numel(item.XData)>1,paths)),firstHysteresisLine);
verifyFalse(testCase,app.PointLogWindow.IsRunning);

% Un secondo run resetta i dati, non le finestre gia' aperte.
firstSeen = false;
second = app.runOptimization(options);
verifyTrue(testCase,firstSeen);
verifyEqual(testCase,second.EvaluationCount,4);
verifySameViews(testCase,app,views);

% Anche una modifica Live torna allo stato d'attesa nelle stesse viste.
source.Edit_E.Value = 200000;
verifyTrue(testCase,source.updatePlots());
verifyEmpty(testCase,app.GridResults);
verifyEmpty(testCase,app.CurrentDetailData);
verifySameViews(testCase,app,views);
verifyEmptyViews(testCase,app,views);
verifyViewButtonsEnabled(testCase,app);
clear cleanup;

    function keepGoing = inspectProgress(state)
        verifySameViews(testCase,app,views);
        if state.EvaluationCount == 0
            verifyEmptyViews(testCase,app,views);
        elseif state.EvaluationCount == 1
            firstSeen = true;
            firstStressAxes = findall(views.Stress,'Type','axes');
            firstCurvatureLine = findall(app.Ax_Curvature,'Type','line');
            paths = findall(views.Hysteresis,'Type','line');
            firstHysteresisLine = paths(arrayfun(@(item) numel(item.XData)>1,paths));
            % Questi controlli avvengono prima delle altre tre valutazioni.
            verifyEqual(testCase,app.GridResults.EvaluationCount,1);
            verifyTrue(testCase,app.GridResults.IsPartial);
            verifyEqual(testCase,app.ParetoWindow.Result.EvaluationCount,1);
            for ax = [app.Ax_StressMap app.Ax_CurvMap app.Ax_EnergyMap]
                preview = findall(ax,'Type','image');
                verifyNumElements(testCase,preview,1);
                verifyEqual(testCase,preview.AlphaData,~app.GridResults.Fail & isfinite(preview.CData));
                verifyEqual(testCase,nnz(preview.AlphaData),1);
                verifyEqual(testCase,char(ax.YDir),'normal');
            end
            verifyTrue(testCase,app.PointLogWindow.IsRunning);
            verifyEqual(testCase,app.PointLogWindow.SelectedIndex,1);
            verifyPointViews(testCase,app,views);
            metric = app.CurrentDetailData.Metrics;
            verifyEqual(testCase,metric.Residual_Stress_RMS,state.LastObjectives(1));
            verifyEqual(testCase,abs(metric.Curvature)*1000,state.LastObjectives(2));
            verifyEqual(testCase,metric.Plastic_Work_Per_Length,state.LastObjectives(3));
            curve = findall(views.Log,'Tag','LogCurvatureArray');
            verifyEqual(testCase,curve.Data(:,1),app.CurrentDetailData.x(:));
            verifyEqual(testCase,curve.Data(:,2),app.CurrentDetailData.Kappa(:));
        end
        keepGoing = true;
    end
end

function testRollStressCompletedOnDemandWithoutAnotherKernel(testCase)
[app,source] = liveApps();
cleanup = onCleanup(@() closeApps(app,source));
completed = 0;
options = gridOptions(@(~) true);
options.PointEndFcn = @countCompleted;
result = app.runOptimization(options);
verifyEqual(testCase,completed,result.EvaluationCount);
original = app.CurrentDetailData;
verifyFalse(testCase,original.Roll_Residuals_Computed);
verifyEmpty(testCase,original.Roll_Residuals);
app.Btn_ShowStress.ButtonPushedFcn(app.Btn_ShowStress,[]);
verifyTrue(testCase,app.CurrentDetailData.Roll_Residuals_Computed);
verifySize(testCase,app.CurrentDetailData.Roll_Residuals,[numel(original.z) original.p.N]);
verifyEqual(testCase,app.CurrentDetailData.Metrics,original.Metrics);
verifyEqual(testCase,app.GridResults,result);
verifyEqual(testCase,completed,result.EvaluationCount);
clear cleanup;

    function countCompleted(varargin)
        completed = completed+1;
    end
end

function testParetoSelectionPinsEarlierDetailDuringRun(testCase)
[app,source] = liveApps();
cleanup = onCleanup(@() closeApps(app,source));
views = openViews(app);
pinned = false;
firstPoint = [];
pinnedMetrics = [];
result = app.runOptimization(gridOptions(@inspectProgress));
verifyTrue(testCase,pinned);
verifyEqual(testCase,result.EvaluationCount,4);
verifyFalse(testCase,app.Check_FollowLatest.Value);
verifyEqual(testCase,app.ParetoWindow.SelectedIndex,1);
verifyEqual(testCase,selectedInputs(app),firstPoint);
verifyEqual(testCase,app.CurrentDetailData.Metrics,pinnedMetrics);
verifySameViews(testCase,app,views);
verifyPointViews(testCase,app,views);
clear cleanup;

    function keepGoing = inspectProgress(state)
        if state.EvaluationCount == 1
            firstPoint = app.GridResults.Points(1,:);
        elseif state.EvaluationCount == 2 && ~pinned
            % Simula la scelta utente di un punto precedente nel Pareto.
            app.ParetoWindow.selectPoint(1);
            pinnedMetrics = app.CurrentDetailData.Metrics;
            pinned = true;
        end
        if pinned
            verifyFalse(testCase,app.Check_FollowLatest.Value);
            verifyEqual(testCase,selectedInputs(app),firstPoint);
            verifyEqual(testCase,app.CurrentDetailData.Metrics,pinnedMetrics);
            verifyPointViews(testCase,app,views);
        end
        keepGoing = true;
    end
end

function testCancellationKeepsCompletedPointsAndWindows(testCase)
[app,source] = liveApps();
cleanup = onCleanup(@() closeApps(app,source));
views = openViews(app);
result = app.runOptimization(gridOptions(@cancelAfterTwo));
verifyTrue(testCase,result.Cancelled);
verifyEqual(testCase,result.StopReason,'cancelled');
verifyEqual(testCase,result.EvaluationCount,2);
verifyEqual(testCase,size(result.Points,1),2);
verifyEqual(testCase,app.GridResults,result);
verifySameViews(testCase,app,views);
verifyEqual(testCase,app.ParetoWindow.Result.EvaluationCount,2);
verifyNumElements(testCase,app.PointLogWindow.PointSelector.Items,2);
verifyFalse(testCase,app.PointLogWindow.IsRunning);
verifyEqual(testCase,selectedInputs(app),result.Points(2,:));
verifyPointViews(testCase,app,views);
clear cleanup;

    function keepGoing = cancelAfterTwo(state)
        if state.EvaluationCount == 1
            verifyPointViews(testCase,app,views);
        end
        keepGoing = state.EvaluationCount < 2;
    end
end

function testMoreFrequentMapsKeepSelectionAndLogCoherent(testCase)
[app,source] = liveApps();
cleanup = onCleanup(@() closeApps(app,source));
app.Edit_MinX.Value = 0; app.Edit_MaxX.Value = 4;
app.Edit_MinY.Value = 0; app.Edit_MaxY.Value = 1.2;
views = openViews(app);
selectedFromCache = false;
pinned = false;
options = struct('GridSize',3,'RefinementRounds',0, ...
    'MaxEvaluations',9,'ProgressFcn',@inspectSelection);
result = app.runOptimization(options);
verifyEqual(testCase,result.EvaluationCount,9);
verifyTrue(testCase,selectedFromCache);
verifyTrue(testCase,pinned);
verifyFalse(testCase,app.Check_FollowLatest.Value);
verifyEqual(testCase,selectedInputs(app),result.Points(1,:));
verifyEqual(testCase,app.ParetoWindow.SelectedIndex,1);
verifySameViews(testCase,app,views);
verifyPointViews(testCase,app,views);
verifyFalse(testCase,app.PointLogWindow.IsRunning);
verifyNumElements(testCase,app.PointLogWindow.PointSelector.Items,9);
% Dopo il pin il run deve comunque conservare l'ultimo campione pronto.
app.Check_FollowLatest.Value = true;
app.Check_FollowLatest.ValueChangedFcn(app.Check_FollowLatest,[]);
last = find(~strcmp(result.Status,'not_converged') & all(isfinite(result.Objectives),2),1,'last');
verifyEqual(testCase,selectedInputs(app),result.Points(last,:));
verifyPointViews(testCase,app,views);
clear cleanup;

    function keepGoing = inspectSelection(state)
        if state.EvaluationCount==2
            app.openPareto(); % Richiede il campione appena completato.
            app.ParetoWindow.selectPoint(2); % Ramo che riusa LastEvaluationData.
            selectedFromCache = true;
            verifyEqual(testCase,app.PointLogWindow.SelectedIndex,2);
            app.Check_FollowLatest.Value = true;
            app.Check_FollowLatest.ValueChangedFcn(app.Check_FollowLatest,[]);
        elseif state.EvaluationCount==3
            app.ParetoWindow.selectPoint(1);
            pinned = true;
        end
        if state.EvaluationCount>0
            % La frequenza del Pareto non deve spostare la stella sul nuovo
            % punto mentre la macchina descrive ancora un altro campione.
            point = selectedInputs(app);
            verifyEqual(testCase,[app.Edit_I_in.Value app.Edit_I_out.Value],point);
            for ax = [app.Ax_StressMap app.Ax_CurvMap app.Ax_EnergyMap]
                marker = findall(ax,'Tag','OptimizationSelection');
                verifyEqual(testCase,[marker.XData marker.YData],point);
            end
            verifyPointViews(testCase,app,views);
        end
        if pinned, verifyEqual(testCase,selectedInputs(app),app.GridResults.Points(1,:)); end
        keepGoing = true;
    end
end

function testRecordedPointsAvailableDuringRunAndManifestDeduplicated(testCase)
[app,source] = liveApps();
root = tempname;
cleanup = onCleanup(@() closeAppsAndFolder(root,app,source));
app.LoggingOptions = normalizeLoggingOptions(struct('Enabled',true, ...
    'Folder',root,'Level','results'));
views = openViews(app);
observed = zeros(0,1);
result = app.runOptimization(gridOptions(@inspectRecordedPoints));
verifyEqual(testCase,result.EvaluationCount,4);
verifyEqual(testCase,observed,(1:4)');
verifyNumElements(testCase,app.LogManifest.Entries,4);
verifyNumElements(testCase,unique({app.LogManifest.Entries.ID}),4);
verifyNumElements(testCase,app.PointLogWindow.PointSelector.Items,4);
verifyFalse(testCase,app.PointLogWindow.IsRunning);
app.Btn_PointLog.ButtonPushedFcn(app.Btn_PointLog,[]);
verifySameViews(testCase,app,views);
verifyNumElements(testCase,app.LogManifest.Entries,4);
clear cleanup;

    function keepGoing = inspectRecordedPoints(state)
        count = state.EvaluationCount;
        if count > 0
            observed(end+1,1) = count;
            entries = app.LogManifest.Entries;
            verifyNumElements(testCase,entries,count);
            verifyNumElements(testCase,unique({entries.ID}),count);
            verifyTrue(testCase,all(cellfun(@isfile,{entries.File})));
            % Aprire/aggiornare la vista durante il run legge solo il punto
            % gia' completato: non richiede un altro calcolo del materiale.
            app.Btn_PointLog.ButtonPushedFcn(app.Btn_PointLog,[]);
            verifySameViews(testCase,app,views);
            verifyTrue(testCase,app.PointLogWindow.IsRunning);
            verifyNumElements(testCase,app.PointLogWindow.PointSelector.Items,count);
            verifyEqual(testCase,app.PointLogWindow.SelectedIndex,count);
            replay = findall(views.Log,'Tag','ReplayPointTrace');
            verifyEqual(testCase,char(replay.Enable),'off');
            stored = load(entries(end).File,'PointTrace');
            verifyEqual(testCase,stored.PointTrace.Provenance,'original');
            verifyEqual(testCase,stored.PointTrace.Metrics.Residual_Stress_RMS, ...
                state.LastObjectives(1));
            verifyEqual(testCase,stored.PointTrace.X,app.CurrentDetailData.x);
            verifyEqual(testCase,stored.PointTrace.Kappa,app.CurrentDetailData.Kappa);
            curve = findall(views.Log,'Tag','LogCurvatureArray');
            verifyEqual(testCase,curve.Data(:,1),stored.PointTrace.X(:));
            raw = findall(views.Log,'Tag','LogRawPreview');
            verifyTrue(testCase,any(contains(raw.Value,'Provenienza: original')));
        end
        keepGoing = true;
    end
end

function [app,source] = liveApps()
sheet = normalizeSheet();
sheet.Defects.K0_Geo = 0;
sheet.Mat.Rm = 5000;
source = SheetSpecApp(sheet,'off');
app = LevelerApp('off');
app.ConnectLiveSheet(source);
app.Edit_N.Value = 5;
app.Edit_MinX.Value = -2;
app.Edit_MaxX.Value = -1;
app.Edit_MinY.Value = -1;
app.Edit_MaxY.Value = -0.5;
end

function options = gridOptions(progress)
options = struct('GridSize',2,'RefinementRounds',0, ...
    'MaxEvaluations',4,'ProgressFcn',progress);
end

function verifyViewButtonsEnabled(testCase,app)
buttons = [app.Btn_Pareto app.Btn_PointLog app.Btn_ShowStress app.Btn_ShowHysteresis];
for button = buttons
    verifyEqual(testCase,char(button.Enable),'on');
end
end

function views = openViews(app)
buttons = [app.Btn_Pareto app.Btn_PointLog app.Btn_ShowStress app.Btn_ShowHysteresis];
for button = buttons
    button.ButtonPushedFcn(button,[]);
end
views = struct('Pareto',app.ParetoWindow.UIFigure, ...
    'Log',app.PointLogWindow.UIFigure, ...
    'Stress',findall(groot,'Type','figure','Tag','StressAnalysisByRoller'), ...
    'Hysteresis',findall(groot,'Type','figure','Tag','HardeningCycle'));
end

function verifySameViews(testCase,app,views)
verifyEqual(testCase,app.ParetoWindow.UIFigure,views.Pareto);
verifyEqual(testCase,app.PointLogWindow.UIFigure,views.Log);
verifyEqual(testCase,findall(groot,'Type','figure','Tag','StressAnalysisByRoller'),views.Stress);
verifyEqual(testCase,findall(groot,'Type','figure','Tag','HardeningCycle'),views.Hysteresis);
handles = [views.Pareto views.Log views.Stress views.Hysteresis];
verifyTrue(testCase,all(isgraphics(handles)));
end

function verifyEmptyViews(testCase,app,views)
verifyEqual(testCase,app.ParetoWindow.Result.EvaluationCount,0);
verifyEmpty(testCase,app.PointLogWindow.SelectedIndex);
curve = findall(views.Log,'Tag','LogCurvatureArray');
verifyEmpty(testCase,curve.Data);
verifyNotEmpty(testCase,findall(views.Stress,'Tag','StressWaiting'));
verifyEmpty(testCase,findall(views.Stress,'Tag','ExitResidualStressProfile'));
verifyEmpty(testCase,findall(views.Hysteresis,'Type','line'));
end

function verifyPointViews(testCase,app,views)
detail = app.CurrentDetailData;
verifyNotEmpty(testCase,detail);
verifyTrue(testCase,detail.Metrics.Converged);
stress = findall(views.Stress,'Tag','ExitResidualStressProfile');
verifyNumElements(testCase,stress,1);
verifyEqual(testCase,stress.XData(:),detail.Sigma_Res(:));
verifyEqual(testCase,stress.YData(:),detail.z(:));
paths = findall(views.Hysteresis,'Type','line');
history = paths(arrayfun(@(item) numel(item.XData)>1,paths));
verifyNumElements(testCase,history,1);
slider = findall(views.Hysteresis,'Type','uislider');
[~,fiber] = min(abs(detail.z-slider.Value));
expectedStrain = detail.Axial_Strain_History- ...
    detail.z(fiber)*(detail.Kappa-detail.Initial_Kappa);
verifyEqual(testCase,history.XData(:),expectedStrain(:));
verifyEqual(testCase,history.YData(:),detail.Stress_History(:,fiber));
end

function point = selectedInputs(app)
point = [app.CurrentDetailData.p.I_in app.CurrentDetailData.p.I_out];
end

function closeApps(varargin)
for k = 1:nargin
    app = varargin{k};
    if ~isempty(app) && isvalid(app), delete(app); end
end
end

function closeAppsAndFolder(root,varargin)
closeApps(varargin{:});
% root e' esclusivamente il percorso creato da tempname per questo test.
if startsWith(root,tempdir) && isfolder(root), rmdir(root,'s'); end
end
