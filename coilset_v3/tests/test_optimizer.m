function tests = test_optimizer
%TEST_OPTIMIZER Test numerici ripetibili, senza calcoli del kernel fisico.
tests = functiontests(localfunctions);
end

function setupOnce(testCase)
folder = fileparts(fileparts(mfilename('fullpath')));
testCase.TestData.PreviousPath = path;
addpath(folder, '-begin');
end

function teardownOnce(testCase)
path(testCase.TestData.PreviousPath);
end

function testParetoDominanceDuplicatesAndInvalidRows(testCase)
values = [1 4; 2 3; 3 2; 4 1; 3 4; 2 3; NaN 0; 0 0; 5 Inf];
allowed = true(9, 1);
allowed(8) = false;
verifyEqual(testCase, paretoMask(values, allowed), ...
    logical([1; 1; 1; 1; 0; 1; 0; 0; 0]));
verifyEmpty(testCase, paretoMask(zeros(0, 2)));
end

function testGridUnitsAndLegacyMetricAlias(testCase)
options = settings(@syntheticKernel);
options.GridSize = [3 4];
options.RefinementRounds = 0;
options.MaxEvaluations = 12;
result = optimizeIntermesh(struct('Rm', 250), [0 1; 0 2], options);
verifySize(testCase, result.X, [4 3]);
verifySize(testCase, result.Y, [4 3]);
verifyEqual(testCase, result.EvaluationCount, 12);
verifyEqual(testCase, result.Points, [result.X(:), result.Y(:)]);
verifyEqual(testCase, result.S(:), result.Objectives(:, 1));
verifyEqual(testCase, abs(result.C(:)) * 1000, result.Objectives(:, 2));
verifyEqual(testCase, result.E(:), result.Objectives(:, 3));
verifyEqual(testCase, result.Options.ObjectiveCount, 3);
verifyTrue(testCase, all(result.C(:) <= 0));
verifyFalse(testCase, any(result.Fail(:)));
verifyEqual(testCase, result.FieldX, 'I_in');
verifyEqual(testCase, result.FieldY, 'I_out');
options.KernelFcn = @legacyMetricKernel;
legacy = optimizeIntermesh(struct('Rm', 250), [0 1; 0 2], options);
verifyEqual(testCase, legacy.Objectives, result.Objectives);
verifyEqual(testCase, legacy.Feasible, result.Feasible);
end

function testEnergyChangesDominanceAndSignedFiniteValuesRemainValid(testCase)
options = settings(@energyKernel);
options.RefinementRounds = 0;
result = optimizeIntermesh(struct('Rm',250),[0 1;0 1],options);
verifySize(testCase,result.Objectives,[9 3]);
verifyTrue(testCase,all(result.Feasible));
verifyEqual(testCase,result.E(:),result.Objectives(:,3));
verifyEqual(testCase,result.ParetoIndices,1);
verifyEqual(testCase,result.Objectives(1,3),-55);
verifyEqual(testCase,result.ObjectiveUnits,{'MPa','1/m','J/m'});

% Stesse due variabili: l'opzione esplicita esclude solo il terzo obiettivo.
options.ObjectiveCount = 2;
legacy = optimizeIntermesh(struct('Rm',250),[0 1;0 1],options);
verifySize(testCase,legacy.Points,[9 2]);
verifySize(testCase,legacy.Objectives,[9 2]);
verifyEqual(testCase,numel(legacy.ParetoIndices),9);
verifyEqual(testCase,legacy.Objectives,result.Objectives(:,1:2));
verifyTrue(testCase,all(isnan(legacy.E(:))));
end

function testEnergyIsRequiredUnlessTwoObjectivesAreExplicit(testCase)
options = settings(@withoutEnergyKernel);
options.RefinementRounds = 0;
missing = optimizeIntermesh(struct('Rm',250),[0 1;0 1],options);
verifyTrue(testCase,all(strcmp(missing.Status,'invalid_metrics')));
verifyFalse(testCase,any(missing.Feasible));
verifyTrue(testCase,all(cellfun(@(s) contains(s,'Plastic_Work_Per_Length'),missing.Messages)));
options.ObjectiveCount = 2;
legacy = optimizeIntermesh(struct('Rm',250),[0 1;0 1],options);
verifyTrue(testCase,all(legacy.Feasible));
verifySize(testCase,legacy.Objectives,[9 2]);
empty = emptyIntermeshResult([],[],options);
verifySize(testCase,empty.Objectives,[0 2]);
verifySize(testCase,empty.Gradient.ObjectiveScale,[1 2]);
options.ObjectiveCount = 4;
verifyError(testCase,@() optimizeIntermesh(struct('Rm',250),[0 1;0 1],options), ...
    'Leveler:InvalidObjectiveCount');
