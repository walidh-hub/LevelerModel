function tests = test_gradient
%TEST_GRADIENT Verifica l'affinamento sui minimi di funzioni note.
% I kernel sintetici separano l'algoritmo di ricerca dalla fisica dei rulli.
tests = functiontests(localfunctions);
end

function setupOnce(testCase)
testCase.TestData.PreviousPath = path;
addpath(fileparts(fileparts(mfilename('fullpath'))), '-begin');
end

function teardownOnce(testCase)
path(testCase.TestData.PreviousPath);
end

function testDisabledGradientPreservesExistingSearch(testCase)
options = settings(@quadraticKernel);
options.RefinementRounds = 2;
options.MaxEvaluations = 50;
options = rmfield(options, 'GradientEnabled');
original = optimizeIntermesh(base(), [0 1; 0 1], options);
options.GradientEnabled = false;
disabled = optimizeIntermesh(base(), [0 1; 0 1], options);
verifyEqual(testCase, disabled.Points, original.Points);
verifyEqual(testCase, disabled.Objectives, original.Objectives);
verifyEqual(testCase, disabled.Feasible, original.Feasible);
verifyEqual(testCase, disabled.ParetoIndices, original.ParetoIndices);
verifyFalse(testCase, disabled.Options.GradientEnabled);
verifyFalse(testCase, disabled.Gradient.Enabled);
verifyEqual(testCase, disabled.Gradient.EvaluationCount, 0);
end

function testDisabledGradientIgnoresOnlyStepOrdering(testCase)
calls = 0;
options = settings(@countingKernel);
options.GradientEnabled = false;
options.GradientStepTolerance = 0.2;
options.GradientInitialStep = 0.1;
disabled = optimizeIntermesh(base(), [0 1; 0 1], options);
verifyEqual(testCase, disabled.EvaluationCount, 9);
verifyEqual(testCase, calls, 9);

% L'ordine tra i passi conta solo quando il solver e' attivo. Valori
% singolarmente invalidi restano errori anche con la casella disattivata.
calls = 0;
options.GradientEnabled = true;
verifyError(testCase, @() optimizeIntermesh(base(), [0 1; 0 1], options), ...
    'Leveler:InvalidGradientOptions');
verifyEqual(testCase, calls, 0);
options.GradientEnabled = false;
options.GradientInitialStep = -1;
caught = false;
try
    optimizeIntermesh(base(), [0 1; 0 1], options);
catch
    caught = true;
end
verifyTrue(testCase, caught);
verifyEqual(testCase, calls, 0);

    function metrics = countingKernel(p)
        calls = calls + 1;
        metrics = quadraticKernel(p);
    end
end

