function results = benchmark_optimizers(mode)
%BENCHMARK_OPTIMIZERS Confronta il fitter attuale con ricerche senza toolbox.
% benchmark_optimizers                 : partenza dal migliore della griglia
% benchmark_optimizers('corner-coilset'): gradiente da (0,0) contro griglia

if nargin == 0, mode = 'grid-start'; end
assert(strcmp(mode, 'grid-start') || strcmp(mode, 'corner-coilset'), ...
    'Modalita non riconosciuta.');

root = fileparts(mfilename('fullpath'));
loaded = load(fullfile(root, 'new_sheet.sheet'), '-mat');
S = loaded.Sheet;
assert(strcmpi(S.Mat.Model, 'Linear'), 'Il benchmark richiede un materiale lineare.');

p = struct('N', 11, 'P', 90, 'R', 80, 'I_in', 4, 'I_out', 0.5, ...
    't', S.Geo.t, 'W', S.Geo.W, 'E', S.Mat.E, 'Sy', S.Mat.Sy, ...
    'sig0', S.Mat.Sy, 'H_kin', S.Mat.H_kin, 'K0', S.Defects.K0_Geo, ...
    'ModelType', 1, 'H_iso', S.Mat.P1);
if isfield(S, 'State')
    if isfield(S.State, 'Alpha_Final'), p.Initial_Alpha = S.State.Alpha_Final; end
    if isfield(S.State, 'Eps_Pl_Final'), p.Initial_Eps_Pl = S.State.Eps_Pl_Final; end
    if isfield(S.State, 'Sigma_Res')
        p.Initial_Sigma = S.State.Sigma_Res;
        isVirginState = all(S.State.Eps_Pl_Final(:) == 0);
        if isfield(S.State, 'Alpha_Final')
            isVirginState = isVirginState && all(S.State.Alpha_Final(:) == 0);
        end
        if isVirginState && all(p.Initial_Sigma(:) == 0) && ...
                isfield(S.Defects, 'Sig_Long') && S.Defects.Sig_Long ~= 0
            p.Initial_Sigma = linspace(-1, 1, 51)' * S.Defects.Sig_Long;
        end
    end
end
if isfield(S.Mat, 'Rm'), p.Rm = S.Mat.Rm; else, p.Rm = 1.5 * p.Sy; end

if strcmp(mode, 'corner-coilset')
    p.K0 = -0.2e-3; % coil set longitudinale di -0,2 1/m
    bounds = [0 6; 0 2]; % include l'angolo richiesto (0,0)
else
    bounds = [1 6; 0 2]; % intervalli predefiniti dell'app
end
nGrid = 10;
nFit = 10;
maxCalls = 4 * nFit;
uGrid = linspace(0, 1, nGrid);
[U1, U2] = meshgrid(uGrid, uGrid);
gridValues = NaN(numel(U1), 2);
gridFail = false(numel(U1), 1);

tGrid = tic;
for k = 1:numel(U1)
    [stress, curvature, failed] = evaluatePoint([U1(k), U2(k)], p, bounds);
    gridValues(k, :) = [stress, curvature];
    gridFail(k) = failed;
end
gridSeconds = toc(tGrid);

results = struct();
results.material = 'Linear';
results.sheet = 'new_sheet.sheet';
results.mode = mode;
results.coilSet_1pm = p.K0 * 1000;
results.bounds = bounds;
results.gridCalls = numel(U1);
results.gridSeconds = gridSeconds;
results.maxLocalCalls = maxCalls;
results.failedGridPoints = nnz(gridFail);

fprintf('Materiale Linear | griglia %dx%d: %d chiamate, %.2f s, %d punti oltre Rm\n', ...
    nGrid, nGrid, numel(U1), gridSeconds, nnz(gridFail));

