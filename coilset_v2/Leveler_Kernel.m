function [Metrics, Data] = Leveler_Kernel(p)
% LEVELER_KERNEL Spianatura longitudinale 2D del coilset.
% Unita': mm, MPa (= N/mm^2), curvatura firmata 1/mm.
%
% Ipotesi conservate dal modello originale:
% - cinematica di trave a piccole deformazioni: epsilon = -z*(kappa-K0);
% - curvatura lineare tra le sezioni poste ai centri dei rulli;
% - correzione verticale del contatto con rullo circolare a x fissata;
% - intermesh lineare ingresso/uscita, rulli inferiori fissi;
% - tavole lunghe un passo, passline e pendenza nulle alle estremita';
% - intermesh locale < -0.1 mm: sezione inattiva con curvatura nulla.
%   Questa e' una semplificazione geometrica, non un problema di contatto
%   unilaterale con calcolo delle reazioni dei rulli.
%
% Correzioni rispetto a Leveler_Kernel_CIM:
% - imposto realmente la pendenza in uscita (prima mancava un'equazione);
% - integro esattamente la curvatura lineare e uso trapz nello spessore;
% - scarico libero a forza e momento nulli, anche con plasticita' inversa;
% - il segno corretto dello scarico elastico e' k_final=k_loaded+M/(E*I),
%   perche' Delta_sigma=-E*z*Delta_kappa;
% - deformazione plastica cumulata e allungamento geometrico sono separati.
%
% Lo stato iniziale e' riferito a Initial_Kappa (default K0). Dopo lo
% scarico, Alpha_Final/Eps_Pl_Final sono coerenti con Sigma_Res. Per un
% passaggio successivo usare K0 = Metrics.Curvature e questi tre vettori.

    p = validateLevelerParameters(p);
    samplesPerSpan = 51;
    layerCount = 51;
    effectiveRadius = p.R + p.t / 2;

    %% Geometria: due tavole virtuali piu' i rulli reali.
    machineX = (0:p.N-1)' * p.P;
    intermesh = linspace(p.I_in, p.I_out, p.N)';
    lowerRoll = mod((1:p.N)', 2) == 1;
    machineY = effectiveRadius - intermesh;
    machineY(lowerRoll) = -effectiveRadius;
    targets = -intermesh;
    targets(lowerRoll) = 0;
    nodeX = [-p.P; machineX; machineX(end) + p.P];
    targetY = [0; targets; 0];
    active = [true; intermesh >= -0.1; true];
    nodeCount = p.N + 2;
    spanCount = nodeCount - 1;

    % Matrici di integrazione esatta: y=A*kappa, pendenza=B*kappa.
    % Per un tratto L: Delta_pendenza=L*(k1+k2)/2;
    % Delta_y=L*pendenza_in+L^2*(k1/3+k2/6).
    positionMatrix = zeros(nodeCount);
    slopeMatrix = zeros(nodeCount);
    for h = 1:spanCount
        spanLength = nodeX(h+1) - nodeX(h);
        slopeMatrix(h+1, :) = slopeMatrix(h, :);
        slopeMatrix(h+1, h:h+1) = slopeMatrix(h+1, h:h+1) + spanLength/2;
        positionMatrix(h+1, :) = positionMatrix(h, :) + spanLength*slopeMatrix(h, :);
        positionMatrix(h+1, h:h+1) = positionMatrix(h+1, h:h+1) + spanLength^2*[1/3, 1/6];
    end

    %% Newton con Jacobiano analitico e ricerca del passo.
    curvature = zeros(nodeCount, 1);
    curvature(2:end-1) = 0.5 * diff(targetY, 2) / p.P^2;
    geometryTolerance = 1e-7; % mm; residuo di pendenza moltiplicato per P
    maxGeometryIterations = 100;
    geometryConverged = false;
    geometryIterations = 0;
    for iteration = 1:maxGeometryIterations
        geometryIterations = iteration;
        [mismatch, jacobian] = geometryResidual(curvature);
        if all(isfinite(mismatch)) && norm(mismatch, inf) <= geometryTolerance
            geometryConverged = true;
            break;
        end
        if any(~isfinite(mismatch)) || any(~isfinite(jacobian(:)))
            break;
        end
        if rcond(jacobian) < 1e-12
            correction = -pinv(jacobian) * mismatch;
        else
            correction = -jacobian \ mismatch;
        end
        accepted = false;
        step = 1;
        for backtrack = 1:16
            candidate = curvature + step*correction;
            candidateMismatch = geometryResidual(candidate);
            if all(isfinite(candidateMismatch)) && norm(candidateMismatch, 2) < norm(mismatch, 2)
                curvature = candidate;
                accepted = true;
                break;
            end
            step = step/2;
        end
        if ~accepted
            break;
        end
    end
    finalMismatch = geometryResidual(curvature);
    geometryConverged = geometryConverged || ...
        (all(isfinite(finalMismatch)) && norm(finalMismatch, inf) <= geometryTolerance);

    %% Profili continui per gli stessi grafici del software originale.
    emptySpan = struct('L', [], 's', [], 'x_global', [], 'Moment', [], ...
        'Curvature', [], 'Slope', [], 'Deflection', []);
    segments = repmat(emptySpan, spanCount, 1);
    historyCount = spanCount*(samplesPerSpan-1) + 1;
    xHistory = zeros(historyCount, 1);
    kHistory = zeros(historyCount, 1);
    spanHistoryIndices = cell(spanCount, 1);
    geometricLength = 0;
    startSlope = 0;
    startDeflection = 0;
    for h = 1:spanCount
        spanLength = nodeX(h+1)-nodeX(h);
        s = linspace(0, spanLength, samplesPerSpan)';
        curvatureGradient = (curvature(h+1)-curvature(h))/spanLength;
        spanCurvature = curvature(h) + curvatureGradient*s;
        slope = startSlope + curvature(h)*s + curvatureGradient*s.^2/2;
        deflection = startDeflection + startSlope*s + curvature(h)*s.^2/2 + curvatureGradient*s.^3/6;
        startSlope = slope(end);
        startDeflection = deflection(end);
        indices = (h-1)*(samplesPerSpan-1)+(1:samplesPerSpan);
        spanHistoryIndices{h} = indices;
        xHistory(indices) = nodeX(h)+s;
        kHistory(indices) = spanCurvature;
        segments(h) = struct('L', spanLength, 's', s, 'x_global', nodeX(h)+s, ...
            'Moment', zeros(samplesPerSpan, 1), 'Curvature', spanCurvature, ...
            'Slope', slope, 'Deflection', deflection);
        geometricLength = geometricLength + trapz(s, sqrt(1+slope.^2));
    end

    %% Materiale: incremento di curvatura = storia di deformazione.
    z = linspace(-p.t/2, p.t/2, layerCount)';
    stressHistory = zeros(historyCount, layerCount);
    alphaHistory = zeros(historyCount, layerCount);
    plasticHistory = zeros(historyCount, layerCount);
    yieldHistory = false(historyCount, layerCount);
    sigma = p.Initial_Sigma;
    alpha = p.Initial_Alpha;
    plasticStrain = p.Initial_Eps_Pl;
    previousCurvature = p.Initial_Kappa;
    for h = 1:historyCount
        deltaStrain = -z*(kHistory(h)-previousCurvature);
        [sigma, alpha, plasticStrain, yielded] = ...
            linearMaterialStep(deltaStrain, sigma, alpha, plasticStrain, p);
        stressHistory(h, :) = sigma';
        alphaHistory(h, :) = alpha';
        plasticHistory(h, :) = plasticStrain';
        yieldHistory(h, :) = yielded';
        previousCurvature = kHistory(h);
    end
    momentHistory = p.W*trapz(z, stressHistory.*z', 2);
    for h = 1:spanCount
        segments(h).Moment = momentHistory(spanHistoryIndices{h});
    end

    %% Scarico libero della sezione in uscita.
    [residualStress, finalAlpha, finalPlastic, deltaKappa, axialStrain, ...
        unloadConverged, unloadResidual, unloadIterations] = ...
        freeUnload(sigma, alpha, plasticStrain, z, p);
    %% Risultati: RMS integrato nello spessore e curvatura firmata.
    finalCurvature = kHistory(end)+deltaKappa;
    residualRms = sqrt(trapz(z, residualStress.^2)/p.t);
    maxStress = max([abs(stressHistory(:)); abs(residualStress)]);
    finiteResult = all(isfinite([xHistory; machineY; kHistory; stressHistory(:); ...
        momentHistory; residualStress; finalAlpha; finalPlastic; ...
        geometricLength; finalCurvature; residualRms; maxStress]));
    converged = geometryConverged && unloadConverged && finiteResult;
    stressFeasible = maxStress <= p.Rm + 1e-8*max(1, p.Rm);
    failureReasons = {};
    if ~geometryConverged, failureReasons{end+1} = 'Geometria non convergente'; end
    if ~unloadConverged, failureReasons{end+1} = 'Scarico finale non convergente'; end
    if ~finiteResult, failureReasons{end+1} = 'Risultati non finiti'; end
    if ~stressFeasible, failureReasons{end+1} = 'Tensione massima superiore a Rm'; end

    Metrics.Curvature_Distribution = curvature;
    Metrics.Curvature = finalCurvature;
    Metrics.Residual_Stress_RMS = residualRms;
    Metrics.Residual_Stress_Surface = residualRms; % alias legacy: e' RMS, non tensione superficiale
    Metrics.Max_Stress = maxStress;
    Metrics.Max_Total_Stress = maxStress;
    Metrics.Converged = converged;
    Metrics.Feasible = converged && stressFeasible;
    Metrics.Finite = finiteResult;
    Metrics.Stress_Feasible = stressFeasible;
    Metrics.FailureReason = strjoin(failureReasons, '; ');
    Metrics.Geometry_Converged = geometryConverged;
    Metrics.Geometry_Residual = norm(finalMismatch, inf);
    Metrics.Geometry_Iterations = geometryIterations;
    Metrics.Unload_Converged = unloadConverged;
    Metrics.Unload_Residual = unloadResidual; % MPa, risultanti normalizzate
    Metrics.Unload_Iterations = unloadIterations;
    Metrics.Residual_Axial_Force = p.W*trapz(z, residualStress); % N
    Metrics.Residual_Bending_Moment = p.W*trapz(z, residualStress.*z); % N*mm

    % L'ottimizzazione richiede solo Metrics: evita gli scarichi virtuali
    % dei singoli rulli e la costruzione di Data quando non sono richiesti.
    if nargout < 2
        return;
    end
    rollResiduals = zeros(layerCount, p.N);
    yieldRolls = false(layerCount, p.N);
    rollUnloadConverged = false(1, p.N);
    for h = 1:p.N
        [~, exitIndex] = min(abs(xHistory-(machineX(h)+p.P/2)));
        [rollResiduals(:, h), ~, ~, ~, ~, rollUnloadConverged(h)] = freeUnload( ...
            stressHistory(exitIndex, :)', alphaHistory(exitIndex, :)', ...
            plasticHistory(exitIndex, :)', z, p);
        [~, centerIndex] = min(abs(xHistory-machineX(h)));
        yieldRolls(:, h) = yieldHistory(centerIndex, :)';
    end
    Data.Machine = struct('Xc', machineX, 'Yc', machineY, 'R', p.R, ...
        'Y_targets', targetY, 'Active', active(2:end-1));
    Data.x = xHistory;
    Data.Kappa = kHistory;
    Data.Kappa_Geo = kHistory; % compatibilita' con il diagramma tensione-deformazione
    Data.Sigma_Res = residualStress;
    Data.z = z;
    Data.Stress_History = stressHistory;
    Data.Roll_Residuals = rollResiduals;
    Data.Yield_Rolls = yieldRolls;
    Data.Roll_Unload_Converged = rollUnloadConverged;
    Data.Segments = segments;
    Data.Plastic_Profile = 100*sum(yieldHistory, 2)/layerCount;
    Data.Alpha_Final = finalAlpha;
    Data.Eps_Pl_Final = finalPlastic;
    Data.Geometric_Elongation_Pct = 100*(geometricLength/(nodeX(end)-nodeX(1))-1);
    Data.Avg_Elongation_Pct = Data.Geometric_Elongation_Pct;
    Data.Plastic_Strain_Accumulated_Mean = trapz(z, finalPlastic)/p.t;
    Data.Unload_Axial_Strain = axialStrain;
    Data.Max_Total_Stress = maxStress;
    Data.Initial_Kappa = p.Initial_Kappa;

    function [residual, jacobian] = geometryResidual(trialCurvature)
        % Tutte le equazioni sono scalate in mm.
        slopes = slopeMatrix*trialCurvature;
        positions = positionMatrix*trialCurvature;
        residual = zeros(nodeCount, 1);
        jacobian = zeros(nodeCount);
        residual(1) = p.P*slopes(end);
        jacobian(1, :) = p.P*slopeMatrix(end, :);
        for node = 2:nodeCount
            if ~active(node)
                residual(node) = p.P^2*trialCurvature(node);
                jacobian(node, node) = p.P^2;
            elseif node == nodeCount
                residual(node) = positions(node);
                jacobian(node, :) = positionMatrix(node, :);
            else
                roller = node-1;
                contactSign = 2*double(lowerRoll(roller))-1;
                contactTarget = machineY(roller) + contactSign*effectiveRadius/sqrt(1+slopes(node)^2);
                targetSlopeDerivative = -contactSign*effectiveRadius*slopes(node)/(1+slopes(node)^2)^(3/2);
                residual(node) = positions(node)-contactTarget;
                jacobian(node, :) = positionMatrix(node, :) - targetSlopeDerivative*slopeMatrix(node, :);
            end
        end
    end
end

function [sigma, alpha, plasticStrain, deltaKappa, axialStrain, converged, residualNorm, iterations] = ...
    freeUnload(loadedSigma, loadedAlpha, loadedPlastic, z, p)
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
