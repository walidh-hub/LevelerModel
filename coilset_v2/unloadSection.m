function [sigma, alpha, plasticStrain, deltaKappa, axialStrain, converged, residualNorm, iterations] = ...
    unloadSection(loadedSigma, loadedAlpha, loadedPlastic, z, p)
% Scarico senza forze esterne. Ogni prova riparte dallo stesso stato caricato.
% Incognite adimensionali: incremento assiale e (t/2)*Delta_kappa.
% Le due risultanti normalizzate sono <sigma> e <sigma*(2*z/t)> [MPa].
% In caso elastico: Delta_epsilon0=-<sigma>/E, Delta_kappa=M/(E*I).
% Il return mapping gestisce anche lo snervamento inverso durante lo scarico.

    normalizedZ = 2*z/p.t;
    unit = ones(size(z));
    elasticJacobian = p.E*[1, -trapz(z, normalizedZ)/p.t; ...
        trapz(z, normalizedZ)/p.t, -trapz(z, normalizedZ.^2)/p.t];
    loadedResultants = [trapz(z, loadedSigma); trapz(z, loadedSigma.*normalizedZ)]/p.t;
    unknowns = -elasticJacobian\loadedResultants;
    tolerance = 1e-9*max(1, p.Sy);
    converged = false;
    iterations = 0;
    for iteration = 1:50
        iterations = iteration;
        [resultants, jacobian] = unloadResidual(unknowns);
        if all(isfinite(resultants)) && norm(resultants, inf) <= tolerance
            converged = true;
            break;
        end
        if any(~isfinite(resultants)) || any(~isfinite(jacobian(:)))
            break;
        end
        if rcond(jacobian) < 1e-12
            correction = -pinv(jacobian)*resultants;
        else
            correction = -jacobian\resultants;
        end
        accepted = false;
        step = 1;
        for backtrack = 1:16
            candidate = unknowns+step*correction;
            candidateResultants = unloadResidual(candidate);
            if all(isfinite(candidateResultants)) && norm(candidateResultants, 2) < norm(resultants, 2)
                unknowns = candidate;
                accepted = true;
                break;
            end
            step = step/2;
        end
        if ~accepted, break; end
    end
    [resultants, ~, sigma, alpha, plasticStrain] = unloadResidual(unknowns);
    residualNorm = norm(resultants, inf);
    converged = converged || (all(isfinite(resultants)) && residualNorm <= tolerance);
    axialStrain = unknowns(1);
    deltaKappa = 2*unknowns(2)/p.t;

    function [resultants, jacobian, newSigma, newAlpha, newPlastic] = unloadResidual(trial)
        strainIncrement = unit*trial(1)-normalizedZ*trial(2);
        [newSigma, newAlpha, newPlastic, ~, tangent] = linearMaterialStep( ...
            strainIncrement, loadedSigma, loadedAlpha, loadedPlastic, p);
        resultants = [trapz(z, newSigma); trapz(z, newSigma.*normalizedZ)]/p.t;
        jacobian = [trapz(z, tangent), -trapz(z, tangent.*normalizedZ); ...
            trapz(z, tangent.*normalizedZ), -trapz(z, tangent.*normalizedZ.^2)]/p.t;
    end
end