if strcmp(mode, 'corner-coilset')
    fprintf('Coil set iniziale: %.3f 1/m | partenza gradiente: I_in = I_out = 0 mm\n', ...
        p.K0 * 1000);
    tCorner = tic;
    [cornerStress, cornerCurvature, cornerFailed] = evaluatePoint([0 0], p, bounds);
    cornerSeconds = toc(tCorner);
    assert(~cornerFailed, 'Il punto di partenza supera Rm.');
    cornerValues = [cornerStress, cornerCurvature];
    names = {'stressRMS_MPa', 'absCurvature_1pm'};
    for objective = 1:2
        feasibleValues = gridValues(:, objective);
        feasibleValues(gridFail) = Inf;
        [gridBest, idx] = min(feasibleValues);
        assert(isfinite(gridBest), 'Nessun punto ammissibile nella griglia.');
        cornerValue = cornerValues(objective);
        [gradU, gradValue, gradCalls, gradSeconds] = projectedGradient( ...
            [0 0], cornerValue, 0.1, numel(U1), p, bounds, objective);
        item = struct();
        item.cornerValue = cornerValue;
        item.grid = makeResult([U1(idx), U2(idx)], gridBest, ...
            numel(U1), gridSeconds, bounds);
        item.gradient = makeResult(gradU, gradValue, ...
            gradCalls + 1, gradSeconds + cornerSeconds, bounds);
        verifyResult(item.grid, p, bounds, objective);
        verifyResult(item.gradient, p, bounds, objective);
        results.(names{objective}) = item;
        fprintf('%s | angolo %.8g | griglia %.8g @ [%.5g %.5g] (%d chiamate, %.2f s)\n', ...
            names{objective}, cornerValue, gridBest, item.grid.point, ...
            item.grid.calls, item.grid.seconds);
        fprintf('  gradiente %.8g @ [%.5g %.5g] (%d chiamate, %.2f s)\n', ...
            gradValue, item.gradient.point, item.gradient.calls, item.gradient.seconds);
    end
    return;
end

names = {'stressRMS_MPa', 'absCurvature_1pm'};
for objective = 1:2
    [gridBest, idx] = min(gridValues(:, objective));
    start = [U1(idx), U2(idx)];
    initialStep = 0.1; % 1/10 dell'intervallo, come nel fitter attuale

    [oldU, oldValue, oldCalls, oldSeconds] = currentFitter( ...
        start, gridBest, initialStep, nFit, maxCalls, p, bounds, objective);
    [newU, newValue, newCalls, newSeconds] = boundedPatternSearch( ...
        start, gridBest, initialStep, oldCalls, p, bounds, objective);
    [gradU, gradValue, gradCalls, gradSeconds] = projectedGradient( ...
        start, gridBest, initialStep, oldCalls, p, bounds, objective);

    item = struct();
    item.gridValue = gridBest;
    item.gridPoint = toPhysical(start, bounds);
    item.current = makeResult(oldU, oldValue, oldCalls, oldSeconds, bounds);
    item.pattern = makeResult(newU, newValue, newCalls, newSeconds, bounds);
    item.gradient = makeResult(gradU, gradValue, gradCalls, gradSeconds, bounds);
    % Verifica indipendente dei risultati; queste chiamate non entrano nel budget.
    verifyResult(item.current, p, bounds, objective);
    verifyResult(item.pattern, p, bounds, objective);
    verifyResult(item.gradient, p, bounds, objective);
    results.(names{objective}) = item;

    fprintf('%s | griglia %.8g | attuale %.8g (%d chiamate, %.2f s) | pattern %.8g (%d chiamate, %.2f s)\n', ...
        names{objective}, gridBest, oldValue, oldCalls, oldSeconds, ...
        newValue, newCalls, newSeconds);
    fprintf('  attuale [I_in I_out] = [%.5g %.5g] | pattern = [%.5g %.5g] mm\n', ...
        item.current.point, item.pattern.point);
    fprintf('  gradiente %.8g (%d chiamate, %.2f s) | [I_in I_out] = [%.5g %.5g] mm\n', ...
        gradValue, gradCalls, gradSeconds, item.gradient.point);
end
end

function result = makeResult(u, value, calls, seconds, bounds)
result = struct('value', value, 'point', toPhysical(u, bounds), ...
    'calls', calls, 'seconds', seconds);
end

