function [Metrics, Data] = Leveler_Kernel(p)
% LEVELER_KERNEL Spianatura longitudinale 2D del coilset.
% Unita': mm, MPa (= N/mm^2), curvatura firmata 1/mm.
%
% Ipotesi conservate dal modello originale:
% - cinematica di trave a piccole deformazioni: epsilon = -z*(kappa-K0);
% - curvatura lineare tra le sezioni poste ai centri dei rulli;
% - correzione verticale del contatto con rullo circolare a x fissata;
% - intermesh lineare ingresso/uscita, rulli inferiori fissi;
% - tavole lunghe un passo, passline e pendenza nulle nel solve geometrico;
% - intermesh locale < -0.1 mm: rullo disimpegnato per convenzione.
%   Fra contatti la curvatura viene interpolata, non azzerata. Prima del
%   primo e dopo l'ultimo contatto la lamiera e' libera: le tavole non
%   introducono incrementi di deformazione in queste tratte.
%   E' ancora un modello cinematico: non calcola reazioni unilaterali.
%   Con tutti i rulli disimpegnati verifica anche che una traiettoria
%   libera possa passare fra i rulli, senza imporre una spianatura.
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

    % Nessun contatto prescritto: non passare dal percorso piano imposto
    % dalle tavole. Il rilascio serve solo a eventuali stati legacy caricati.
    if ~any(active(2:end-1))
        [Metrics, Data] = disengagedPass(p, machineX, machineY, nodeX, ...
            targetY, effectiveRadius, samplesPerSpan);
        return;
    end
    firstContact = find(active(2:end-1), 1, 'first');
    lastContact = find(active(2:end-1), 1, 'last');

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
    % Le tratte esterne ai contatti non vanno caricate verso una tavola
    % virtuale. Con tutti i rulli impegnati si conserva il modello originale.
    lastLoadedIndex = historyCount;
    if firstContact > 1
        firstLoadedIndex = firstContact*(samplesPerSpan-1)+1;
        kHistory(1:firstLoadedIndex-1) = p.Initial_Kappa;
    end
    if lastContact < p.N
        lastLoadedIndex = lastContact*(samplesPerSpan-1)+1;
    end
    for h = 1:lastLoadedIndex
        deltaStrain = -z*(kHistory(h)-previousCurvature);
        [sigma, alpha, plasticStrain, yielded] = ...
            linearMaterialStep(deltaStrain, sigma, alpha, plasticStrain, p);
        stressHistory(h, :) = sigma';
        alphaHistory(h, :) = alpha';
        plasticHistory(h, :) = plasticStrain';
        yieldHistory(h, :) = yielded';
        previousCurvature = kHistory(h);
    end
    %% Scarico libero della sezione in uscita.
    [residualStress, finalAlpha, finalPlastic, deltaKappa, axialStrain, ...
        unloadConverged, unloadResidual, unloadIterations] = ...
        unloadSection(sigma, alpha, plasticStrain, z, p);
    %% Risultati: RMS integrato nello spessore e curvatura firmata.
    finalCurvature = kHistory(lastLoadedIndex)+deltaKappa;
    if lastLoadedIndex < historyCount
        freeIndices = lastLoadedIndex+1:historyCount;
        kHistory(freeIndices) = finalCurvature;
        stressHistory(freeIndices, :) = repmat(residualStress', numel(freeIndices), 1);
        alphaHistory(freeIndices, :) = repmat(finalAlpha', numel(freeIndices), 1);
        plasticHistory(freeIndices, :) = repmat(finalPlastic', numel(freeIndices), 1);
    end
    % Raccordi liberi ancorati a quota e tangente del contatto. Una variazione
    % di curvatura al rilascio rappresenta lo scarico locale idealizzato.
    if firstContact > 1
        anchor = segments(firstContact+1);
        segments = freeTail(segments, 1:firstContact, anchor.x_global(1), ...
            anchor.Deflection(1), anchor.Slope(1), p.Initial_Kappa);
    end
    if lastContact < p.N
        anchor = segments(lastContact);
        segments = freeTail(segments, lastContact+1:spanCount, anchor.x_global(end), ...
            anchor.Deflection(end), anchor.Slope(end), finalCurvature);
    end
    geometricLength = 0;
    momentHistory = p.W*trapz(z, stressHistory.*z', 2);
    for h = 1:spanCount
        segments(h).Moment = momentHistory(spanHistoryIndices{h});
        geometricLength = geometricLength + trapz(segments(h).s, sqrt(1+segments(h).Slope.^2));
    end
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
    Metrics.No_Contact = false;
    Metrics.Contact_Model = 'Prescribed engagement; unilateral reactions not solved';
    Metrics.Free_Path_Verified = false;
    Metrics.Contact_Feasible = true; % nessuna verifica unilaterale nel ramo caricato
    Metrics.ContactMessage = 'Contatti prescritti dall''intermesh; reazioni unilaterali non calcolate.';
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
        [rollResiduals(:, h), ~, ~, ~, ~, rollUnloadConverged(h)] = unloadSection( ...
            stressHistory(exitIndex, :)', alphaHistory(exitIndex, :)', ...
            plasticHistory(exitIndex, :)', z, p);
        [~, centerIndex] = min(abs(xHistory-machineX(h)));
        yieldRolls(:, h) = yieldHistory(centerIndex, :)';
    end
    Data.Machine = struct('Xc', machineX, 'Yc', machineY, 'R', p.R, ...
        'Y_targets', targetY, 'Active', active(2:end-1));
    Data.Machine.Contact_Model = Metrics.Contact_Model;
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
    % Lo scarico puo' cambiare anche la deformazione della fibra media.
    % Serve nel diagramma sigma-epsilon dei tratti liberi dopo il contatto.
    Data.Axial_Strain_History = zeros(historyCount,1);
    if lastLoadedIndex < historyCount
        Data.Axial_Strain_History(lastLoadedIndex+1:end) = axialStrain;
    end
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
                % Nessun rullo in questa sezione: continuita' della retta
                % di curvatura tra i due nodi vicini, non kappa = 0.
                leftLength = nodeX(node)-nodeX(node-1);
                rightLength = nodeX(node+1)-nodeX(node);
                weights = [rightLength, leftLength]/(leftLength+rightLength);
                residual(node) = p.P^2*(trialCurvature(node) - ...
                    weights*trialCurvature([node-1,node+1]));
                jacobian(node, [node-1,node,node+1]) = p.P^2*[-weights(1),1,-weights(2)];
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

function segments = freeTail(segments, indices, anchorX, anchorY, anchorSlope, kappa)
% Tratta libera a curvatura costante, raccordata senza cambiare la tangente.
    for h = indices
        distance = segments(h).x_global-anchorX;
        segments(h).Curvature(:) = kappa;
        segments(h).Slope = anchorSlope+kappa*distance;
        segments(h).Deflection = anchorY+anchorSlope*distance+kappa*distance.^2/2;
    end
end

function [metrics, data] = disengagedPass(p, machineX, machineY, nodeX, targetY, radius, samplesPerSpan)
% Nessun carico applicato. Lo stato viene solo rilasciato, se non era libero.
% La verifica di passaggio cerca quota e inclinazione, non altera il coilset.
    z = linspace(-p.t/2, p.t/2, 51)';
    [sigma, alpha, plastic, deltaKappa, axialStrain, unloadConverged, ...
        unloadResidual, unloadIterations] = unloadSection(p.Initial_Sigma, ...
        p.Initial_Alpha, p.Initial_Eps_Pl, z, p);
    kappa = p.Initial_Kappa+deltaKappa;
    lowerRoll = mod((1:p.N)', 2) == 1;
    [height, slope, pathVerified, searchCompleted, penetration, searchIterations] = ...
        fitFreePath(kappa, machineX, machineY, radius, lowerRoll);
    referenceX = mean(machineX);
    spanCount = numel(nodeX)-1;
    historyCount = spanCount*(samplesPerSpan-1)+1;
    emptySpan = struct('L', [], 's', [], 'x_global', [], 'Moment', [], ...
        'Curvature', [], 'Slope', [], 'Deflection', []);
    segments = repmat(emptySpan, spanCount, 1);
    x = zeros(historyCount, 1);
    geometricLength = 0;
    residualMoment = p.W*trapz(z, sigma.*z);
    for h = 1:spanCount
        spanLength = nodeX(h+1)-nodeX(h);
        s = linspace(0, spanLength, samplesPerSpan)';
        globalX = nodeX(h)+s;
        distance = globalX-referenceX;
        indices = (h-1)*(samplesPerSpan-1)+(1:samplesPerSpan);
        x(indices) = globalX;
        localSlope = slope+kappa*distance;
        segments(h) = struct('L', spanLength, 's', s, 'x_global', globalX, ...
            'Moment', repmat(residualMoment, samplesPerSpan, 1), ...
            'Curvature', repmat(kappa, samplesPerSpan, 1), 'Slope', localSlope, ...
            'Deflection', height+slope*distance+kappa*distance.^2/2);
        geometricLength = geometricLength+trapz(s, sqrt(1+localSlope.^2));
    end
    rmsStress = sqrt(trapz(z, sigma.^2)/p.t);
    maxStress = max(abs([p.Initial_Sigma; sigma]));
    finite = all(isfinite([sigma; alpha; plastic; kappa; rmsStress; height; slope]));
    stressFeasible = maxStress <= p.Rm+1e-8*max(1,p.Rm);
    converged = unloadConverged && searchCompleted && finite;
    failureReasons = {};
    if ~unloadConverged, failureReasons{end+1} = 'Scarico finale non convergente'; end
    if ~searchCompleted, failureReasons{end+1} = 'Verifica traiettoria libera non convergente'; end
    if ~finite, failureReasons{end+1} = 'Risultati non finiti'; end
    if ~stressFeasible, failureReasons{end+1} = 'Tensione massima superiore a Rm'; end
    if ~pathVerified
        failureReasons{end+1} = ['La traiettoria libera interseca i rulli: ' ...
            'il passaggio richiede contatto e non e'' simulabile come disimpegnato'];
        contactMessage = failureReasons{end};
    else
        contactMessage = 'Traiettoria libera verificata fra i rulli; nessuna deformazione imposta.';
    end
    metrics = struct();
    metrics.Curvature_Distribution = repmat(kappa, p.N+2, 1);
    metrics.Curvature = kappa;
    metrics.Residual_Stress_RMS = rmsStress;
    metrics.Residual_Stress_Surface = rmsStress;
    metrics.Max_Stress = maxStress;
    metrics.Max_Total_Stress = maxStress;
    metrics.Converged = converged;
    metrics.Feasible = converged && stressFeasible && pathVerified;
    metrics.Finite = finite;
    metrics.Stress_Feasible = stressFeasible;
    metrics.FailureReason = strjoin(failureReasons, '; ');
    metrics.Geometry_Converged = searchCompleted;
    metrics.Geometry_Residual = penetration;
    metrics.Geometry_Iterations = searchIterations;
    metrics.Unload_Converged = unloadConverged;
    metrics.Unload_Residual = unloadResidual;
    metrics.Unload_Iterations = unloadIterations;
    metrics.No_Contact = true; % nessun contatto applicato; controllare Contact_Feasible
    metrics.Contact_Model = 'Free path with circular roller clearance';
    metrics.Free_Path_Verified = pathVerified;
    metrics.Contact_Feasible = pathVerified;
    metrics.ContactMessage = contactMessage;
    metrics.Residual_Axial_Force = p.W*trapz(z,sigma);
    metrics.Residual_Bending_Moment = residualMoment;
    data.Machine = struct('Xc',machineX,'Yc',machineY,'R',p.R, ...
        'Y_targets',targetY,'Active',false(p.N,1),'Contact_Model',metrics.Contact_Model);
    data.x = x;
    data.Kappa = repmat(kappa,historyCount,1);
    data.Kappa_Geo = data.Kappa;
    data.Sigma_Res = sigma;
    data.z = z;
    data.Stress_History = repmat(sigma',historyCount,1);
    data.Roll_Residuals = repmat(sigma,1,p.N);
    data.Yield_Rolls = false(51,p.N);
    data.Roll_Unload_Converged = repmat(unloadConverged,1,p.N);
    data.Segments = segments;
    data.Plastic_Profile = zeros(historyCount,1);
    data.Alpha_Final = alpha;
    data.Eps_Pl_Final = plastic;
    data.Axial_Strain_History = repmat(axialStrain,historyCount,1);
    data.Geometric_Elongation_Pct = 100*(geometricLength/(nodeX(end)-nodeX(1))-1);
    data.Avg_Elongation_Pct = data.Geometric_Elongation_Pct;
    data.Plastic_Strain_Accumulated_Mean = trapz(z,plastic)/p.t;
    data.Unload_Axial_Strain = axialStrain;
    data.Max_Total_Stress = maxStress;
    data.Initial_Kappa = p.Initial_Kappa;
end

function [height, slope, verified, completed, penetration, iterations] = ...
    fitFreePath(kappa, machineX, machineY, radius, lowerRoll)
% Cerca y = height+slope*u+kappa*u^2/2, u centrata sulla macchina.
% Per ogni ascissa: y sopra l'arco inferiore o sotto l'arco superiore.
% Questi sono vincoli lineari in height e slope. Ogni coppia inferiore/
% superiore limita slope; per slope ammissibile resta un intervallo di quote.
% Si aggiungono vincoli nei punti di interferenza fino alla verifica esatta
% della distanza curva/cerchio (estremi e radici della derivata cubica).
% Nessun Optimization Toolbox. Una ricerca non conclusa resta non ammissibile.
    centers = machineX-mean(machineX);
    lowerX = []; lowerY = []; upperX = []; upperY = [];
    offsets = radius*[-0.95,-0.6,0,0.6,0.95]';
    for roll = 1:numel(centers)
        locations = centers(roll)+offsets;
        arc = sqrt(max(0,radius^2-offsets.^2));
        if lowerRoll(roll)
            lowerX = [lowerX; locations]; %#ok<AGROW>
            lowerY = [lowerY; machineY(roll)+arc-kappa*locations.^2/2]; %#ok<AGROW>
        else
            upperX = [upperX; locations]; %#ok<AGROW>
            upperY = [upperY; machineY(roll)-arc-kappa*locations.^2/2]; %#ok<AGROW>
        end
    end
    height = (min(upperY)+max(lowerY))/2;
    slope = 0;
    verified = false;
    completed = false;
    penetration = 0;
    tolerance = 1e-6; % mm, minima distanza ammessa al cerchio del centro lamiera
    for iterations = 1:25
        deltaX = upperX'-lowerX;
        deltaY = upperY'-lowerY;
        coincident = abs(deltaX) < 1e-10;
        if any(deltaY(coincident) < -tolerance)
            completed = true;
            penetration = max(-deltaY(coincident),[],'all');
            return;
        end
        positive = deltaX > 1e-10;
        negative = deltaX < -1e-10;
        maximumSlope = min(deltaY(positive)./deltaX(positive),[],'all');
        minimumSlope = max(deltaY(negative)./deltaX(negative),[],'all');
        if isempty(maximumSlope), maximumSlope = inf; end
        if isempty(minimumSlope), minimumSlope = -inf; end
        if minimumSlope > maximumSlope+1e-12
            completed = true;
            penetration = max(max(lowerY-slope*lowerX)-min(upperY-slope*upperX),0);
            return;
        end
        slope = min(max(0,minimumSlope),maximumSlope);
        height = (max(lowerY-slope*lowerX)+min(upperY-slope*upperX))/2;
        penetration = 0;
        added = false;
        for roll = 1:numel(centers)
            [distance, location] = minimumRollDistance(height,slope,kappa, ...
                centers(roll),machineY(roll),radius);
            penetration = max(penetration,radius-distance);
            if distance < radius-tolerance
                arc = sqrt(max(0,radius^2-(location-centers(roll))^2));
                if lowerRoll(roll)
                    lowerX(end+1,1) = location; %#ok<AGROW>
                    lowerY(end+1,1) = machineY(roll)+arc-kappa*location^2/2; %#ok<AGROW>
                else
                    upperX(end+1,1) = location; %#ok<AGROW>
                    upperY(end+1,1) = machineY(roll)-arc-kappa*location^2/2; %#ok<AGROW>
                end
                added = true;
            end
        end
        if ~added
            verified = true;
            completed = true;
            return;
        end
    end
end

function [distance, location] = minimumRollDistance(height,slope,kappa,centerX,centerY,radius)
% Minimo esatto della distanza di una parabola dal centro di un rullo.
% All'esterno [xc-R,xc+R] la distanza orizzontale gia' esclude interferenze.
    offset = height-centerY;
    coefficients = [kappa^2/2, 1.5*kappa*slope, ...
        1+slope^2+kappa*offset, slope*offset-centerX];
    stationary = roots(coefficients);
    stationary = real(stationary(abs(imag(stationary)) < 1e-9));
    stationary = stationary(stationary >= centerX-radius & stationary <= centerX+radius);
    candidates = [centerX-radius; stationary; centerX+radius];
    y = height+slope*candidates+kappa*candidates.^2/2;
    distances = hypot(candidates-centerX,y-centerY);
    [distance, index] = min(distances);
    location = candidates(index);
end
