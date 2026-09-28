function tests = test_energy_views
%TEST_ENERGY_VIEWS Energia, risultati progressivi e sessioni a due/tre obiettivi.
tests = functiontests(localfunctions);
end

function setupOnce(testCase)
testCase.TestData.PreviousPath = path;
addpath(fileparts(fileparts(mfilename('fullpath'))),'-begin');
end

function teardownOnce(testCase)
path(testCase.TestData.PreviousPath);
end

function testEnergyMapUsesKernelWorkAndStreamsItsSamples(testCase)
app = energyApp(); cleanup = onCleanup(@() delete(app));
firstSeen = false;
options = smallGrid(); options.ProgressFcn = @inspectFirst;
result = app.runOptimization(options);
verifyTrue(testCase,firstSeen);
verifySize(testCase,result.Objectives,[9 3]);
verifyEqual(testCase,result.E(:),result.Objectives(:,3));
verifyGreaterThan(testCase,max(result.E(:)),0);
verifyEqual(testCase,app.CurrentDetailData.Metrics.Plastic_Work_Per_Length, ...
    result.Objectives(end,3),'AbsTol',1e-9);
verifyTrue(testCase,contains(app.Lbl_Result.Text,'Plastic work'));
verifyTrue(testCase,contains(app.Lbl_Result.Text,'J/m'));
verifyEmpty(testCase,findall(app.Ax_EnergyMap,'Type','image'));
app.openPareto();
verifyEqual(testCase,app.ParetoWindow.Result.Objectives,result.Objectives);
app.Btn_PointLog.ButtonPushedFcn(app.Btn_PointLog,[]);
metrics = findall(app.PointLogWindow.UIFigure,'Tag','LogPointMetrics');
verifyTrue(testCase,any(strcmp(metrics.Data(:,1),'Plastic_Work_Per_Length [J/m]')));
clear cleanup;

    function keepGoing = inspectFirst(state)
        if state.EvaluationCount==1
            firstSeen = true;
            preview = findall(app.Ax_EnergyMap,'Type','image');
            verifyNumElements(testCase,preview,1);
            verifyEqual(testCase,preview.CData,app.GridResults.E);
            verifyEqual(testCase,nnz(preview.AlphaData),1);
            verifyEqual(testCase,state.LastObjectives(3), ...
                app.CurrentDetailData.Metrics.Plastic_Work_Per_Length);
        end
        keepGoing = true;
    end
end

function testThreeObjectiveSessionRoundTrip(testCase)
app = energyApp(); cleanup = onCleanup(@() delete(app));
result = app.runOptimization(smallGrid());
filename = [tempname '.mat']; cleanupFile = onCleanup(@() delete(filename));
app.saveSession(filename);
saved = load(filename,'Session');
verifyEqual(testCase,saved.Session.Version,7);
restored = LevelerApp('off'); cleanupRestored = onCleanup(@() delete(restored));
restored.loadSession(filename);
verifyEqual(testCase,restored.GridResults.Objectives,result.Objectives);
verifyEqual(testCase,restored.GridResults.E,result.E);
verifyEqual(testCase,restored.CurrentDetailData.Metrics.Plastic_Work_Per_Length, ...
    app.CurrentDetailData.Metrics.Plastic_Work_Per_Length,'AbsTol',1e-9);
verifyFalse(testCase,contains(restored.Ax_EnergyMap.Title.String,'unavailable'));
% Una mappa corrotta non deve sostituire la sessione coerente gia' caricata.
Session = saved.Session;
Session.Results.E(1) = Session.Results.E(1)+1;
save(filename,'Session','-mat');
verifyError(testCase,@() restored.loadSession(filename),'Leveler:SessionResults');
verifyEqual(testCase,restored.GridResults.E,result.E);
clear cleanupRestored cleanupFile cleanup;
end

function testLegacyClampedSessionKeepsOriginalTwoObjectivePareto(testCase)
app = energyApp(); cleanup = onCleanup(@() delete(app));
options = smallGrid(); options.ObjectiveCount = 2;
result = app.runOptimization(options);
filename = [tempname '.mat']; cleanupFile = onCleanup(@() delete(filename));
app.saveSession(filename);
stored = load(filename,'Session'); Session = stored.Session;
Session.Version = 6;
Session.Results = rmfield(Session.Results,'E');
save(filename,'Session','-mat');
app.loadSession(filename);
verifyEqual(testCase,app.GridResults.Objectives,result.Objectives);
verifyEqual(testCase,app.GridResults.ParetoIndices,result.ParetoIndices);
verifySize(testCase,app.GridResults.Objectives,[9 2]);
verifyTrue(testCase,contains(app.Ax_EnergyMap.Title.String,'unavailable'));
verifyTrue(testCase,contains(app.Lbl_Result.Text,'recalculated'));
app.openPareto(); previousWindow = app.ParetoWindow.UIFigure;
% Il run successivo usa tre obiettivi e aggiorna la stessa finestra.
fresh = app.runOptimization(smallGrid());
verifySize(testCase,fresh.Objectives,[9 3]);
verifyEqual(testCase,app.ParetoWindow.UIFigure,previousWindow);
verifyEqual(testCase,app.ParetoWindow.Result.Objectives,fresh.Objectives);
verifyFalse(testCase,contains(app.Ax_EnergyMap.Title.String,'unavailable'));
clear cleanupFile cleanup;
end

function app = energyApp()
sheet = normalizeSheet(); sheet.Defects.K0_Geo = 0; sheet.Mat.Rm = 5000;
app = LevelerApp('off'); app.setSheet(sheet); app.Edit_N.Value = 5;
app.Edit_MinX.Value = 0; app.Edit_MaxX.Value = 3;
app.Edit_MinY.Value = 0; app.Edit_MaxY.Value = 1;
end

function options = smallGrid()
options = struct('GridSize',3,'RefinementRounds',0,'MaxEvaluations',9, ...
    'ProgressFcn',@(~) true);
end