function verifyResult(result, p, bounds, objective)
u = (result.point - bounds(:, 1)') ./ (bounds(:, 2) - bounds(:, 1))';
[value, failed] = objectiveAt(u, p, bounds, objective);
assert(~failed && abs(value - result.value) < 1e-8 * max(1, result.value), ...
    'Risultato del benchmark non riproducibile.');
end

function physical = toPhysical(u, bounds)
physical = bounds(:, 1)' + u .* (bounds(:, 2) - bounds(:, 1))';
end

function [stress, curvature, failed] = evaluatePoint(u, p, bounds)
physical = toPhysical(u, bounds);
p.I_in = physical(1);
p.I_out = physical(2);
[M, ~] = Leveler_Kernel_CIM(p);
stress = M.Residual_Stress_Surface;
curvature = abs(M.Curvature) * 1000; % da 1/mm a 1/m
failed = M.Max_Total_Stress > p.Rm;
end

function [value, failed] = objectiveAt(u, p, bounds, objective)
[stress, curvature, failed] = evaluatePoint(u, p, bounds);
if objective == 1, value = stress; else, value = curvature; end
end

function [best, bestValue, calls, seconds] = currentFitter( ...
    start, startValue, step, nFit, maxCalls, p, bounds, objective)
best = start;
bestValue = startValue;
calls = 0;
t = tic;
for iter = 1:nFit
    improved = false;
    neighbours = [best + [step 0]; best + [-step 0]; ...
                  best + [0 step]; best + [0 -step]];
    for j = 1:4
        u = neighbours(j, :);
        if any(u < 0) || any(u > 1), continue; end
        if calls >= maxCalls, break; end
        [value, failed] = objectiveAt(u, p, bounds, objective);
        calls = calls + 1;
        if failed, continue; end
        if value < bestValue
            best = u;
            bestValue = value;
            improved = true;
        end
    end
    if ~improved, step = step / 2; end
    if calls >= maxCalls || (iter > 2 && step < 1e-4), break; end
end
seconds = toc(t);
end

function [best, bestValue, calls, seconds] = boundedPatternSearch( ...
    start, startValue, step, maxCalls, p, bounds, objective)
best = start;
bestValue = startValue;
calls = 0;
directions = [1 0; -1 0; 0 1; 0 -1; 1 1; 1 -1; -1 1; -1 -1];
t = tic;
while calls < maxCalls && step >= 1e-4
    candidate = best;
    candidateValue = bestValue;
    for j = 1:size(directions, 1)
        u = best + step * directions(j, :);
        if any(u < 0) || any(u > 1), continue; end
        if calls >= maxCalls, break; end
        [value, failed] = objectiveAt(u, p, bounds, objective);
        calls = calls + 1;
        if ~failed && value < candidateValue
            candidate = u;
            candidateValue = value;
        end
    end
    if candidateValue < bestValue
        best = candidate;
        bestValue = candidateValue;
        step = min(1.2 * step, 0.25);
    else
        step = step / 2;
    end
end
seconds = toc(t);
end

function [best, bestValue, calls, seconds] = projectedGradient( ...
    start, startValue, step, maxCalls, p, bounds, objective)
% Differenze finite centrate, proiezione sui limiti e ricerca del passo.
best = start;
bestValue = startValue;
calls = 0;
h = 0.01; % 1% dell'intervallo di ciascun intermesh
t = tic;
while calls < maxCalls && step >= 1e-4
    gradient = zeros(1, 2);
    for dimension = 1:2
        plus = best;
        minus = best;
        plus(dimension) = min(1, best(dimension) + h);
        minus(dimension) = max(0, best(dimension) - h);
        plusValue = bestValue;
        minusValue = bestValue;
        plusFailed = false;
        minusFailed = false;
        if plus(dimension) > best(dimension) && calls < maxCalls
            [plusValue, plusFailed] = objectiveAt(plus, p, bounds, objective);
            calls = calls + 1;
        end
        if minus(dimension) < best(dimension) && calls < maxCalls
            [minusValue, minusFailed] = objectiveAt(minus, p, bounds, objective);
            calls = calls + 1;
        end
        if plusFailed && minusFailed
            gradient(dimension) = 0;
        elseif plusFailed || plus(dimension) == best(dimension)
            gradient(dimension) = (smoothValue(bestValue, objective, startValue) ...
                - smoothValue(minusValue, objective, startValue)) ...
                / (best(dimension) - minus(dimension));
        elseif minusFailed || minus(dimension) == best(dimension)
            gradient(dimension) = (smoothValue(plusValue, objective, startValue) ...
                - smoothValue(bestValue, objective, startValue)) ...
                / (plus(dimension) - best(dimension));
        else
            gradient(dimension) = (smoothValue(plusValue, objective, startValue) ...
                - smoothValue(minusValue, objective, startValue)) ...
                / (plus(dimension) - minus(dimension));
        end
    end
    direction = -gradient;
    direction(best <= 0 & direction < 0) = 0;
    direction(best >= 1 & direction > 0) = 0;
    magnitude = norm(direction);
    if magnitude < 1e-12 || calls >= maxCalls, break; end
    direction = direction / magnitude;

    improved = false;
    for trial = 1:6
        if calls >= maxCalls, break; end
        candidate = min(1, max(0, best + step * direction));
        if all(candidate == best), break; end
        [value, failed] = objectiveAt(candidate, p, bounds, objective);
        calls = calls + 1;
        if ~failed && value < bestValue
            best = candidate;
            bestValue = value;
            improved = true;
            break;
        end
        step = step / 2;
    end
    if improved, step = min(1.2 * step, 0.25); end
end
seconds = toc(t);
end

function value = smoothValue(raw, objective, startValue)
value = raw / max(startValue, 1e-12);
if objective == 2, value = value^2; end
end
