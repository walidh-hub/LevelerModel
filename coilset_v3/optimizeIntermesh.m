function result = optimizeIntermesh(base, bounds, options)
%OPTIMIZEINTERMESH Ricerca deterministica dei compromessi fra tre obiettivi.
% result = optimizeIntermesh(base, [inMin inMax; outMin outMax], options)
%
% Variabili: I_in e I_out [mm]. Obiettivi da minimizzare: tensione residua
% RMS [MPa], valore assoluto della curvatura finale [1/m] e lavoro plastico
% per lunghezza [J/m]. Quest'ultimo mantiene il segno restituito dal kernel.
% Prima la griglia, poi il gradiente opzionale, infine gli eventuali giri
% attorno ai punti non dominati. Non servono toolbox di ottimizzazione.
% La frontiera e' approssimata sui punti valutati: non certifica un ottimo
% globale. I limiti mostrati nell'esploratore filtrano questi punti senza
% richiedere nuove simulazioni.
%
% options.GridSize          10 oppure [numeroIngresso numeroUscita]
% options.RefinementRounds  2
% options.MaxEvaluations    300 (deve contenere tutta la griglia)
% options.ObjectiveCount    3; 2 esplicito conserva il problema precedente
% options.GradientEnabled          false: una discesa per obiettivo e una
%                                 con tutti gli obiettivi a peso uguale
% options.GradientMaxIterations    30 per discesa
% options.GradientTolerance        1e-6: minimo miglioramento normalizzato
% options.GradientInitialStep      0.1: frazione dell'intervallo IN/OUT
% options.GradientStepTolerance    1e-4: minimo passo, stessa frazione
% options.GradientDifferenceStep   1e-3: perturbazione per le derivate
% options.ProgressFcn      @(state) true per proseguire, false per annullare
% options.KernelFcn         @Leveler_Kernel; sostituibile nei test
% options.PointStartFcn     @(index,p,phase) chiamata prima del kernel
% options.PointEndFcn       @(index,p,status,message,metrics) dopo il kernel
% options.EventFcn          @(event) eventi delle fasi e del gradiente
% options.SnapshotFcn       @(result) risultati completi dei punti gia' calcolati
%                          (iniziale vuoto, ogni nuova valutazione, finale)
%
% X,Y,S,C,E,Fail descrivono solo la griglia iniziale. C mantiene il segno
% e l'unita' 1/mm del kernel; E il lavoro firmato [J/m], NaN nel problema
% a due obiettivi. Points e Objectives conservano anche tutti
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
gradientSettings = gradientOptions(options);
progressFcn = option(options, 'ProgressFcn', []);
kernelFcn = option(options, 'KernelFcn', @Leveler_Kernel);
pointStartFcn = option(options, 'PointStartFcn', []);
pointEndFcn = option(options, 'PointEndFcn', []);
eventFcn = option(options, 'EventFcn', []);
snapshotFcn = option(options, 'SnapshotFcn', []);
if ~isempty(progressFcn) && ~isa(progressFcn, 'function_handle')
    error('Leveler:InvalidCallback', 'ProgressFcn deve essere una funzione.');
end
if ~isa(kernelFcn, 'function_handle')
    error('Leveler:InvalidKernel', 'KernelFcn deve essere una funzione.');
end
if ~isempty(snapshotFcn) && ~isa(snapshotFcn, 'function_handle')
    error('Leveler:InvalidCallback', 'SnapshotFcn deve essere una funzione.');
end
for callback = {pointStartFcn,pointEndFcn,eventFcn}
    if ~isempty(callback{1}) && ~isa(callback{1},'function_handle')
        error('Leveler:InvalidCallback','Le callback del log devono essere funzioni.');
    end
end