end

function testFailuresExcludedAndRetained(testCase)
options = settings(@failureKernel);
options.RefinementRounds = 0;
result = optimizeIntermesh(struct('Rm', 250), [0 1; 0 1], options);
verifyEqual(testCase, result.EvaluationCount, 9);
verifyEqual(testCase, result.Status(1:5), ...
    {'not_converged'; 'stress_limit'; 'nonfinite'; 'kernel_error'; 'invalid_metrics'});
verifyFalse(testCase, any(result.Feasible(1:5)));
verifyTrue(testCase, all(result.Feasible(6:9)));
verifyTrue(testCase, all(result.ParetoIndices > 5));
verifyTrue(testCase, all(result.Fail(1:5)));
verifyNotEmpty(testCase, result.Messages{4});
end

function testBoundedDeterministicRefinementAndBudget(testCase)
options = settings(@syntheticKernel);
options.RefinementRounds = 3;
options.MaxEvaluations = 35;
first = optimizeIntermesh(struct('Rm', 250), [0 1; 0 1], options);
second = optimizeIntermesh(struct('Rm', 250), [0 1; 0 1], options);
verifyEqual(testCase, first.Points, second.Points);
verifyEqual(testCase, first.Objectives, second.Objectives);
verifyEqual(testCase, first.ParetoIndices, second.ParetoIndices);
verifyLessThanOrEqual(testCase, first.EvaluationCount, 35);
verifyGreaterThan(testCase, first.EvaluationCount, 9);
verifyGreaterThanOrEqual(testCase, min(first.Points(:)), 0);
verifyLessThanOrEqual(testCase, max(first.Points(:)), 1);
verifyEqual(testCase, size(unique(first.Points, 'rows'), 1), first.EvaluationCount);
verifyEqual(testCase, sort(first.ParetoIndices), ...
    find(paretoMask(first.Objectives, first.Feasible)));
gridBest = min(first.Objectives(1:9, :), [], 1);
verifyLessThanOrEqual(testCase, min(first.Objectives, [], 1), gridBest);
verifyTrue(testCase, any(min(first.Objectives, [], 1) < gridBest));
end

function testCancellationKeepsOnlyCompletedPoints(testCase)
options = settings(@syntheticKernel);
options.ProgressFcn = @(state) state.EvaluationCount < 4;
result = optimizeIntermesh(struct('Rm', 250), [0 1; 0 1], options);
verifyTrue(testCase, result.Cancelled);
verifyEqual(testCase, result.StopReason, 'cancelled');
verifyEqual(testCase, result.EvaluationCount, 4);
verifyEqual(testCase, result.GridEvaluationCount, 4);
verifySize(testCase, result.Points, [4 2]);
verifyTrue(testCase, all(isnan(result.S(5:end))));
verifyTrue(testCase, all(result.Fail(5:end)));
options.ProgressFcn = @(~) false;
empty = optimizeIntermesh(struct('Rm', 250), [0 1; 0 1], options);
verifyTrue(testCase, empty.Cancelled);
verifyEqual(testCase, empty.EvaluationCount, 0);
verifyEmpty(testCase, empty.ParetoIndices);
end

function testNoFeasiblePointsAndInvalidInputs(testCase)
options = settings(@syntheticKernel);
result = optimizeIntermesh(struct('Rm', 50), [0 1; 0 1], options);
verifyEqual(testCase, result.EvaluationCount, 9);
verifyEmpty(testCase, result.ParetoIndices);
verifyEqual(testCase, result.StopReason, 'no_feasible_points');
verifyError(testCase, @() optimizeIntermesh(struct('Rm', 250), [1 0; 0 1], options), ...
    'Leveler:InvalidBounds');
options.MaxEvaluations = 8;
verifyError(testCase, @() optimizeIntermesh(struct('Rm', 250), [0 1; 0 1], options), ...
    'Leveler:InsufficientBudget');
options.MaxEvaluations = 35;
options.ProgressFcn = @(~) [];
verifyError(testCase, @() optimizeIntermesh(struct('Rm', 250), [0 1; 0 1], options), ...
    'Leveler:InvalidCallbackResult');
end

