function result = optimizeIntermesh(base, bounds, options)
%OPTIMIZEINTERMESH Ricerca deterministica dei compromessi fra due obiettivi.
% result = optimizeIntermesh(base, [inMin inMax; outMin outMax], options)
%
% Variabili: I_in e I_out [mm]. Obiettivi: tensione residua RMS [MPa] e
% valore assoluto della curvatura finale [1/m], entrambi da minimizzare.
% Prima viene calcolata la griglia delle mappe, poi si aggiungono punti
% attorno ai punti non dominati. Non servono toolbox di ottimizzazione.
% La frontiera e' approssimata sui punti valutati: non certifica un ottimo
% globale. I limiti mostrati nell'esploratore filtrano questi punti senza
% richiedere nuove simulazioni.
%
% options.GridSize          10 oppure [numeroIngresso numeroUscita]
% options.RefinementRounds  2
% options.MaxEvaluations    300 (deve contenere tutta la griglia)
% options.ProgressFcn      @(state) true per proseguire, false per annullare
% options.KernelFcn         @Leveler_Kernel; sostituibile nei test
%
% X,Y,S,C,Fail descrivono solo la griglia iniziale. C mantiene il segno
% e l'unita' 1/mm del kernel. Points e Objectives conservano anche tutti
% i punti di affinamento; Status spiega perche' un punto e' stato escluso.

if nargin < 3, options = struct(); end
validateattributes(base, {'struct'}, {'scalar'}, mfilename, 'base');
validateattributes(bounds, {'numeric'}, {'real', 'finite', 'size', [2 2]}, ...
    mfilename, 'bounds');
if any(bounds(:, 1) >= bounds(:, 2))
    error('Leveler:InvalidBounds', 'Ogni limite minimo deve essere inferiore al massimo.');
end
if ~isfield(base, 'Rm')
    error('Leveler:MissingParameter', 'Manca la resistenza a rottura Rm.');
end
validateattributes(base.Rm, {'numeric'}, {'real', 'finite', 'scalar', 'positive'}, ...
    mfilename, 'base.Rm');
validateattributes(options, {'struct'}, {'scalar'}, mfilename, 'options');
gridSize = option(options, 'GridSize', 10);
if isscalar(gridSize), gridSize = [gridSize gridSize]; end
validateattributes(gridSize, {'numeric'}, ...
    {'real', 'finite', 'integer', 'vector', 'numel', 2, '>=', 2}, ...
    mfilename, 'options.GridSize');