function testGradientFindsOffGridMinimaInPhysicalCoordinates(testCase)
bounds = [-6 6; -2 2];
options = settings(@physicalKernel);
result = optimizeIntermesh(base(), bounds, options);
u = (result.Points - bounds(:, 1)') ./ diff(bounds, 1, 2)';
verifyTrue(testCase, result.Gradient.Enabled);
verifyGreaterThan(testCase, result.Gradient.EvaluationCount, 0);
verifyEqual(testCase, numel(result.Gradient.Runs), 4);
verifyLessThan(testCase, min(vecnorm(u - [0.23 0.81], 2, 2)), 0.025);
verifyLessThan(testCase, min(vecnorm(u - [0.77 0.19], 2, 2)), 0.025);
verifyGreaterThanOrEqual(testCase, min(u(:)), -1e-12);
verifyLessThanOrEqual(testCase, max(u(:)), 1 + 1e-12);
verifyEqual(testCase, result.GridEvaluationCount, 9);
verifyEqual(testCase, sort(result.ParetoIndices), ...
    find(paretoMask(result.Objectives, result.Feasible)));
for k = 1:numel(result.Gradient.Runs)
    run = result.Gradient.Runs(k);
    verifyTrue(testCase, result.Feasible(run.StartIndex));
    verifyTrue(testCase, result.Feasible(run.FinalIndex));
    verifyLessThanOrEqual(testCase, run.Iterations, options.GradientMaxIterations);
    verifyNotEmpty(testCase, run.StopReason);
end
end

function testObjectiveUnitsDoNotChangeNormalizedCompromise(testCase)
options = settings(@unequalQuadraticKernel);
reference = optimizeIntermesh(base(), [0 1; 0 1], options);
options.KernelFcn = @rescaledQuadraticKernel;
rescaled = optimizeIntermesh(base(), [0 1; 0 1], options);

% Qui l'energia e' costante: il minimo analitico dipende dai due costi
% variabili. Le loro scale sono fissate dalla griglia; non si divide per
% l'intervallo nullo del terzo obiettivo.
gridObjectives = reference.Objectives(1:reference.GridEvaluationCount, :);
verifyEqual(testCase,gridObjectives(:,3),zeros(reference.GridEvaluationCount,1));
scales = max(gridObjectives(:,1:2), [], 1) - min(gridObjectives(:,1:2), [], 1);
targetA = [0.2 0.25];
targetB = [0.8 0.65];
expected = (targetA / scales(1) + targetB / scales(2)) / sum(1 ./ scales);
refRun = compromiseRun(reference);
scaledRun = compromiseRun(rescaled);
verifyEqual(testCase,refRun.Weight,ones(1,3)/3);
verifyEqual(testCase,scaledRun.Weight,refRun.Weight);
referencePoint = reference.Points(refRun.FinalIndex, :);
rescaledPoint = rescaled.Points(scaledRun.FinalIndex, :);
verifyEqual(testCase, referencePoint, expected, 'AbsTol', 0.015);
verifyEqual(testCase, rescaledPoint, expected, 'AbsTol', 0.015);
verifyEqual(testCase, rescaledPoint, referencePoint, 'AbsTol', 0.005);
end

function testProjectedDescentCanRefineAlongBoundary(testCase)
options = settings(@boundaryKernel);
result = optimizeIntermesh(base(), [0 1; 0 1], options);
verifyGreaterThanOrEqual(testCase, min(result.Points(:)), 0);
verifyLessThanOrEqual(testCase, max(result.Points(:)), 1);
% Il minimo senza vincoli e' [-0.25, 0.37]; nel dominio diventa [0, 0.37].
verifyLessThan(testCase, min(vecnorm(result.Points - [0 0.37], 2, 2)), 0.02);
verifyLessThan(testCase, min(result.Objectives(:, 1)), ...
    min(result.Objectives(1:9, 1)) - 0.01);
end

function testLargeOutwardGradientDoesNotBlockFreeCoordinate(testCase)
options = settings(@strongBoundaryKernel);
result = optimizeIntermesh(base(), [0 1; 0 1], options);
verifyLessThan(testCase, min(vecnorm(result.Points - [0 0.37], 2, 2)), 0.02);
verifyGreaterThanOrEqual(testCase, min(result.Points(:)), 0);
verifyLessThanOrEqual(testCase, max(result.Points(:)), 1);
end

function testOneSidedDifferenceCanLeaveFeasibilityBoundary(testCase)
options = settings(@oneSidedKernel);
result = optimizeIntermesh(base(), [0 1; 0 1], options);
verifyTrue(testCase, any(strcmp(result.Status, 'contact_infeasible')));
points = result.Points(result.Feasible, :);
verifyLessThan(testCase, min(vecnorm(points - [0.63 0.37], 2, 2)), 0.025);
for k = 1:numel(result.Gradient.Runs)
    run = result.Gradient.Runs(k);
    verifyTrue(testCase, result.Feasible(run.FinalIndex));
end
end

function testNearConstantObjectiveDoesNotAmplifyRoundoff(testCase)
kernels = {@almostConstantKernel, @almostZeroKernel};
for k = 1:numel(kernels)
    options = settings(kernels{k});
    result = optimizeIntermesh(base(), [0 1; 0 1], options);
    run = compromiseRun(result);
    verifyEqual(testCase, result.Points(run.FinalIndex, :), [0.63 0.37], 'AbsTol', 0.025);
    verifyGreaterThanOrEqual(testCase, result.Gradient.ObjectiveScale(1), 1);
    verifyTrue(testCase, all(isfinite(result.Gradient.ObjectiveScale)));
end
end

function testEveryKernelCallConsumesSharedBudgetAndCacheAvoidsDuplicates(testCase)
calls = 0;
options = settings(@countingKernel);
options.RefinementRounds = 2;
options.MaxEvaluations = 37;
result = optimizeIntermesh(base(), [0 1; 0 1], options);
verifyEqual(testCase, result.EvaluationCount, calls);
verifyLessThanOrEqual(testCase, calls, options.MaxEvaluations);
verifyEqual(testCase, size(unique(result.Points, 'rows'), 1), calls);
verifyGreaterThan(testCase, result.Gradient.EvaluationCount, 0);
verifyLessThanOrEqual(testCase, result.Gradient.EvaluationCount, calls - 9);
verifyEqual(testCase, result.Options.GradientMaxIterations, ...
    options.GradientMaxIterations);
verifyEqual(testCase, result.Options.GradientTolerance, options.GradientTolerance);
verifyEqual(testCase, result.Options.GradientStepTolerance, options.GradientStepTolerance);
verifyEqual(testCase, result.Options.GradientInitialStep, options.GradientInitialStep);
verifyEqual(testCase, result.Options.GradientDifferenceStep, options.GradientDifferenceStep);

    function metrics = countingKernel(p)
        calls = calls + 1;
        metrics = quadraticKernel(p);
    end
end

function testThirdObjectiveGradientUsesItsOwnScaleAndFindsEnergyMinimum(testCase)
options = settings(@energyKernel);
result = optimizeIntermesh(base(),[0 1;0 1],options);
verifySize(testCase,result.Objectives,[result.EvaluationCount 3]);
verifyEqual(testCase,numel(result.Gradient.Runs),4);
weights = vertcat(result.Gradient.Runs.Weight);
verifyEqual(testCase,weights,[eye(3);ones(1,3)/3]);
verifySize(testCase,result.Gradient.ObjectiveOffset,[1 3]);
verifySize(testCase,result.Gradient.ObjectiveScale,[1 3]);
verifyGreaterThan(testCase,result.Gradient.ObjectiveScale(3),1e4);
energyIndex = find(arrayfun(@(r) isequal(r.Weight,[0 0 1]),result.Gradient.Runs));
verifyNumElements(testCase,energyIndex,1);
energyRun = result.Gradient.Runs(energyIndex);
verifyEqual(testCase,result.Points(energyRun.FinalIndex,:),[0.37 0.63],'AbsTol',0.025);
verifyLessThan(testCase,energyRun.FinalCost,energyRun.InitialCost);
verifyTrue(testCase,all(result.Feasible));
verifyTrue(testCase,any(result.Objectives(:,3)<0));
end

function testExplicitTwoObjectiveGradientKeepsThreeSearches(testCase)
options = settings(@quadraticKernel);
options.ObjectiveCount = 2;
result = optimizeIntermesh(base(),[0 1;0 1],options);
verifyEqual(testCase,numel(result.Gradient.Runs),3);
verifyEqual(testCase,vertcat(result.Gradient.Runs.Weight),[1 0;0 1;0.5 0.5]);
verifySize(testCase,result.Objectives,[result.EvaluationCount 2]);
verifySize(testCase,result.Gradient.ObjectiveScale,[1 2]);
verifyTrue(testCase,all(isnan(result.E(:))));
end

function testCancelDuringGradientKeepsCompletedEvaluations(testCase)
calls = 0;
gradientSeen = false;
options = settings(@countingKernel);
options.ProgressFcn = @cancelGradient;
result = optimizeIntermesh(base(), [0 1; 0 1], options);
verifyTrue(testCase, gradientSeen);
verifyTrue(testCase, result.Cancelled);
verifyEqual(testCase, result.StopReason, 'cancelled');
verifyEqual(testCase, result.GridEvaluationCount, 9);
verifyEqual(testCase, result.EvaluationCount, 11);
verifyEqual(testCase, calls, result.EvaluationCount);
verifyEqual(testCase, result.Gradient.EvaluationCount, 2);
verifySize(testCase, result.Points, [11 2]);
verifyTrue(testCase, all(result.Feasible));

    function metrics = countingKernel(p)
        calls = calls + 1;
        metrics = quadraticKernel(p);
    end

    function proceed = cancelGradient(state)
        gradientSeen = gradientSeen || strcmp(state.Phase, 'gradient');
        proceed = ~(strcmp(state.Phase, 'gradient') && state.EvaluationCount >= 11);
    end
end

function testInvalidDifferenceSamplesCannotBecomeDescentSeeds(testCase)
options = settings(@gridOnlyKernel);
options.MaxEvaluations = 80;
result = optimizeIntermesh(base(), [0 1; 0 1], options);
verifyGreaterThan(testCase, result.EvaluationCount, 9);
verifyTrue(testCase, all(result.Feasible(1:9)));
verifyFalse(testCase, any(result.Feasible(10:end)));
verifyTrue(testCase, all(result.ParetoIndices <= 9));
for k = 1:numel(result.Gradient.Runs)
    run = result.Gradient.Runs(k);
    verifyTrue(testCase, result.Feasible(run.StartIndex));
    verifyTrue(testCase, result.Feasible(run.FinalIndex));
    verifyEqual(testCase, run.FinalIndex, run.StartIndex);
    verifyNotEmpty(testCase, run.StopReason);
end
end

function testFlatZeroObjectivesStopWithoutArtificialMotion(testCase)
options = settings(@zeroKernel);
result = optimizeIntermesh(base(), [0 1; 0 1], options);
verifyTrue(testCase, all(result.Feasible));
verifyEqual(testCase, result.Objectives, zeros(result.EvaluationCount, 3));
verifyLessThanOrEqual(testCase, result.EvaluationCount, 21);
for k = 1:numel(result.Gradient.Runs)
    run = result.Gradient.Runs(k);
    verifyEqual(testCase, run.FinalIndex, run.StartIndex);
    verifyNotEmpty(testCase, run.StopReason);
end
end

function testIterationLimitAndExactGridBudget(testCase)
options = settings(@quadraticKernel);
options.GradientMaxIterations = 1;
oneIteration = optimizeIntermesh(base(), [0 1; 0 1], options);
verifyEqual(testCase, numel(oneIteration.Gradient.Runs), 4);
verifyLessThanOrEqual(testCase, [oneIteration.Gradient.Runs.Iterations], ones(1, 4));
options.MaxEvaluations = 9;
gridOnly = optimizeIntermesh(base(), [0 1; 0 1], options);
verifyEqual(testCase, gridOnly.EvaluationCount, 9);
verifyEqual(testCase, gridOnly.Gradient.EvaluationCount, 0);
verifyEqual(testCase, gridOnly.StopReason, 'budget');
options.MaxEvaluations = 10;
oneProbe = optimizeIntermesh(base(), [0 1; 0 1], options);
verifyEqual(testCase, oneProbe.EvaluationCount, 10);
verifyEqual(testCase, oneProbe.Gradient.EvaluationCount, 1);
verifyEqual(testCase, oneProbe.StopReason, 'budget');
end

function testInvalidGradientSettingsFailBeforeSimulation(testCase)
cases = {'GradientEnabled', [true false]; ...
    'GradientEnabled', 2; ...
    'GradientMaxIterations', -1; ...
    'GradientMaxIterations', 1.5; ...
    'GradientTolerance', -1; ...
    'GradientTolerance', NaN; ...
    'GradientStepTolerance', -1; ...
    'GradientInitialStep', 0; ...
    'GradientDifferenceStep', 0};
calls = 0;
for k = 1:size(cases, 1)
    options = settings(@unexpectedKernel);
    options.(cases{k, 1}) = cases{k, 2};
    caught = false;
    try
        optimizeIntermesh(base(), [0 1; 0 1], options);
    catch
        caught = true;
    end
    verifyTrue(testCase, caught, sprintf('Accettata opzione non valida: %s', cases{k, 1}));
end
verifyEqual(testCase, calls, 0);

    function metrics = unexpectedKernel(p)
        calls = calls + 1;
        metrics = quadraticKernel(p);
    end
end

function p = base()
p = struct('Rm', 250);
end

function options = settings(kernel)
options = struct('GridSize', 3, 'RefinementRounds', 0, ...
    'MaxEvaluations', 450, 'KernelFcn', kernel, 'GradientEnabled', true, ...
    'GradientMaxIterations', 45, 'GradientTolerance', 1e-9, ...
    'GradientStepTolerance', 1e-5, 'GradientInitialStep', 0.1, ...
    'GradientDifferenceStep', 0.001);
end

function metrics = quadraticKernel(p)
u = [p.I_in p.I_out];
metrics = objectiveMetrics(10 + sum((u - [0.23 0.81]).^2), ...
    0.005 + sum((u - [0.77 0.19]).^2));
end

function metrics = physicalKernel(p)
p.I_in = (p.I_in + 6) / 12;
p.I_out = (p.I_out + 2) / 4;
metrics = quadraticKernel(p);
end

function metrics = energyKernel(p)
metrics = quadraticKernel(p);
metrics.Plastic_Work_Per_Length = -2e4+1e5*sum(([p.I_in p.I_out]-[0.37 0.63]).^2);
end

function metrics = unequalQuadraticKernel(p)
u = [p.I_in p.I_out];
metrics = objectiveMetrics(2 + sum((u - [0.2 0.25]).^2), ...
    0.01 + sum((u - [0.8 0.65]).^2));
end

function metrics = rescaledQuadraticKernel(p)
metrics = unequalQuadraticKernel(p);
metrics.Residual_Stress_RMS = 2e5 + 1e4 * metrics.Residual_Stress_RMS;
metrics.Curvature = -(1 + 1e-4 * abs(metrics.Curvature) * 1000) / 1000;
end

function metrics = boundaryKernel(p)
cost = sum(([p.I_in p.I_out] - [-0.25 0.37]).^2);
metrics = objectiveMetrics(cost, cost);
end

function metrics = strongBoundaryKernel(p)
cost = 1e4 * (p.I_in + 1)^2 + (p.I_out - 0.37)^2;
metrics = objectiveMetrics(cost, cost);
end

function metrics = oneSidedKernel(p)
cost = sum(([p.I_in p.I_out] - [0.63 0.37]).^2);
metrics = objectiveMetrics(cost, cost);
metrics.Contact_Feasible = p.I_in >= 0.5 || p.I_in == 0;
end

function metrics = almostConstantKernel(p)
cost = sum(([p.I_in p.I_out] - [0.63 0.37]).^2);
metrics = objectiveMetrics(10 + 1e-14 * p.I_in, cost);
end

function metrics = almostZeroKernel(p)
cost = sum(([p.I_in p.I_out] - [0.63 0.37]).^2);
metrics = objectiveMetrics(1e-14 * (1 + p.I_in), cost);
end

function metrics = gridOnlyKernel(p)
metrics = quadraticKernel(p);
if abs(2 * p.I_in - round(2 * p.I_in)) > 1e-12
    error('Leveler:DifferenceFailure', 'Campione perturbato volutamente non valido.');
elseif abs(2 * p.I_out - round(2 * p.I_out)) > 1e-12
    metrics.Contact_Feasible = false;
end
end

function metrics = zeroKernel(~)
metrics = objectiveMetrics(0, 0);
end

function metrics = objectiveMetrics(stress, curvature)
metrics = struct('Residual_Stress_RMS', stress, ...
    'Curvature', -curvature / 1000, 'Plastic_Work_Per_Length', 0, ...
    'Max_Total_Stress', 100, 'Converged', true);
end

function run = compromiseRun(result)
runs = result.Gradient.Runs;
equalWeight = ones(1,size(result.Objectives,2))/size(result.Objectives,2);
index = find(arrayfun(@(r) isequal(r.Weight,equalWeight), runs));
assert(numel(index)==1, 'Occorre una sola ricerca con tutti gli obiettivi a peso uguale.');
run = runs(index);
end