function testSnapshotsPublishOnlyCompletedGridPointsIncludingFailures(testCase)
calls = 0;
ended = 0;
snapshots = {};
base = struct('Rm', 250);
bounds = [0 1; 0 1];
options = settings(@countingKernel);
options.RefinementRounds = 0;
options.PointEndFcn = @recordEnd;
options.SnapshotFcn = @recordSnapshot;
empty = emptyIntermeshResult(base, bounds, options);
verifyEqual(testCase, calls, 0);
verifyEmpty(testCase, empty.Points);
verifySize(testCase, empty.Points, [0 2]);
verifyTrue(testCase, empty.IsPartial);
verifyEqual(testCase, empty.Phase, 'waiting');
result = optimizeIntermesh(base, bounds, options);
verifyEqual(testCase, calls, result.EvaluationCount);
verifyEqual(testCase, numel(snapshots), calls + 2);
verifyEqual(testCase, cellfun(@(s) s.EvaluationCount, snapshots), [0 1:9 9]);
verifyEqual(testCase, sort(fieldnames(empty)), sort(fieldnames(result)));
verifyEqual(testCase, snapshots{end}, result);
verifyFalse(testCase, snapshots{end}.IsPartial);
verifyEqual(testCase, snapshots{end}.StopReason, 'completed');
verifyEqual(testCase, snapshots{3}.Status{2}, 'stress_limit');
verifyEqual(testCase, snapshots{5}.Status{4}, 'kernel_error');

    function metrics = countingKernel(p)
        calls = calls + 1;
        metrics = failureKernel(p);
    end

    function recordEnd(index, ~, ~, ~, ~)
        ended = index;
    end

    function recordSnapshot(snapshot)
        % La pubblicazione avviene dopo il log del punto e dopo la griglia.
        verifyEqual(testCase, snapshot.EvaluationCount, calls);
        verifyEqual(testCase, snapshot.EvaluationCount, ended);
        verifyEqual(testCase, snapshot.GridEvaluationCount, calls);
        verifySize(testCase, snapshot.Objectives, [calls 3]);
        flatStress = snapshot.S(:);
        flatCurvature = snapshot.C(:);
        flatFailure = snapshot.Fail(:);
        flatEnergy = snapshot.E(:);
        verifyEqual(testCase, flatStress(1:calls), snapshot.Objectives(:, 1));
        verifyEqual(testCase, flatCurvature(1:calls), snapshot.SignedCurvature);
        verifyEqual(testCase, flatFailure(1:calls), ~snapshot.Feasible);
        verifyEqual(testCase, flatEnergy(1:calls), snapshot.Objectives(:,3));
        verifyTrue(testCase, all(isnan(snapshot.S(calls+1:end))));
        verifyTrue(testCase, all(snapshot.Fail(calls+1:end)));
        verifyEqual(testCase, sort(snapshot.ParetoIndices), ...
            find(paretoMask(snapshot.Objectives, snapshot.Feasible)));
        if snapshot.IsPartial
            verifyEqual(testCase, snapshot.StopReason, 'running');
            verifyEqual(testCase, snapshot.Phase, 'grid');
        end
        snapshots{end+1} = snapshot;
    end
end

function testSnapshotsFollowNewGradientAndRefinementCallsWithoutReevaluation(testCase)
calls = 0;
snapshots = {};
options = settings(@countingKernel);
options.GradientEnabled = true;
options.GradientMaxIterations = 1;
options.RefinementRounds = 1;
options.MaxEvaluations = 80;
options.SnapshotFcn = @recordSnapshot;
result = optimizeIntermesh(struct('Rm', 250), [0 1; 0 1], options);
verifyEqual(testCase, calls, result.EvaluationCount);
verifyEqual(testCase, numel(snapshots), calls + 2);
verifyEqual(testCase, cellfun(@(s) s.EvaluationCount, snapshots), ...
    [0 1:calls calls]);
phases = cellfun(@(s) s.Phase, snapshots, 'UniformOutput', false);
verifyTrue(testCase, any(strcmp(phases, 'gradient')));
verifyTrue(testCase, any(strcmp(phases, 'refinement')));
verifyGreaterThan(testCase, result.Gradient.EvaluationCount, 0);
verifyEqual(testCase, snapshots{end}, result);
verifyEqual(testCase, size(unique(result.Points, 'rows'), 1), calls);

    function metrics = countingKernel(p)
        calls = calls + 1;
        metrics = syntheticKernel(p);
    end

    function recordSnapshot(snapshot)
        verifyEqual(testCase, snapshot.EvaluationCount, calls);
        verifySize(testCase, snapshot.Points, [calls 2]);
        verifyFalse(testCase, any(cellfun(@isempty, snapshot.Status)));
        verifyEqual(testCase, sort(snapshot.ParetoIndices), ...
            find(paretoMask(snapshot.Objectives, snapshot.Feasible)));
        if calls > 9
            verifyEqual(testCase, snapshot.GridEvaluationCount, 9);
            verifyEqual(testCase, snapshot.S(:), snapshot.Objectives(1:9, 1));
            if strcmp(snapshot.Phase, 'gradient')
                verifyEqual(testCase, snapshot.Gradient.EvaluationCount, calls - 9);
            end
        end
        snapshots{end+1} = snapshot;
    end
