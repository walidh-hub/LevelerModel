function [sigma, alpha, plasticStrain, yielded, tangent, materialConverged, plasticWork] = ...
    linearMaterialStep(deltaStrain, sigma, alpha, plasticStrain, p, traceFcn, traceContext)
% LINEARMATERIALSTEP Return mapping uniaxiale isotropo/cinematico.
% Sy, E, H_iso, H_kin, sigma e alpha sono espressi in MPa.
% plasticStrain e' cumulata e non negativa, non e' deformazione assiale netta.
% H_iso = 0 disabilita l'isotropo; H_kin = 0 disabilita il cinematico.
% Gli ingressi vettoriali hanno la stessa forma. Il kernel li valida a monte.
% traceFcn e' opzionale: riceve eventi numerici senza alterare il calcolo.
% plasticWork e' il nuovo lavoro firmato sigma*d(epsilon_pl) [MJ/m^3].
% Non comprende la storia precedente contenuta in plasticStrain e alpha.

    if nargin < 6, traceFcn = []; end
    if nargin < 7 || isempty(traceContext), traceContext = struct(); end
    plasticWork = [];

    if ~isempty(traceFcn)
        oldSigma = sigma;
        oldAlpha = alpha;
        oldPlasticStrain = plasticStrain;
    end

    trialStress = sigma + p.E * deltaStrain;
    relativeStress = trialStress - alpha;
    modelType = 1;
    if isfield(p,'ModelType'), modelType = p.ModelType; end
    [yieldRadius,~] = hardeningRadius(plasticStrain,p);
    excess = abs(relativeStress) - yieldRadius;
    yielded = excess > 0;
    materialConverged = true(size(excess));
    hollomonIterations = 0;

    if modelType == 1
        plasticIncrement = max(excess, 0) / (p.E + p.H_iso + p.H_kin);
    else
        % Per la legge di potenza il modulo isotropo varia con la deformazione
        % plastica. Risolviamo il moltiplicatore con Newton salvaguardato
        % nell'intervallo [0, excess/(E+H_kin)], dove la radice e' unica.
        plasticIncrement = zeros(size(excess));
        active = find(yielded);
        if ~isempty(active)
            oldPlastic = plasticStrain(active);
            oldRadius = yieldRadius(active);
            drivingForce = excess(active);
            elasticKinematic = p.E+p.H_kin;
            lower = zeros(size(drivingForce));
            upper = drivingForce/elasticKinematic;
            increment = upper/2;
            for iteration = 1:60
                hollomonIterations = iteration;
                if ~isempty(traceFcn)
                    previousIncrement = increment;
                    previousLower = lower;
                    previousUpper = upper;
                end
                [radius,slope] = hardeningRadius(oldPlastic+increment,p);
                residual = elasticKinematic*increment+radius-oldRadius-drivingForce;
                done = abs(residual) <= 1e-10*max(1,p.Sy);
                if all(done)
                    if ~isempty(traceFcn)
                        event = struct('Iteration',iteration,'FiberIndex',active, ...
                            'Increment',previousIncrement,'LowerBefore',previousLower, ...
                            'UpperBefore',previousUpper,'Radius',radius,'Slope',slope, ...
                            'Residual',residual,'Converged',done, ...
                            'LowerAfter',lower,'UpperAfter',upper, ...
                            'NextIncrement',increment, ...
                            'StepMethod',{repmat({'none'},size(increment))});
                        emitMaterialTrace(traceFcn,traceContext, ...
                            'material_hollomon_iteration',event);
                    end
                    break;
                end
                upper(residual>0 & ~done) = increment(residual>0 & ~done);
                lower(residual<=0 & ~done) = increment(residual<=0 & ~done);
                next = increment-residual./(elasticKinematic+slope);
                midpoint = (lower+upper)/2;
                outside = ~isfinite(next) | next<=lower | next>=upper;
                next(outside) = midpoint(outside);
                if ~isempty(traceFcn)
                    method = repmat({'newton'},size(increment));
                    method(outside) = {'bisection'};
                    method(done) = {'none'};
                    event = struct('Iteration',iteration,'FiberIndex',active, ...
                        'Increment',previousIncrement,'LowerBefore',previousLower, ...
                        'UpperBefore',previousUpper,'Radius',radius,'Slope',slope, ...
                        'Residual',residual,'Converged',done, ...
                        'LowerAfter',lower,'UpperAfter',upper, ...
                        'NextIncrement',next,'StepMethod',{method});
                    emitMaterialTrace(traceFcn,traceContext, ...
                        'material_hollomon_iteration',event);
                end
                increment(~done) = next(~done);
            end
            plasticIncrement(active) = increment;
            [finalRadius,~] = hardeningRadius(oldPlastic+increment,p);
            hollomonResidual = elasticKinematic*increment+finalRadius-oldRadius-drivingForce;
            hollomonConverged = abs(hollomonResidual) <= 1e-10*max(1,p.Sy);
            materialConverged(active) = hollomonConverged;
            if ~isempty(traceFcn)
                hollomonStopReason = repmat({'iteration_limit'},size(increment));
                hollomonStopReason(hollomonConverged) = {'tolerance'};
                event = struct('FiberIndex',active,'Iterations',hollomonIterations, ...
                    'Increment',increment,'Residual',hollomonResidual, ...
                    'Converged',hollomonConverged, ...
                    'StopReason',{hollomonStopReason});
                emitMaterialTrace(traceFcn,traceContext, ...
                    'material_hollomon_result',event);
            end
        end
    end
    direction = sign(relativeStress);
    if nargout >= 7 || ~isempty(traceFcn)
        plasticWork = plasticWorkIncrement(plasticIncrement,direction, ...
            plasticStrain,alpha,p);
    end
    sigma = trialStress - p.E * plasticIncrement .* direction;
    alpha = alpha + p.H_kin * plasticIncrement .* direction;
    plasticStrain = plasticStrain + plasticIncrement;

    [newYieldRadius,isotropicSlope] = hardeningRadius(plasticStrain,p);
    tangent = p.E * ones(size(sigma));
    tangent(yielded) = p.E * (isotropicSlope(yielded) + p.H_kin) ./ ...
        (p.E + isotropicSlope(yielded) + p.H_kin);
    if ~isempty(traceFcn)
        event = struct('ModelType',modelType,'E_MPa',p.E, ...
            'H_kin_MPa',p.H_kin, ...
            'DeltaStrain',deltaStrain,'SigmaOld_MPa',oldSigma, ...
            'AlphaOld_MPa',oldAlpha,'PlasticOld',oldPlasticStrain, ...
            'TrialStress_MPa',trialStress,'RelativeTrialStress_MPa',relativeStress, ...
            'YieldRadiusOld_MPa',yieldRadius,'YieldFunctionTrial_MPa',excess, ...
            'Yielded',yielded,'PlasticIncrement',plasticIncrement, ...
            'SignedPlasticIncrement',direction.*plasticIncrement, ...
            'PlasticWorkIncrement_MJ_per_m3',plasticWork, ...
            'FlowDirection',direction,'SigmaNew_MPa',sigma, ...
            'AlphaNew_MPa',alpha,'PlasticNew',plasticStrain, ...
            'YieldRadiusNew_MPa',newYieldRadius, ...
            'IsotropicSlopeNew_MPa',isotropicSlope,'Tangent_MPa',tangent);
        if modelType == 1
            event.ReturnMethod = 'linear_closed_form';
            event.H_iso_MPa = p.H_iso;
            event.ConsistencyDenominator_MPa = p.E+p.H_iso+p.H_kin;
        else
            event.ReturnMethod = 'hollomon_safeguarded_newton';
            event.K_hol_MPa = p.K_hol;
            event.n_hol = p.n_hol;
        end
        emitMaterialTrace(traceFcn,traceContext,'material_step',event);
    end
end

function emitMaterialTrace(traceFcn,traceContext,type,payload)
% Ogni evento conserva gli array completi; il filtraggio avviene nel logger.
    payload.Type = type;
    payload.Context = traceContext;
    names = fieldnames(traceContext);
    for index = 1:numel(names)
        name = names{index};
        if ~isfield(payload,name)
            payload.(name) = traceContext.(name);
        end
    end
    traceFcn(payload);
end
