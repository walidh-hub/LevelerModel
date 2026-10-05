function result = emptyIntermeshResult(base, bounds, options)
%EMPTYINTERMESHRESULT Schema dei risultati prima della prima valutazione.
% Non esegue il kernel e non richiama callback. Lo stesso schema viene usato
% dall'ottimizzatore per pubblicare i risultati progressivi e quello finale.
% La griglia esiste gia', ma le celle non valutate hanno S/C=NaN e Fail=true.

if nargin < 1 || isempty(base), base = struct(); end
if nargin < 2 || isempty(bounds), bounds = [-6 6; -2 2]; end
if nargin < 3 || isempty(options), options = struct(); end
validateattributes(base, {'struct'}, {'scalar'}, mfilename, 'base');
validateattributes(bounds, {'numeric'}, {'real', 'finite', 'size', [2 2]}, ...
    mfilename, 'bounds');
if any(bounds(:, 1) >= bounds(:, 2))
    error('Leveler:InvalidBounds', 'Ogni limite minimo deve essere inferiore al massimo.');
end
validateattributes(options, {'struct'}, {'scalar'}, mfilename, 'options');
gridSize = option(options, 'GridSize', 10);
if isscalar(gridSize), gridSize = [gridSize gridSize]; end
validateattributes(gridSize, {'numeric'}, ...
    {'real', 'finite', 'integer', 'vector', 'numel', 2, '>=', 2}, ...
    mfilename, 'options.GridSize');
gridSize = double(gridSize(:)');

% Si conservano solo le impostazioni riproducibili, senza handle alle UI.
savedOptions = struct('GridSize', gridSize, ...
    'RefinementRounds', option(options, 'RefinementRounds', 2), ...
    'MaxEvaluations', option(options, 'MaxEvaluations', 300), ...
    'GradientEnabled', option(options, 'GradientEnabled', false), ...
    'GradientMaxIterations', option(options, 'GradientMaxIterations', 30), ...
    'GradientTolerance', option(options, 'GradientTolerance', 1e-6), ...
    'GradientInitialStep', option(options, 'GradientInitialStep', 0.1), ...
    'GradientStepTolerance', option(options, 'GradientStepTolerance', 1e-4), ...
    'GradientDifferenceStep', option(options, 'GradientDifferenceStep', 1e-3));
savedOptions.GradientEnabled = logical(savedOptions.GradientEnabled);
[X, Y] = meshgrid(linspace(bounds(1, 1), bounds(1, 2), gridSize(1)), ...
    linspace(bounds(2, 1), bounds(2, 2), gridSize(2)));

result = struct();
result.X = X;
result.Y = Y;
result.S = nan(size(X));
result.C = nan(size(X));
result.Fail = true(size(X));
result.Base = base;
result.Bounds = bounds;
result.FieldX = 'I_in';
result.FieldY = 'I_out';
result.Points = zeros(0, 2);
result.Objectives = zeros(0, 2);
result.SignedCurvature = zeros(0, 1);
result.PeakStress = zeros(0, 1);
result.Feasible = false(0, 1);
result.ParetoIndices = zeros(0, 1);
result.Status = cell(0, 1);
result.Messages = cell(0, 1);
result.Cancelled = false;
result.EvaluationCount = 0;
result.GridEvaluationCount = 0;
result.ElapsedSeconds = 0;
result.StopReason = 'waiting';
result.Options = savedOptions;
result.Gradient = struct('Enabled', savedOptions.GradientEnabled, ...
    'EvaluationCount', 0, 'ObjectiveOffset', [0 0], 'ObjectiveScale', [1 1], ...
    'Runs', struct('Weight', {}, 'StartIndex', {}, 'FinalIndex', {}, ...
        'Iterations', {}, 'StopReason', {}, 'InitialCost', {}, ...
        'FinalCost', {}, 'FinalStep', {}, 'EvaluationCount', {}));
result.ObjectiveNames = {'Tensione residua RMS', '|Curvatura finale|'};
result.ObjectiveUnits = {'MPa', '1/m'};
result.Method = 'Griglia e affinamento locale; frontiera approssimata sui punti valutati';
if savedOptions.GradientEnabled
    result.Method = 'Griglia, gradiente proiettato e giri Pareto opzionali; frontiera campionata';
end
result.IsPartial = true;
result.Phase = 'waiting';
end

function value = option(options, name, default)
if isfield(options, name)
    value = options.(name);
else
    value = default;
end
end