end

function testSnapshotFinalCancellationAndErrorKeepCompletedPoints(testCase)
snapshots = {};
options = settings(@syntheticKernel);
options.SnapshotFcn = @recordSnapshot;
options.ProgressFcn = @(state) state.EvaluationCount < 2;
cancelled = optimizeIntermesh(struct('Rm', 250), [0 1; 0 1], options);
verifyEqual(testCase, snapshots{end}, cancelled);
verifyFalse(testCase, snapshots{end}.IsPartial);
verifyEqual(testCase, snapshots{end}.StopReason, 'cancelled');
verifyEqual(testCase, snapshots{end}.EvaluationCount, 2);

snapshots = {};
options.ProgressFcn = [];
options.PointStartFcn = @failBeforeSecondKernel;
verifyError(testCase, @() optimizeIntermesh(struct('Rm', 250), [0 1; 0 1], options), ...
    'Leveler:LogIntentionalFailure');
verifyEqual(testCase, cellfun(@(s) s.EvaluationCount, snapshots), [0 1 1]);
verifyFalse(testCase, snapshots{end}.IsPartial);
verifyEqual(testCase, snapshots{end}.StopReason, 'error');
verifyEqual(testCase, snapshots{end}.Phase, 'error');
verifyEqual(testCase, snapshots{end}.GridEvaluationCount, 1);
verifyEqual(testCase, snapshots{end}.Status, {'ok'});

    function recordSnapshot(snapshot)
        snapshots{end+1} = snapshot;
    end

    function failBeforeSecondKernel(index, ~, ~)
        if index == 2
            error('Leveler:LogIntentionalFailure', 'Errore intenzionale prima del kernel.');
        end
    end
end

function testExplorerLimitsSelectActualPointAndAllowInspection(testCase)
assumeTrue(testCase, usejava('jvm'), 'Il test grafico richiede la JVM MATLAB.');
options = settings(@syntheticKernel);
options.RefinementRounds = 0;
result = optimizeIntermesh(struct('Rm', 250), [0 1; 0 1], options);
applied = [];
explorer = ParetoExplorer(result, @recordSelection);
cleanup = onCleanup(@() delete(explorer));
explorer.UIFigure.Visible = 'off';
index = result.ParetoIndices(1);
explorer.selectPoint(index);
verifyEqual(testCase, explorer.SelectedIndex, index);
verifyEqual(testCase, char(explorer.ApplyButton.Enable), 'on');
explorer.ApplyButton.ButtonPushedFcn([], []);
verifyEqual(testCase, applied, result.Points(index, :));

% Il limite e' inclusivo; il medesimo campione e' applicabile sulla soglia.
explorer.LimitStress.Value = true;
explorer.MaxStress.Value = result.Objectives(index, 1);
explorer.LimitCurvature.Value = true;
explorer.MaxCurvature.Value = result.Objectives(index, 2);
explorer.updateLimits();
verifyEqual(testCase, char(explorer.ApplyButton.Enable), 'on');
explorer.MaxStress.Value = result.Objectives(index, 1) / 2;
explorer.updateLimits();
verifyEqual(testCase, char(explorer.ApplyButton.Enable), 'on');
verifyNotEmpty(testCase, findall(explorer.Axes, 'Tag', 'StressExcluded'));
verifyNotEmpty(testCase, findall(explorer.Axes, 'Tag', 'CurvatureExcluded'));
applied = [];
explorer.ApplyButton.ButtonPushedFcn([], []);
verifyEqual(testCase, applied, result.Points(index, :));
verifyError(testCase, @() explorer.selectPoint(1000), 'Leveler:InvalidSelection');

    function recordSelection(in, out)
        applied = [in out];
    end
end

