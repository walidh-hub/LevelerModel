function tests = test_optimization_cleanup
%TEST_OPTIMIZATION_CLEANUP Errori e annullamento devono sempre sbloccare l'UI.
% Il kernel fittizio evita calcoli fisici: qui interessa il ciclo di vita
% della finestra di avanzamento e dei controlli della finestra principale.
tests = functiontests(localfunctions);
end

function testInvalidBoundsPreservePreviousResults(testCase)
app = LevelerApp('off');
previousProgress = findall(groot,'Tag','OptimizationProgress');
cleanup = onCleanup(@() closeTestApp(app,previousProgress));
app.setSheet(normalizeSheet());
previousResult = app.runOptimization(fastOptions());
previousSheet = app.CurrentSheetData;
app.Edit_I_in.Value = 0.123;
app.Edit_I_out.Value = 0.456;
previousMessage = app.Lbl_Result.Text;
invalidBounds = {[2 1;0 1], [1 1;0 1], [0 1;2 1], [0 1;1 1]};
for k = 1:numel(invalidBounds)
    bounds = invalidBounds{k};
    app.Edit_MinX.Value = bounds(1,1); app.Edit_MaxX.Value = bounds(1,2);
    app.Edit_MinY.Value = bounds(2,1); app.Edit_MaxY.Value = bounds(2,2);
    verifyError(testCase,@() app.runOptimization(fastOptions()),'Leveler:InvalidBounds');
    verifyEqual(testCase,app.GridResults,previousResult);
    verifyEqual(testCase,app.CurrentSheetData,previousSheet);
    verifyEqual(testCase,[app.Edit_I_in.Value app.Edit_I_out.Value],[0.123 0.456]);
    verifyEqual(testCase,app.Lbl_Result.Text,previousMessage);
    verifyReady(testCase,app,previousProgress);
end
app.Edit_MinX.Value = 0; app.Edit_MaxX.Value = 1;
app.Edit_MinY.Value = 0; app.Edit_MaxY.Value = 1;
verifyCanRunAgain(testCase,app,previousProgress);
clear cleanup;
end

function testInvalidCallbackSetupReleasesControls(testCase)
app = LevelerApp('off');
previousProgress = findall(groot,'Tag','OptimizationProgress');
cleanup = onCleanup(@() closeTestApp(app,previousProgress));
app.setSheet(normalizeSheet());
options = fastOptions();
options.PointStartFcn = 42;
verifyError(testCase,@() app.runOptimization(options),'Leveler:InvalidCallback');
verifyReady(testCase,app,previousProgress);
verifyCanRunAgain(testCase,app,previousProgress);
clear cleanup;
end

function testInvalidBudgetReleasesProgressAndControls(testCase)
app = LevelerApp('off');
previousProgress = findall(groot,'Tag','OptimizationProgress');
cleanup = onCleanup(@() closeTestApp(app,previousProgress));
app.setSheet(normalizeSheet());
options = fastOptions();
options.MaxEvaluations = 3;
verifyError(testCase,@() app.runOptimization(options),'Leveler:InsufficientBudget');
verifyReady(testCase,app,previousProgress);
verifyCanRunAgain(testCase,app,previousProgress);
clear cleanup;
end

function testStartupErrorClosesExistingProgress(testCase)
app = LevelerApp('off');
previousProgress = findall(groot,'Tag','OptimizationProgress');
cleanup = onCleanup(@() closeTestApp(app,previousProgress));
app.setSheet(normalizeSheet());
progressWasPresent = false;
options = fastOptions();
options.EventFcn = @failAtStartup;
verifyError(testCase,@() app.runOptimization(options),'Leveler:TestStartupFailure');
verifyTrue(testCase,progressWasPresent);
verifyReady(testCase,app,previousProgress);
verifyCanRunAgain(testCase,app,previousProgress);
clear cleanup;

    function failAtStartup(event)
        if strcmp(event.Type,'phase_start')
            progressWasPresent = numel(findall(groot,'Tag','OptimizationProgress')) ...
                == numel(previousProgress)+1;
            error('Leveler:TestStartupFailure','Errore di avvio intenzionale.');
        end
    end
end

function testProgressCallbackErrorAllowsAnotherRun(testCase)
app = LevelerApp('off');
previousProgress = findall(groot,'Tag','OptimizationProgress');
cleanup = onCleanup(@() closeTestApp(app,previousProgress));
app.setSheet(normalizeSheet());
options = fastOptions();
options.ProgressFcn = @failAfterFirstPoint;
verifyError(testCase,@() app.runOptimization(options),'Leveler:TestProgressFailure');
verifyEqual(testCase,app.GridResults.EvaluationCount,1);
verifyReady(testCase,app,previousProgress);
verifyCanRunAgain(testCase,app,previousProgress);
clear cleanup;

    function keepGoing = failAfterFirstPoint(state)
        if state.EvaluationCount > 0
            error('Leveler:TestProgressFailure','Errore di avanzamento intenzionale.');
        end
        keepGoing = true;
    end
end

function testProgressCloseStillCancelsAfterCurrentPoint(testCase)
app = LevelerApp('off');
previousProgress = findall(groot,'Tag','OptimizationProgress');
cleanup = onCleanup(@() closeTestApp(app,previousProgress));
app.setSheet(normalizeSheet());
options = fastOptions();
options.PointEndFcn = @requestCloseAfterFirstPoint;
result = app.runOptimization(options);
verifyTrue(testCase,result.Cancelled);
verifyEqual(testCase,result.EvaluationCount,1);
verifyReady(testCase,app,previousProgress);
verifyCanRunAgain(testCase,app,previousProgress);
clear cleanup;

    function requestCloseAfterFirstPoint(index,varargin)
        if index ~= 1, return; end
        dialogs = findall(groot,'Tag','OptimizationProgress');
        for dialog = dialogs(:)'
            if ~any(dialog == previousProgress)
                dialog.CloseRequestFcn(dialog,[]);
            end
        end
    end
end

function options = fastOptions()
options = struct('GridSize',2,'RefinementRounds',0,'MaxEvaluations',4, ...
    'KernelFcn',@excludedKernel);
end

function metrics = excludedKernel(~)
% Nessun punto Pareto: il completamento non richiede un dettaglio fisico.
metrics = struct('Residual_Stress_RMS',10,'Curvature',0.001, ...
    'Max_Total_Stress',100,'Converged',false);
end

function verifyReady(testCase,app,previousProgress)
verifyEqual(testCase,numel(findall(groot,'Tag','OptimizationProgress')),numel(previousProgress));
controls = {app.Edit_MinX app.Edit_MaxX app.Edit_MinY app.Edit_MaxY ...
    app.Edit_I_in app.Edit_I_out app.Btn_Run app.Btn_Simulate app.Btn_LoadSheet};
for k = 1:numel(controls)
    verifyEqual(testCase,char(controls{k}.Enable),'on');
end
end

function verifyCanRunAgain(testCase,app,previousProgress)
% Un secondo run ammesso verifica anche che IsRunning sia stato azzerato.
options = fastOptions();
options.ProgressFcn = @(~) false;
result = app.runOptimization(options);
verifyTrue(testCase,result.Cancelled);
verifyEqual(testCase,result.EvaluationCount,0);
verifyReady(testCase,app,previousProgress);
end

function closeTestApp(app,previousProgress)
dialogs = findall(groot,'Tag','OptimizationProgress');
for dialog = dialogs(:)'
    if ~any(dialog == previousProgress), delete(dialog); end
end
if isvalid(app), delete(app); end
end
