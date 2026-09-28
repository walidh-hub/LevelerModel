function [sigma, alpha, plasticStrain, deltaKappa, axialStrain, converged, residualNorm, iterations, materialConverged, plasticWork] = ...
    unloadSection(loadedSigma, loadedAlpha, loadedPlastic, z, p, traceFcn, traceContext)
% Scarico senza forze esterne. Ogni prova riparte dallo stesso stato caricato.
% Incognite adimensionali: incremento assiale e (t/2)*Delta_kappa.
% Le due risultanti normalizzate sono <sigma> e <sigma*(2*z/t)> [MPa].
% In caso elastico: Delta_epsilon0=-<sigma>/E, Delta_kappa=M/(E*I).
% Il return mapping gestisce anche lo snervamento inverso durante lo scarico.
% traceFcn e' opzionale: riceve iterazioni, backtracking e stato finale.
% plasticWork [MJ/m^3] contiene solo il ritorno dello stato finale accettato:
% i tentativi di Newton e backtracking non sono passi della storia materiale.

    if nargin < 6, traceFcn = []; end
    if nargin < 7 || isempty(traceContext), traceContext = struct(); end
    needPlasticWork = nargout >= 10 || ~isempty(traceFcn);
    plasticWork = [];

    normalizedZ = 2*z/p.t;
    unit = ones(size(z));
    elasticJacobian = p.E*[1, -trapz(z, normalizedZ)/p.t; ...
        trapz(z, normalizedZ)/p.t, -trapz(z, normalizedZ.^2)/p.t];
    loadedResultants = [trapz(z, loadedSigma); trapz(z, loadedSigma.*normalizedZ)]/p.t;
    unknowns = -elasticJacobian\loadedResultants;
    tolerance = 1e-9*max(1, p.Sy);
    converged = false;
    iterations = 0;
    stopReason = 'iteration_limit';
    trialKind = 'iterate';
    trialIteration = 0;
    trialBacktrack = 0;
    for iteration = 1:50
        iterations = iteration;
        trialKind = 'iterate';
        trialIteration = iteration;
        trialBacktrack = 0;
        [resultants, jacobian] = unloadResidual(unknowns);
        if ~isempty(traceFcn)
            iterationEvent = struct('Iteration',iteration, ...
                'Unknowns',unknowns,'Resultants_MPa',resultants, ...
                'ResidualInf_MPa',norm(resultants,inf), ...
                'Residual2_MPa',norm(resultants,2), ...
                'Jacobian_MPa',jacobian,'Tolerance_MPa',tolerance, ...
                'Correction',[NaN;NaN],'SolveMethod','none', ...
                'JacobianRcond',NaN);
        end
        if all(isfinite(resultants)) && norm(resultants, inf) <= tolerance
            converged = true;
            stopReason = 'tolerance';
            if ~isempty(traceFcn)
                iterationEvent.SolveMethod = 'converged';
                emitUnloadTrace(traceFcn,traceContext,'unload_iteration',iterationEvent);
            end
            break;
        end
        if any(~isfinite(resultants)) || any(~isfinite(jacobian(:)))
            stopReason = 'nonfinite';
            if ~isempty(traceFcn)
                iterationEvent.SolveMethod = 'nonfinite';
                emitUnloadTrace(traceFcn,traceContext,'unload_iteration',iterationEvent);
            end
            break;
        end
        jacobianRcond = rcond(jacobian);
        if jacobianRcond < 1e-12
            correction = -pinv(jacobian)*resultants;
            solveMethod = 'pseudoinverse';
        else
            correction = -jacobian\resultants;
            solveMethod = 'direct';
        end
        if ~isempty(traceFcn)
            iterationEvent.Correction = correction;
            iterationEvent.SolveMethod = solveMethod;
            iterationEvent.JacobianRcond = jacobianRcond;
            emitUnloadTrace(traceFcn,traceContext,'unload_iteration',iterationEvent);
        end
        accepted = false;
        step = 1;
        for backtrack = 1:16
            candidate = unknowns+step*correction;
            trialKind = 'backtrack';
            trialBacktrack = backtrack;
            candidateResultants = unloadResidual(candidate);
            candidateAccepted = all(isfinite(candidateResultants)) && ...
                norm(candidateResultants, 2) < norm(resultants, 2);
            if ~isempty(traceFcn)
                backtrackEvent = struct('Iteration',iteration, ...
                    'Backtrack',backtrack,'Step',step, ...
                    'UnknownsBefore',unknowns,'UnknownsCandidate',candidate, ...
                    'ResultantsBefore_MPa',resultants, ...
                    'ResultantsCandidate_MPa',candidateResultants, ...
                    'Residual2Before_MPa',norm(resultants,2), ...
                    'Residual2Candidate_MPa',norm(candidateResultants,2), ...
                    'Accepted',candidateAccepted);
                emitUnloadTrace(traceFcn,traceContext,'unload_backtrack',backtrackEvent);
            end
            if candidateAccepted
                unknowns = candidate;
                accepted = true;
                break;
            end
            step = step/2;
        end
        if ~accepted
            stopReason = 'line_search_failed';
            break;
        end
    end
    trialKind = 'final';
    trialBacktrack = 0;
    if needPlasticWork
        [resultants, ~, sigma, alpha, plasticStrain, finalMaterialFlags, plasticWork] = unloadResidual(unknowns);
    else
        [resultants, ~, sigma, alpha, plasticStrain, finalMaterialFlags] = unloadResidual(unknowns);
    end
    materialConverged = all(finalMaterialFlags);
    residualNorm = norm(resultants, inf);
    converged = converged || (all(isfinite(resultants)) && residualNorm <= tolerance);
    if converged && strcmp(stopReason,'iteration_limit')
        stopReason = 'postcheck_tolerance';
    end
    axialStrain = unknowns(1);
    deltaKappa = 2*unknowns(2)/p.t;
    if ~isempty(traceFcn)
        event = struct('Iterations',iterations,'Converged',converged, ...
            'MaterialConverged',materialConverged, ...
            'StopReason',stopReason,'Tolerance_MPa',tolerance, ...
            'LoadedResultants_MPa',loadedResultants, ...
            'FinalResultants_MPa',resultants, ...
            'ResidualInf_MPa',residualNorm,'Unknowns',unknowns, ...
            'AxialStrain',axialStrain,'DeltaKappa_1_per_mm',deltaKappa, ...
            'Z_mm',z,'Sigma_MPa',sigma,'Alpha_MPa',alpha, ...
            'PlasticStrain',plasticStrain, ...
            'PlasticWorkIncrement_MJ_per_m3',plasticWork);
        emitUnloadTrace(traceFcn,traceContext,'unload_result',event);
    end

    function [resultants, jacobian, newSigma, newAlpha, newPlastic, newMaterialConverged, newPlasticWork] = unloadResidual(trial)
        strainIncrement = unit*trial(1)-normalizedZ*trial(2);
        materialContext = traceContext;
        if ~isempty(traceFcn)
            materialContext.Stage = 'unload';
            materialContext.UnloadTrialKind = trialKind;
            materialContext.UnloadTrialStatus = 'tentative';
            if strcmp(trialKind,'final')
                materialContext.UnloadTrialStatus = 'accepted';
            end
            materialContext.UnloadIteration = trialIteration;
            materialContext.UnloadBacktrack = trialBacktrack;
        end
        newPlasticWork = [];
        if nargout >= 7
            [newSigma, newAlpha, newPlastic, ~, tangent, newMaterialConverged, newPlasticWork] = linearMaterialStep( ...
                strainIncrement, loadedSigma, loadedAlpha, loadedPlastic, ...
                p, traceFcn, materialContext);
        else
            [newSigma, newAlpha, newPlastic, ~, tangent, newMaterialConverged] = linearMaterialStep( ...
                strainIncrement, loadedSigma, loadedAlpha, loadedPlastic, ...
                p, traceFcn, materialContext);
        end
        resultants = [trapz(z, newSigma); trapz(z, newSigma.*normalizedZ)]/p.t;
        jacobian = [trapz(z, tangent), -trapz(z, tangent.*normalizedZ); ...
            trapz(z, tangent.*normalizedZ), -trapz(z, tangent.*normalizedZ.^2)]/p.t;
    end
end

function emitUnloadTrace(traceFcn,traceContext,type,payload)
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
