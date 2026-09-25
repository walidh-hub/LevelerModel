function [Metrics, Data] = Leveler_Kernel(p)
%LEVELER_KERNEL Spianatura longitudinale 2D con incrudimento misto.
% Unita': mm, MPa, curvatura firmata 1/mm; epsilon = epsilon0-z*Delta_kappa.
%
% solveRollerContact applica vincoli unilaterali sui cerchi: un intermesh
% negativo non disattiva un rullo. La geometria minimizza energia elastica;
% la storia elastoplastica viene integrata successivamente. Le reazioni
% sono diagnostiche della geometria, non forze elastoplastiche validate.
% Dopo l'ultimo contatto si scarica a forza/momento nulli. La coda libera
% viene verificata contro tutti i rulli e, se interferisce, inclusa nella
% successiva soluzione geometrica. Non si azzera mai la curvatura.

    p = validateLevelerParameters(p);
    z = linspace(-p.t/2,p.t/2,51)';
    % L'interfaccia fornisce uno stato libero. Questo rilascio permette anche
    % chiamate dirette con uno stato legacy inizialmente vincolato.
    [initialSigma,initialAlpha,initialPlastic,initialDeltaKappa,initialAxial, ...
        initialConverged,initialResidual,initialIterations] = unloadSection( ...
        p.Initial_Sigma,p.Initial_Alpha,p.Initial_Eps_Pl,z,p);
    initialKappa = p.Initial_Kappa+initialDeltaKappa;
    release = struct('X',inf,'Kappa',initialKappa);
    contactConverged = false;
    geometryIterations = 0;
    for contactIteration = 1:16
        geometry = solveRollerContact(p,initialKappa,release);
        geometryIterations = geometryIterations+geometry.Iterations;
        if any(geometry.Active)
            lastContactX = max(geometry.Contact_X(geometry.Active));
            [~,lastLoaded] = min(abs(geometry.X-lastContactX));
        else
            lastContactX = -inf;
            lastLoaded = 0;
        end
        count = numel(geometry.X);
        stressHistory = repmat(initialSigma',count,1);
        alphaHistory = repmat(initialAlpha',count,1);
        plasticHistory = repmat(initialPlastic',count,1);
        yieldHistory = false(count,51);
        sigma = initialSigma; alpha = initialAlpha; plastic = initialPlastic;
        previousKappa = initialKappa;
        for k = 1:lastLoaded
            increment = -z*(geometry.Kappa(k)-previousKappa);
            [sigma,alpha,plastic,yielded] = linearMaterialStep(increment,sigma,alpha,plastic,p);
            stressHistory(k,:) = sigma';
            alphaHistory(k,:) = alpha';
            plasticHistory(k,:) = plastic';
            yieldHistory(k,:) = yielded';
            previousKappa = geometry.Kappa(k);
        end
        [residualStress,finalAlpha,finalPlastic,deltaKappa,axialStrain, ...
            unloadConverged,unloadResidual,unloadIterations] = ...
            unloadSection(sigma,alpha,plastic,z,p);
        finalKappa = previousKappa+deltaKappa;
        if lastLoaded > 0
            [releasedGeometry,tailClear] = releaseTail(geometry,lastLoaded,finalKappa,p);
        else
            releasedGeometry = geometry;
            tailClear = geometry.Converged;
        end
        if geometry.Converged && tailClear
            geometry = releasedGeometry;
            contactConverged = true;
            break;
        end
        if ~geometry.Converged || lastLoaded==0, break; end
        release = struct('X',lastContactX,'Kappa',finalKappa);
    end
    freeIndices = lastLoaded+1:count;
    stressHistory(freeIndices,:) = repmat(residualStress',numel(freeIndices),1);
    alphaHistory(freeIndices,:) = repmat(finalAlpha',numel(freeIndices),1);
    plasticHistory(freeIndices,:) = repmat(finalPlastic',numel(freeIndices),1);
    axialHistory = zeros(count,1);
    axialHistory(freeIndices) = axialStrain;
    momentHistory = p.W*trapz(z,stressHistory.*z',2);
    rmsStress = sqrt(trapz(z,residualStress.^2)/p.t);
    maxStress = max(abs([p.Initial_Sigma;stressHistory(:);residualStress]));
    finite = all(isfinite([geometry.X;geometry.Y;geometry.Kappa;stressHistory(:); ...
        residualStress;finalAlpha;finalPlastic;finalKappa;rmsStress]));
    converged = initialConverged && contactConverged && unloadConverged && finite;
    stressFeasible = maxStress <= p.Rm+1e-8*max(1,p.Rm);
    reasons = {};
    if ~initialConverged, reasons{end+1} = 'Rilascio dello stato iniziale non convergente'; end
    if ~contactConverged, reasons{end+1} = 'Contatto unilaterale/coda libera non convergente'; end
    if ~unloadConverged, reasons{end+1} = 'Scarico finale non convergente'; end
    if ~finite, reasons{end+1} = 'Risultati non finiti'; end
    if ~stressFeasible, reasons{end+1} = 'Tensione massima superiore a Rm'; end

    Metrics.Curvature_Distribution = interp1(geometry.X,geometry.Kappa,geometry.Span_X);
    Metrics.Curvature = finalKappa;
    Metrics.Residual_Stress_RMS = rmsStress;
    Metrics.Residual_Stress_Surface = rmsStress; % compatibilita': e' RMS
    Metrics.Max_Stress = maxStress;
    Metrics.Max_Total_Stress = maxStress;
    Metrics.Converged = converged;
    Metrics.Feasible = converged && stressFeasible;
    Metrics.Finite = finite;
    Metrics.Stress_Feasible = stressFeasible;
    Metrics.FailureReason = strjoin(reasons,'; ');
    Metrics.Geometry_Converged = contactConverged;
    Metrics.Geometry_Residual = max([geometry.Residual;max(-geometry.Minimum_Clearance,0)]);
    Metrics.Geometry_Iterations = geometryIterations;
    Metrics.Contact_Iterations = contactIteration;
    Metrics.Unload_Converged = unloadConverged;
    Metrics.Unload_Residual = unloadResidual;
    Metrics.Unload_Iterations = unloadIterations;
    Metrics.No_Contact = ~any(geometry.Active);
    Metrics.Contact_Model = 'Unilateral elastic geometry with sequential plastic history';
    Metrics.Free_Path_Verified = Metrics.No_Contact && contactConverged;
    Metrics.Contact_Feasible = contactConverged;
    if Metrics.No_Contact
        Metrics.ContactMessage = 'Traiettoria libera verificata; nessun contatto richiesto.';
    else
        Metrics.ContactMessage = 'Contatti geometrici unilaterali; reazioni del modello elastico.';
    end
    Metrics.Residual_Axial_Force = p.W*trapz(z,residualStress);
    Metrics.Residual_Bending_Moment = p.W*trapz(z,residualStress.*z);
    Metrics.Initial_Release_Converged = initialConverged;
    Metrics.Initial_Release_Residual = initialResidual;
    Metrics.Initial_Release_Iterations = initialIterations;
    if nargout < 2, return; end

    spanCount = numel(geometry.Span_X)-1;
    emptySpan = struct('L',[],'s',[],'x_global',[],'Moment',[], ...
        'Curvature',[],'Slope',[],'Deflection',[]);
    segments = repmat(emptySpan,spanCount,1);
    for h = 1:spanCount
        mask = geometry.X>=geometry.Span_X(h) & geometry.X<=geometry.Span_X(h+1);
        segments(h) = struct('L',diff(geometry.Span_X(h:h+1)), ...
            's',geometry.X(mask)-geometry.Span_X(h),'x_global',geometry.X(mask), ...
            'Moment',momentHistory(mask),'Curvature',geometry.Kappa(mask), ...
            'Slope',geometry.Slope(mask),'Deflection',geometry.Y(mask));
    end
    rollLoadedStress = zeros(51,p.N);
    rollResiduals = zeros(51,p.N); yieldRolls = false(51,p.N);
    rollUnloadConverged = false(1,p.N);
    for roll = 1:p.N
        position = geometry.Machine_X(roll);
        if geometry.Active(roll), position = geometry.Contact_X(roll); end
        [~,index] = min(abs(geometry.X-position));
        rollLoadedStress(:,roll) = stressHistory(index,:)';
        [rollResiduals(:,roll),~,~,~,~,rollUnloadConverged(roll)] = unloadSection( ...
            stressHistory(index,:)',alphaHistory(index,:)',plasticHistory(index,:)',z,p);
        yieldRolls(:,roll) = yieldHistory(index,:)';
    end
    Data.Machine = struct('Xc',geometry.Machine_X,'Yc',geometry.Machine_Y,'R',p.R, ...
        'Y_targets',zeros(p.N+2,1),'Active',geometry.Active, ...
        'Contact_X',geometry.Contact_X,'Contact_Y',geometry.Contact_Y, ...
        'Contact_Slope',geometry.Contact_Slope,'Reaction',geometry.Reaction, ...
        'Reaction_Moment',geometry.Reaction_Moment,'Minimum_Clearance',geometry.Minimum_Clearance, ...
        'Contact_Model',Metrics.Contact_Model);
    Data.x = geometry.X;
    Data.Kappa = geometry.Kappa;
    Data.Kappa_Geo = geometry.Kappa;
    Data.Sigma_Res = residualStress;
    Data.z = z;
    Data.Stress_History = stressHistory;
    Data.Roll_Loaded_Stress = rollLoadedStress;
    Data.Roll_Residuals = rollResiduals;
    Data.Yield_Rolls = yieldRolls;
    Data.Roll_Unload_Converged = rollUnloadConverged;
    Data.Segments = segments;
    Data.Plastic_Profile = 100*sum(yieldHistory,2)/51;
    Data.Alpha_Final = finalAlpha;
    Data.Eps_Pl_Final = finalPlastic;
    Data.Axial_Strain_History = axialHistory;
    arcLength = trapz(geometry.X,sqrt(1+geometry.Slope.^2));
    Data.Geometric_Elongation_Pct = 100*(arcLength/(geometry.X(end)-geometry.X(1))-1);
    Data.Avg_Elongation_Pct = Data.Geometric_Elongation_Pct;
    Data.Plastic_Strain_Accumulated_Mean = trapz(z,finalPlastic)/p.t;
    Data.Unload_Axial_Strain = axialStrain;
    Data.Initial_Release_Axial_Strain = initialAxial;
    Data.Initial_Release_Delta_Kappa = initialDeltaKappa;
    Data.Max_Total_Stress = maxStress;
    Data.Initial_Kappa = initialKappa;
end

function [geometry,clear] = releaseTail(geometry,index,kappa,p)
% La parte prima del contatto resta identica e gia' verificata. Per la nuova
% parabola libera il minimo della distanza dal centro rullo si trova con
% una cubica, includendo entrambi gli estremi della coda.
    x0 = geometry.X(index); y0 = geometry.Y(index); slope = geometry.Slope(index);
    distance = geometry.X(index+1:end)-x0;
    geometry.Y(index+1:end) = y0+slope*distance+kappa*distance.^2/2;
    geometry.Slope(index+1:end) = slope+kappa*distance;
    geometry.Kappa(index+1:end) = kappa;
    radius = p.R+p.t/2;
    tailLength = geometry.X(end)-x0;
    clearance = geometry.Minimum_Clearance;
    for roll = 1:p.N
        offset = y0-geometry.Machine_Y(roll);
        equation = [kappa^2/2,1.5*kappa*slope,1+slope^2+kappa*offset, ...
            slope*offset+x0-geometry.Machine_X(roll)];
        stationary = roots(equation);
        stationary = real(stationary(abs(imag(stationary))<1e-8));
        locations = [0;stationary(stationary>0 & stationary<tailLength);tailLength];
        y = y0+slope*locations+kappa*locations.^2/2;
        minimum = min(hypot(x0+locations-geometry.Machine_X(roll),y-geometry.Machine_Y(roll)))-radius;
        clearance(roll) = min(clearance(roll),minimum);
    end
    geometry.Minimum_Clearance = clearance;
    clear = all(clearance>=-contactToleranceMm());
end