lower = double(bounds(:, 1)');
span = double((bounds(:, 2) - bounds(:, 1))');
savedOptions = struct('GridSize', gridSize, 'RefinementRounds', rounds, ...
    'MaxEvaluations', maxCalls, 'ObjectiveCount',option(options,'ObjectiveCount',3));
names = fieldnames(gradientSettings);
for k = 1:numel(names)
    savedOptions.(names{k}) = gradientSettings.(names{k});
end
resultTemplate = emptyIntermeshResult(base, bounds, savedOptions);
objectiveCount = resultTemplate.Options.ObjectiveCount;
% Pesi normalizzati, indipendenti dalle due coordinate di intermesh.
weights = [eye(objectiveCount);ones(1,objectiveCount)/objectiveCount];
X = resultTemplate.X;
Y = resultTemplate.Y;
S = resultTemplate.S;
C = resultTemplate.C;
E = resultTemplate.E;
Fail = resultTemplate.Fail;
points = nan(maxCalls, 2);
normalizedPoints = nan(maxCalls, 2);
objectives = nan(maxCalls, objectiveCount);
signedCurvature = nan(maxCalls, 1);
peakStress = nan(maxCalls, 1);
feasible = false(maxCalls, 1);
status = repmat({''}, maxCalls, 1);
messages = repmat({''}, maxCalls, 1);
count = 0;
completedCount = 0;
gridCount = 0;
roundNumber = 0;
gradientRun = 0;
gradientIteration = 0;
gradientLimit = 0;
cancelled = false;
startTime = tic;
currentPhase = 'grid';
gradient = resultTemplate.Gradient;
gradientStart = [];

try
emitEvent(struct('Type','phase_start','Phase','grid'));
publishSnapshot('running', true, currentPhase);
reportProgress('grid');
for k = 1:numel(X)
    if cancelled, break; end
    evaluate([X(k), Y(k)]);
    S(k) = objectives(count, 1);
    C(k) = signedCurvature(count);
    if objectiveCount == 3, E(k) = objectives(count,3); end
    Fail(k) = ~feasible(count);
    gridCount = gridCount + 1;
    publishSnapshot('running', true, currentPhase);
    reportProgress('grid');
end
emitEvent(struct('Type','phase_end','Phase','grid','EvaluationCount',count));

%% Gradiente semplice: costi scalari con scale fisse dalla griglia.
% Le valutazioni delle derivate e della ricerca del passo entrano nel Pareto
% e nel budget esattamente come le altre simulazioni. Non c'e' un fallback
% a tentativi: se la discesa si blocca viene registrato il motivo di arresto.
gradientStart = count;
if gradientSettings.GradientEnabled && ~cancelled && any(feasible(1:count))
    currentPhase = 'gradient';
    emitEvent(struct('Type','phase_start','Phase','gradient'));
    gridValues = objectives(feasible(1:count),:);
    offset = min(gridValues,[],1);
    scale = max(gridValues,[],1)-offset;
    magnitude = max(1,max(abs(gridValues),[],1));
    constant = scale <= 1e-12*magnitude;
    % Non amplificare a peso unitario il rumore di un obiettivo quasi nullo.
    scale(constant) = magnitude(constant);
    gradient.ObjectiveOffset = offset;
    gradient.ObjectiveScale = scale;
    for gradientRun = 1:size(weights,1)
        if cancelled || count>=maxCalls, break; end
        gradientIteration = 0;
        reportProgress('gradient');
        if cancelled, break; end
        candidates = find(feasible(1:count));
        costs = ((objectives(candidates,:)-offset)./scale)*weights(gradientRun,:)';
        [~,best] = min(costs);
        seed = candidates(best);
        % Ciascuna discesa riceve una quota del budget residuo; le chiamate
        % non usate rimangono disponibili alle ricerche successive.
        gradientLimit = count+ceil((maxCalls-count)/(size(weights,1)-gradientRun+1));
        runStart = count;
        run = refineIntermeshGradient(seed,normalizedPoints(seed,:), ...
            objectives(seed,:),weights(gradientRun,:),offset,scale, ...
            gradientSettings,@evaluateGradient,@emitEvent);
        run.EvaluationCount = count-runStart;
        gradient.Runs(end+1,1) = run;
        emitEvent(struct('Type','gradient_stop','Phase','gradient', ...
            'GradientRun',gradientRun,'StopReason',run.StopReason, ...
            'FinalIndex',run.FinalIndex,'Iterations',run.Iterations));
    end
    emitEvent(struct('Type','phase_end','Phase','gradient', ...
        'EvaluationCount',count-gradientStart));
end
gradient.EvaluationCount = count-gradientStart;

% Passo espresso nella frazione dell'intervallo: ingresso e uscita hanno
% cosi' lo stesso peso anche quando i loro intervalli fisici sono diversi.
directions = [1 0; -1 0; 0 1; 0 -1; 1 1; 1 -1; -1 1; -1 -1];
for roundNumber = 1:rounds
    if cancelled || count >= maxCalls, break; end
    currentPhase = 'refinement';
    emitEvent(struct('Type','phase_start','Phase','refinement', ...
        'Round',roundNumber));
    front = find(paretoMask(objectives(1:count, :), feasible(1:count)));
    if isempty(front), break; end
    [~, order] = sortrows(objectives(front, :), 1:objectiveCount);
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
            publishSnapshot('running', true, currentPhase);
            reportProgress('refinement');
        end
        if cancelled || count >= maxCalls || count - roundStart >= roundBudget
            break;
        end
    end
    emitEvent(struct('Type','phase_end','Phase','refinement', ...
        'Round',roundNumber,'EvaluationCount',count-roundStart));
end

front = find(paretoMask(objectives(1:count, :), feasible(1:count)));
if ~isempty(front)
    [~, order] = sortrows(objectives(front, :), 1:objectiveCount);
    front = front(order);
end
if cancelled
    stopReason = 'cancelled';
elseif ~any(feasible(1:count))
    stopReason = 'no_feasible_points';
elseif count >= maxCalls && (rounds > 0 || gradientSettings.GradientEnabled)
    stopReason = 'budget';
else
    stopReason = 'completed';
end
result = makeSnapshot(stopReason, false, 'finished');
emitEvent(struct('Type','optimization_end','StopReason',stopReason, ...
    'EvaluationCount',count,'ParetoCount',numel(front)));
if ~isempty(snapshotFcn), snapshotFcn(result); end
catch exception
    % Non pubblicare il punto interrotto prima della conclusione del kernel
    % o del suo log. Un errore dell'interfaccia continua a essere propagato.
    count = completedCount;
    try
        publishSnapshot('error', false, 'error');
    catch
        % Un secondo errore della callback non deve nascondere il primo.
    end
    rethrow(exception);
end

    function [index,values,valid,reason] = evaluateGradient(u,iteration)
        % Cache comune a tutte le discese e ai successivi giri Pareto.
        % L'indice zero indica soltanto un arresto prima della simulazione.
        index = 0; values = nan(1,objectiveCount); valid = false; reason = '';
        gradientIteration = iteration;
        if cancelled, reason = 'cancelled'; return; end
        cached = find(all(abs(normalizedPoints(1:count,:)-u)<=1e-12,2),1);
        if isempty(cached)
            if count>=gradientLimit || count>=maxCalls
                reason = 'budget';
                return;
            end
            evaluate(lower+u.*span);
            index = count;
            publishSnapshot('running', true, currentPhase);
        else
            index = cached;
        end
        values = objectives(index,:);
        valid = feasible(index);
        reportProgress('gradient');
        if cancelled, reason = 'cancelled'; end
    end

    function evaluate(point)
        % Anche un errore del kernel viene archiviato, senza interrompere
        % le altre simulazioni. Gli errori dell'interfaccia restano visibili.
        count = count + 1;
        points(count, :) = point;
        normalizedPoints(count, :) = (point - lower) ./ span;
        p = base;
        p.I_in = point(1);
        p.I_out = point(2);
        metrics = struct();
        if ~isempty(pointStartFcn), pointStartFcn(count,p,currentPhase); end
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
            objectiveValues = [residual, curvatureObjective];
            if objectiveCount == 3
                % L'energia assente e' un errore di contratto, mai uno zero
                % inventato. Un valore firmato finito resta ammissibile.
                objectiveValues(3) = metric(metrics,'Plastic_Work_Per_Length');
            end
            objectives(count, :) = objectiveValues;
            signedCurvature(count) = curvature;
            peakStress(count) = peak;
            if ~all(isfinite([objectiveValues curvature peak converged kernelFeasible contactFeasible]))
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
            if startsWith(exception.identifier,'Leveler:Log')
                rethrow(exception);
            end
            feasible(count) = false;
            if strcmp(exception.identifier, 'Leveler:InvalidMetrics')
                status{count} = 'invalid_metrics';
            else
                status{count} = 'kernel_error';
            end
            messages{count} = exception.message;
        end
        if ~isempty(pointEndFcn)
            pointEndFcn(count,p,status{count},messages{count},metrics);
        end
        completedCount = count;
    end

    function snapshot = makeSnapshot(reason, partial, phase)
        % Copia solo dati gia' disponibili: nessun calcolo fisico aggiuntivo.
        snapshot = resultTemplate;
        snapshot.S = S;
        snapshot.C = C;
        snapshot.E = E;
        snapshot.Fail = Fail;
        snapshot.Points = points(1:count, :);
        snapshot.Objectives = objectives(1:count, :);
        snapshot.SignedCurvature = signedCurvature(1:count);
        snapshot.PeakStress = peakStress(1:count);
        snapshot.Feasible = feasible(1:count);
        currentFront = find(paretoMask(snapshot.Objectives, snapshot.Feasible));
        if ~isempty(currentFront)
            [~, currentOrder] = sortrows(snapshot.Objectives(currentFront, :), 1:objectiveCount);
            currentFront = currentFront(currentOrder);
        end
        snapshot.ParetoIndices = currentFront;
        snapshot.Status = status(1:count);
        snapshot.Messages = messages(1:count);
        snapshot.Cancelled = cancelled;
        snapshot.EvaluationCount = count;
        snapshot.GridEvaluationCount = gridCount;
        snapshot.ElapsedSeconds = toc(startTime);
        snapshot.StopReason = reason;
        snapshot.Gradient = gradient;
        if strcmp(currentPhase, 'gradient') && ~isempty(gradientStart)
            snapshot.Gradient.EvaluationCount = count - gradientStart;
        end
        snapshot.IsPartial = partial;
        snapshot.Phase = phase;
    end

    function publishSnapshot(reason, partial, phase)
        if ~isempty(snapshotFcn)
            snapshotFcn(makeSnapshot(reason, partial, phase));
        end
    end

    function emitEvent(event)
        if ~isempty(eventFcn), eventFcn(event); end
    end

    function reportProgress(phase)
        if isempty(progressFcn), return; end
        state = struct('Phase', phase, 'EvaluationCount', count, ...
            'MaxEvaluations', maxCalls, 'GridEvaluationCount', gridCount, ...
            'GridTotal', numel(X), 'RefinementRound', roundNumber, ...
            'GradientRun',gradientRun,'GradientRuns',size(weights,1), ...
            'GradientIteration',gradientIteration, ...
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

function settings = gradientOptions(options)
% Tutte le soglie sono esplicite e salvate nella sessione con i risultati.
enabled = option(options,'GradientEnabled',false);
validateattributes(enabled,{'logical','numeric'}, {'scalar','real','finite'});
if ~ismember(enabled,[0 1])
    error('Leveler:InvalidGradientOptions','GradientEnabled deve essere true oppure false.');
end
settings = struct('GradientEnabled',logical(enabled), ...
    'GradientMaxIterations',option(options,'GradientMaxIterations',30), ...
    'GradientTolerance',option(options,'GradientTolerance',1e-6), ...
    'GradientInitialStep',option(options,'GradientInitialStep',0.1), ...
    'GradientStepTolerance',option(options,'GradientStepTolerance',1e-4), ...
    'GradientDifferenceStep',option(options,'GradientDifferenceStep',1e-3));
validateattributes(settings.GradientMaxIterations,{'numeric'}, ...
    {'scalar','real','finite','integer','positive'});
validateattributes(settings.GradientTolerance,{'numeric'}, ...
    {'scalar','real','finite','positive'});
validateattributes(settings.GradientInitialStep,{'numeric'}, ...
    {'scalar','real','finite','>=',1e-8,'<=',1});
validateattributes(settings.GradientStepTolerance,{'numeric'}, ...
    {'scalar','real','finite','>=',1e-8,'<=',1});
if settings.GradientEnabled && settings.GradientStepTolerance>settings.GradientInitialStep
    error('Leveler:InvalidGradientOptions', ...
        'Il passo minimo del gradiente non puo superare il passo iniziale.');
end
validateattributes(settings.GradientDifferenceStep,{'numeric'}, ...
    {'scalar','real','finite','>=',1e-8,'<=',0.1});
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
