function run = refineIntermeshGradient(startIndex, startPoint, startValues, ...
        weight, offset, scale, settings, evaluate, eventFcn)
%REFINEINTERMESHGRADIENT Una discesa a gradiente nel quadrato [0,1]^2.
% Le coordinate sono frazioni degli intervalli IN/OUT, non millimetri.
% Il costo e' la somma pesata degli obiettivi normalizzati con offset/scale
% fissi, ricavati dalla griglia. evaluate gestisce cache, budget e annullo:
% [indice, obiettivi, ammissibile, motivoArresto] = evaluate(punto, iterazione).
% Tutti i campioni restano nell'ottimizzatore, anche i tentativi rifiutati.
%
% Derivate numeriche centrali, oppure monolaterali vicino a un limite o a
% un campione non ammissibile. Il passo viene dimezzato finche' il costo
% diminuisce. Non viene eseguita una ricerca alternativa senza gradiente.

if nargin < 9, eventFcn = []; end

point = startPoint;
cost = scalarCost(startValues);
run = struct('Weight',weight,'StartIndex',startIndex,'FinalIndex',startIndex, ...
    'Iterations',0,'StopReason','iteration_limit','InitialCost',cost, ...
    'FinalCost',cost,'FinalStep',0,'EvaluationCount',0);

for iteration = 1:settings.GradientMaxIterations
    run.Iterations = iteration;
    gradient = zeros(1,2);
    for axis = 1:2
        plus = point;
        minus = point;
        plus(axis) = min(1,point(axis)+settings.GradientDifferenceStep);
        minus(axis) = max(0,point(axis)-settings.GradientDifferenceStep);
        plusCost = cost; minusCost = cost;
        plusOK = false; minusOK = false;
        if plus(axis) > point(axis)
            [plusIndex,trialValues,plusOK,reason] = evaluate(plus,iteration);
            emit(struct('Type','gradient_probe','Iteration',iteration, ...
                'Axis',axis,'Side','plus','Point',plus,'Index',plusIndex, ...
                'Feasible',plusOK));
            if ~isempty(reason), run.StopReason = reason; return; end
            if plusOK, plusCost = scalarCost(trialValues); end
        end
        if minus(axis) < point(axis)
            [minusIndex,trialValues,minusOK,reason] = evaluate(minus,iteration);
            emit(struct('Type','gradient_probe','Iteration',iteration, ...
                'Axis',axis,'Side','minus','Point',minus,'Index',minusIndex, ...
                'Feasible',minusOK));
            if ~isempty(reason), run.StopReason = reason; return; end
            if minusOK, minusCost = scalarCost(trialValues); end
        end
        if plusOK && minusOK
            gradient(axis) = (plusCost-minusCost)/(plus(axis)-minus(axis));
        elseif plusOK
            gradient(axis) = (plusCost-cost)/(plus(axis)-point(axis));
        elseif minusOK
            gradient(axis) = (cost-minusCost)/(point(axis)-minus(axis));
        else
            % Non chiamarlo un minimo: qui manca una derivata utilizzabile.
            run.StopReason = 'invalid_gradient';
            return;
        end
    end

    % Sul bordo si eliminano PRIMA della normalizzazione le direzioni che
    % uscirebbero dal dominio: non devono schiacciare il passo sull'altro asse.
    gradient(point<=1e-12 & gradient>0) = 0;
    gradient(point>=1-1e-12 & gradient<0) = 0;
    magnitude = norm(gradient,inf);
    if ~isfinite(magnitude)
        run.StopReason = 'invalid_gradient';
        return;
    elseif magnitude <= 1e-12
        run.StopReason = 'stationary';
        return;
    end
    direction = -gradient/magnitude;
    emit(struct('Type','gradient_iteration','Iteration',iteration, ...
        'Point',point,'Gradient',gradient,'Direction',direction,'Cost',cost));
    step = settings.GradientInitialStep;
    accepted = false;
    while step >= settings.GradientStepTolerance
        candidate = min(1,max(0,point+step*direction));
        actualStep = norm(candidate-point,inf);
        run.FinalStep = actualStep;
        if actualStep < settings.GradientStepTolerance, break; end
        [index,trialValues,valid,reason] = evaluate(candidate,iteration);
        if ~isempty(reason), run.StopReason = reason; return; end
        candidateCost = NaN;
        if valid
            candidateCost = scalarCost(trialValues);
            emit(struct('Type','gradient_trial','Iteration',iteration, ...
                'Point',candidate,'Index',index,'Step',actualStep, ...
                'Cost',candidateCost,'Accepted',candidateCost<cost));
            if candidateCost < cost
                improvement = cost-candidateCost;
                point = candidate;
                cost = candidateCost;
                run.FinalIndex = index;
                run.FinalCost = cost;
                accepted = true;
                break;
            end
        else
            emit(struct('Type','gradient_trial','Iteration',iteration, ...
                'Point',candidate,'Index',index,'Step',actualStep, ...
                'Cost',candidateCost,'Accepted',false));
        end
        step = step/2;
    end
    if ~accepted
        run.StopReason = 'step_tolerance';
        return;
    elseif improvement <= settings.GradientTolerance
        run.StopReason = 'improvement_tolerance';
        return;
    end
end

    function value = scalarCost(objectives)
        value = sum(weight.*((objectives-offset)./scale));
    end

    function emit(event)
        if ~isempty(eventFcn), eventFcn(event); end
    end
end
