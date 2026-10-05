function result = optimizeIntermesh(base, bounds, options)
%OPTIMIZEINTERMESH Ricerca deterministica dei compromessi fra due obiettivi.
% result = optimizeIntermesh(base, [inMin inMax; outMin outMax], options)
%
% Variabili: I_in e I_out [mm]. Obiettivi: tensione residua RMS [MPa] e
% valore assoluto della curvatura finale [1/m], entrambi da minimizzare.
% Prima la griglia, poi il gradiente opzionale, infine gli eventuali giri
% attorno ai punti non dominati. Non servono toolbox di ottimizzazione.
% La frontiera e' approssimata sui punti valutati: non certifica un ottimo
% globale. I limiti mostrati nell'esploratore filtrano questi punti senza
% richiedere nuove simulazioni.
%
% options.GridSize          10 oppure [numeroIngresso numeroUscita]
% options.RefinementRounds  2
% options.MaxEvaluations    300 (deve contenere tutta la griglia)
% options.GradientEnabled          false: attiva tre discese locali
% options.GradientMaxIterations    30 per discesa (RMS, curvatura, 50/50)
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
gridSize = intermesh.option(options, 'GridSize', 10);
if isscalar(gridSize), gridSize = [gridSize gridSize]; end
validateattributes(gridSize, {'numeric'}, ...
    {'real', 'finite', 'integer', 'vector', 'numel', 2, '>=', 2}, ...
    mfilename, 'options.GridSize');
gridSize = double(gridSize(:)');
rounds = intermesh.option(options, 'RefinementRounds', 2);
validateattributes(rounds, {'numeric'}, ...
    {'real', 'finite', 'scalar', 'integer', 'nonnegative'}, ...
    mfilename, 'options.RefinementRounds');
maxCalls = intermesh.option(options, 'MaxEvaluations', 300);
validateattributes(maxCalls, {'numeric'}, ...
    {'real', 'finite', 'scalar', 'integer', 'positive'}, ...
    mfilename, 'options.MaxEvaluations');
if maxCalls < prod(gridSize)
    error('Leveler:InsufficientBudget', ...
        'MaxEvaluations deve essere almeno %d per completare la griglia.', prod(gridSize));
end
gradientSettings = intermesh.gradientOptions(options);
progressFcn = intermesh.option(options, 'ProgressFcn', []);
kernelFcn = intermesh.option(options, 'KernelFcn', @Leveler_Kernel);
pointStartFcn = intermesh.option(options, 'PointStartFcn', []);
pointEndFcn = intermesh.option(options, 'PointEndFcn', []);
eventFcn = intermesh.option(options, 'EventFcn', []);
snapshotFcn = intermesh.option(options, 'SnapshotFcn', []);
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
    'MaxEvaluations', maxCalls);
names = fieldnames(gradientSettings);
for k = 1:numel(names)
    savedOptions.(names{k}) = gradientSettings.(names{k});
end
resultTemplate = emptyIntermeshResult(base, bounds, savedOptions);
X = resultTemplate.X;
Y = resultTemplate.Y;
S = resultTemplate.S;
C = resultTemplate.C;
Fail = resultTemplate.Fail;
points = nan(maxCalls, 2);
normalizedPoints = nan(maxCalls, 2);
objectives = nan(maxCalls, 2);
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
    Fail(k) = ~feasible(count);
    gridCount = gridCount + 1;
    publishSnapshot('running', true, currentPhase);
    reportProgress('grid');
end
emitEvent(struct('Type','phase_end','Phase','grid','EvaluationCount',count));

%% Gradiente semplice: tre costi scalari, con scale fisse dalla griglia.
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
    weights = [1 0;0 1;0.5 0.5];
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
    [~, order] = sortrows(objectives(front, :), [1 2]);
    front = front(order);
    front = front(intermesh.spreadOrder(numel(front)));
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
    [~, order] = sortrows(objectives(front, :), [1 2]);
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
        % Cache comune ai tre gradienti e ai successivi giri Pareto.
        % L'indice zero indica soltanto un arresto prima della simulazione.
        index = 0; values = [NaN NaN]; valid = false; reason = '';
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
        if ~isempty(pointStartFcn), pointStartFcn(count,p,currentPhase); end
        [metrics,objectives(count,:),signedCurvature(count),peakStress(count), ...
            feasible(count),status{count},messages{count}] = evaluateIntermeshPoint(p,kernelFcn);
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
        snapshot.Fail = Fail;
        snapshot.Points = points(1:count, :);
        snapshot.Objectives = objectives(1:count, :);
        snapshot.SignedCurvature = signedCurvature(1:count);
        snapshot.PeakStress = peakStress(1:count);
        snapshot.Feasible = feasible(1:count);
        currentFront = find(paretoMask(snapshot.Objectives, snapshot.Feasible));
        if ~isempty(currentFront)
            [~, currentOrder] = sortrows(snapshot.Objectives(currentFront, :), [1 2]);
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
            'GradientRun',gradientRun,'GradientRuns',3,'GradientIteration',gradientIteration, ...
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