gridSize = double(gridSize(:)');
rounds = option(options, 'RefinementRounds', 2);
validateattributes(rounds, {'numeric'}, ...
    {'real', 'finite', 'scalar', 'integer', 'nonnegative'}, ...
    mfilename, 'options.RefinementRounds');
maxCalls = option(options, 'MaxEvaluations', 300);
validateattributes(maxCalls, {'numeric'}, ...
    {'real', 'finite', 'scalar', 'integer', 'positive'}, ...
    mfilename, 'options.MaxEvaluations');
if maxCalls < prod(gridSize)
    error('Leveler:InsufficientBudget', ...
        'MaxEvaluations deve essere almeno %d per completare la griglia.', prod(gridSize));
end
progressFcn = option(options, 'ProgressFcn', []);
kernelFcn = option(options, 'KernelFcn', @Leveler_Kernel);
if ~isempty(progressFcn) && ~isa(progressFcn, 'function_handle')
    error('Leveler:InvalidCallback', 'ProgressFcn deve essere una funzione.');
end
if ~isa(kernelFcn, 'function_handle')
    error('Leveler:InvalidKernel', 'KernelFcn deve essere una funzione.');
end

lower = double(bounds(:, 1)');
span = double((bounds(:, 2) - bounds(:, 1))');
[X, Y] = meshgrid(linspace(bounds(1, 1), bounds(1, 2), gridSize(1)), ...
    linspace(bounds(2, 1), bounds(2, 2), gridSize(2)));
S = nan(size(X));
C = nan(size(X));
Fail = true(size(X));
points = nan(maxCalls, 2);
normalizedPoints = nan(maxCalls, 2);
objectives = nan(maxCalls, 2);
signedCurvature = nan(maxCalls, 1);
peakStress = nan(maxCalls, 1);
feasible = false(maxCalls, 1);
status = repmat({''}, maxCalls, 1);
messages = repmat({''}, maxCalls, 1);
count = 0;
gridCount = 0;
roundNumber = 0;
cancelled = false;
startTime = tic;

reportProgress('grid');
for k = 1:numel(X)
    if cancelled, break; end
    evaluate([X(k), Y(k)]);
    S(k) = objectives(count, 1);
    C(k) = signedCurvature(count);
    Fail(k) = ~feasible(count);
    gridCount = gridCount + 1;
    reportProgress('grid');
end

% Passo espresso nella frazione dell'intervallo: ingresso e uscita hanno
% cosi' lo stesso peso anche quando i loro intervalli fisici sono diversi.
directions = [1 0; -1 0; 0 1; 0 -1; 1 1; 1 -1; -1 1; -1 -1];
for roundNumber = 1:rounds
    if cancelled || count >= maxCalls, break; end
    front = find(paretoMask(objectives(1:count, :), feasible(1:count)));
    if isempty(front), break; end
    [~, order] = sortrows(objectives(front, :), [1 2]);
    front = front(order);
    front = front(spreadOrder(numel(front)));
    centers = normalizedPoints(front, :);
    step = 1 ./ (gridSize - 1) / 2^roundNumber;
    % Una quota del budget resta ai giri successivi, che usano passi minori.
    roundBudget = ceil((maxCalls - count) / (rounds - roundNumber + 1));
    roundStart = count;
    for direction = 1:size(directions, 1)
        for center = 1:size(centers, 1)
            if cancelled || count >= maxCalls || count - roundStart >= roundBudget
                break;
            end
            u = min(1, max(0, centers(center, :) + directions(direction, :) .* step));
            % Proiezione sul dominio; punti gia' visitati non consumano budget.
            if any(all(abs(normalizedPoints(1:count, :) - u) <= 1e-12, 2))
                continue;
            end
            evaluate(lower + u .* span);
            reportProgress('refinement');
        end
        if cancelled || count >= maxCalls || count - roundStart >= roundBudget
            break;
        end
    end
end

front = find(paretoMask(objectives(1:count, :), feasible(1:count)));
if ~isempty(front)
    [~, order] = sortrows(objectives(front, :), [1 2]);
    front = front(order);
end
if cancelled
    stopReason = 'cancelled';
elseif ~any(feasible(1:count))
    stopReason = 'no_feasible_points';
elseif count >= maxCalls && rounds > 0
    stopReason = 'budget';
else
    stopReason = 'completed';
end
result = struct();
result.X = X;
result.Y = Y;
result.S = S;
result.C = C;
result.Fail = Fail;
result.Base = base;
result.Bounds = bounds;
result.FieldX = 'I_in';
result.FieldY = 'I_out';
result.Points = points(1:count, :);
result.Objectives = objectives(1:count, :);
result.SignedCurvature = signedCurvature(1:count);
result.PeakStress = peakStress(1:count);
result.Feasible = feasible(1:count);
result.ParetoIndices = front;
result.Status = status(1:count);
result.Messages = messages(1:count);
result.Cancelled = cancelled;
result.EvaluationCount = count;
result.GridEvaluationCount = gridCount;
result.ElapsedSeconds = toc(startTime);
result.StopReason = stopReason;
result.Options = struct('GridSize', gridSize, 'RefinementRounds', rounds, ...
    'MaxEvaluations', maxCalls);
result.ObjectiveNames = {'Tensione residua RMS', '|Curvatura finale|'};
result.ObjectiveUnits = {'MPa', '1/m'};
result.Method = 'Griglia e affinamento locale; frontiera approssimata sui punti valutati';

    function evaluate(point)
        % Anche un errore del kernel viene archiviato, senza interrompere
        % le altre simulazioni. Gli errori dell'interfaccia restano visibili.
        count = count + 1;
        points(count, :) = point;
        normalizedPoints(count, :) = (point - lower) ./ span;
        p = base;
        p.I_in = point(1);
        p.I_out = point(2);
        try
            metrics = kernelFcn(p);
            if ~isstruct(metrics) || ~isscalar(metrics)
                error('Leveler:InvalidMetrics', 'Il kernel deve restituire una struttura Metrics.');
            end
            if isfield(metrics, 'Residual_Stress_RMS')
                residual = metric(metrics, 'Residual_Stress_RMS');
            else
                residual = metric(metrics, 'Residual_Stress_Surface');
            end
            curvature = metric(metrics, 'Curvature');
            peak = metric(metrics, 'Max_Total_Stress');
            converged = metric(metrics, 'Converged');
            % Il kernel puo' completare una verifica numerica e dimostrare
            % che la traiettoria non e' fisicamente ammissibile. Convergenza
            % e limite Rm, da soli, non bastano a includerla nel Pareto.
            kernelFeasible = 1;
            contactFeasible = 1;
            if isfield(metrics,'Feasible'), kernelFeasible = metric(metrics,'Feasible'); end
            if isfield(metrics,'Contact_Feasible'), contactFeasible = metric(metrics,'Contact_Feasible'); end
            curvatureObjective = abs(curvature) * 1000;
            objectives(count, :) = [residual, curvatureObjective];
            signedCurvature(count) = curvature;
            peakStress(count) = peak;
            if ~all(isfinite([residual curvature curvatureObjective peak converged kernelFeasible contactFeasible]))
                status{count} = 'nonfinite';
            elseif residual < 0 || peak < 0 || ...
                    ~all(ismember([converged kernelFeasible contactFeasible], [0 1]))
                status{count} = 'invalid_metrics';
            elseif ~converged
                status{count} = 'not_converged';
            elseif ~contactFeasible
                status{count} = 'contact_infeasible';
            elseif peak > base.Rm
                status{count} = 'stress_limit';
            elseif ~kernelFeasible
                status{count} = 'kernel_infeasible';
            else
                status{count} = 'ok';
                feasible(count) = true;
            end
            if isfield(metrics, 'FailureReason')
                messages{count} = char(string(metrics.FailureReason));
            end
        catch exception
            feasible(count) = false;
            if strcmp(exception.identifier, 'Leveler:InvalidMetrics')
                status{count} = 'invalid_metrics';
            else
                status{count} = 'kernel_error';
            end
            messages{count} = exception.message;
        end
    end

    function reportProgress(phase)
        if isempty(progressFcn), return; end
        state = struct('Phase', phase, 'EvaluationCount', count, ...
            'MaxEvaluations', maxCalls, 'GridEvaluationCount', gridCount, ...
            'GridTotal', numel(X), 'RefinementRound', roundNumber, ...
            'ParetoCount', nnz(paretoMask(objectives(1:count, :), feasible(1:count))), ...
            'LastPoint', [], 'LastObjectives', [], 'LastStatus', '');
        if count > 0
            state.LastPoint = points(count, :);
            state.LastObjectives = objectives(count, :);
            state.LastStatus = status{count};
        end
        proceed = progressFcn(state);
        if ~(islogical(proceed) || isnumeric(proceed)) || ~isscalar(proceed) || ...
                ~isfinite(proceed) || ~ismember(proceed, [0 1])
            error('Leveler:InvalidCallbackResult', 'ProgressFcn deve restituire true oppure false.');
        end
        cancelled = ~logical(proceed);
    end
end

function value = option(options, name, default)
if isfield(options, name)
    value = options.(name);
else
    value = default;
end
end

function value = metric(metrics, name)
if ~isfield(metrics, name) || ...
        ~(isnumeric(metrics.(name)) || islogical(metrics.(name))) || ...
        ~isreal(metrics.(name)) || ~isscalar(metrics.(name))
    error('Leveler:InvalidMetrics', 'Metrica %s assente o non scalare reale.', name);
end
value = double(metrics.(name));
end

function order = spreadOrder(n)
% Visita prima gli estremi e poi i punti intermedi, per distribuire un
% budget limitato lungo tutta la frontiera senza favorire il primo obiettivo.
if n <= 2, order = 1:n; return; end
order = [1 n];
intervals = [1 n];
while ~isempty(intervals)
    range = intervals(1, :);
    intervals(1, :) = [];
    middle = floor(mean(range));
    if middle > range(1) && middle < range(2)
        order(end + 1) = middle; %#ok<AGROW>
        intervals(end + 1, :) = [range(1) middle]; %#ok<AGROW>
        intervals(end + 1, :) = [middle range(2)]; %#ok<AGROW>
    end
end
end