function testExplorerOverlappingPointsAndAllExcluded(testCase)
assumeTrue(testCase, usejava('jvm'), 'Il test grafico richiede la JVM MATLAB.');
options = settings(@constantKernel);
options.RefinementRounds = 0;
result = optimizeIntermesh(struct('Rm', 100), [0 1; 0 1], options);
verifyTrue(testCase, all(result.Feasible)); % Il limite Rm e' inclusivo.
verifyEqual(testCase, numel(result.ParetoIndices), 9);
applied = [];
explorer = ParetoExplorer(result, @recordSelection);
cleanup = onCleanup(@() delete(explorer));
explorer.UIFigure.Visible = 'off';
explorer.PointSelector.Value = 9;
explorer.PointSelector.ValueChangedFcn(explorer.PointSelector, []);
verifyEqual(testCase, explorer.SelectedIndex, 9);
explorer.ApplyButton.ButtonPushedFcn([], []);
verifyEqual(testCase, applied, result.Points(9, :));

% Anche cambiando un controllo senza l'evento, la vista aggiorna i limiti;
% ispezionare un campione escluso non lo rende ammissibile.
explorer.LimitStress.Value = true;
explorer.MaxStress.Value = 0;
applied = [];
explorer.ApplyButton.ButtonPushedFcn([], []);
verifyEqual(testCase, applied, result.Points(9, :));
verifyEqual(testCase, char(explorer.ApplyButton.Enable), 'on');
verifyTrue(testCase, contains(explorer.SummaryLabel.Text, '0 punti nei limiti'));
verifyEqual(testCase, explorer.SelectedIndex, 9);

    function recordSelection(in, out)
        applied = [in out];
    end
end

function testExplorerWithoutFeasiblePoints(testCase)
assumeTrue(testCase, usejava('jvm'), 'Il test grafico richiede la JVM MATLAB.');
options = settings(@constantKernel);
result = optimizeIntermesh(struct('Rm', 50), [0 1; 0 1], options);
explorer = ParetoExplorer(result);
cleanup = onCleanup(@() delete(explorer));
explorer.UIFigure.Visible = 'off';
verifyEmpty(testCase, explorer.SelectedIndex);
verifyEqual(testCase, char(explorer.ApplyButton.Enable), 'off');
verifyEqual(testCase, char(explorer.PointSelector.Enable), 'off');
explorer.LimitStress.Value = true;
explorer.MaxStress.Value = 0;
explorer.updateLimits();
verifyNotEmpty(testCase, findall(explorer.Axes, 'Tag', 'StressExcluded'));
end

function options = settings(kernel)
options = struct('GridSize', 3, 'RefinementRounds', 2, ...
    'MaxEvaluations', 35, 'KernelFcn', kernel);
end

function metrics = syntheticKernel(p)
metrics = struct('Residual_Stress_RMS', ...
    10 + (p.I_in - 0.23)^2 + (p.I_out - 0.8)^2, ...
    'Curvature', -((p.I_in - 0.77)^2 + (p.I_out - 0.2)^2) / 1000, ...
    'Plastic_Work_Per_Length', 7, 'Max_Total_Stress', 100, 'Converged', true);
end

function metrics = constantKernel(~)
metrics = struct('Residual_Stress_RMS', 5, 'Curvature', -0.001, ...
    'Plastic_Work_Per_Length', 7, 'Max_Total_Stress', 100, 'Converged', true);
end

function metrics = energyKernel(p)
metrics = constantKernel(p);
metrics.Plastic_Work_Per_Length = 100*p.I_in+10*p.I_out-55;
end

function metrics = withoutEnergyKernel(p)
metrics = rmfield(syntheticKernel(p),'Plastic_Work_Per_Length');
end

function metrics = legacyMetricKernel(p)
metrics = syntheticKernel(p);
metrics.Residual_Stress_Surface = metrics.Residual_Stress_RMS;
metrics = rmfield(metrics, 'Residual_Stress_RMS');
end

function metrics = failureKernel(p)
metrics = syntheticKernel(p);
if p.I_in == 0 && p.I_out == 0
    metrics.Converged = false;
elseif p.I_in == 0 && p.I_out == 0.5
    metrics.Max_Total_Stress = 251;
elseif p.I_in == 0 && p.I_out == 1
    metrics.Residual_Stress_RMS = NaN;
elseif p.I_in == 0.5 && p.I_out == 0
    error('Leveler:TestFailure', 'Errore intenzionale del kernel sintetico.');
elseif p.I_in == 0.5 && p.I_out == 0.5
    metrics = rmfield(metrics, 'Converged');
end
end
