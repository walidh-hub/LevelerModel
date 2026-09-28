function [Metrics, Data] = Leveler_Kernel(p, trace, detailOptions)
%LEVELER_KERNEL Spianatura longitudinale 2D con incrudimento misto.
% Unita': mm, MPa, curvatura firmata 1/mm; epsilon = epsilon0-z*Delta_kappa.
%
% solveRollerContact applica vincoli unilaterali sui cerchi: un intermesh
% negativo non disattiva un rullo. La geometria minimizza energia elastica;
% la storia elastoplastica viene integrata successivamente. Le reazioni
% sono diagnostiche della geometria, non forze elastoplastiche validate.
% Il tracciato in macchina e' incastrato in quota e rotazione ai due capi.
% Solo dopo l'uscita si calcola lo scarico a forza/momento nulli, che
% definisce la curvatura finale libera usata dall'ottimizzatore.
% detailOptions.RollStress=false rinvia il solo scarico indipendente delle
% sezioni ai rulli. completeRollStressData(Data,p) lo completa dagli stati
% salvati, senza ripetere geometria o storia materiale. Il default e' true.
% Il lavoro plastico integra sigma*d(epsilon_pl) lungo la nuova storia,
% poi nello spessore. I rilasci iniziale e diagnostici ai rulli sono esclusi.
% MPa*deformazione = MJ/m^3; W[mm]*integrale_z[mm] = J/m di lamiera.

    if nargin < 2 || isempty(trace), trace = struct(); end
    if nargin < 3 || isempty(detailOptions), detailOptions = struct(); end
    if ~isstruct(detailOptions) || ~isscalar(detailOptions)
        error('Leveler:InvalidDetailOptions', 'detailOptions deve essere una struttura scalare.');
    end
    computeRollStress = true;
    if isfield(detailOptions,'RollStress')
        value = detailOptions.RollStress;
        if ~(islogical(value) || isnumeric(value)) || ~isreal(value) || ...
                ~isscalar(value) || ~isfinite(value) || ~ismember(value,[0 1])
            error('Leveler:InvalidDetailOptions', 'RollStress deve essere true oppure false.');
        end
        computeRollStress = logical(value);
    end
    record = [];
    detailed = false;
    traceContact = false;
    traceMaterial = false;
    traceUnloading = false;
    if isfield(trace,'Record'), record = trace.Record; end
    if isfield(trace,'Detailed'), detailed = logical(trace.Detailed); end
    if isfield(trace,'Contact'), traceContact = logical(trace.Contact); end
    if isfield(trace,'Material'), traceMaterial = logical(trace.Material); end
    if isfield(trace,'Unloading'), traceUnloading = logical(trace.Unloading); end
    p = validateLevelerParameters(p);
    z = linspace(-p.t/2,p.t/2,51)';
    % L'interfaccia fornisce uno stato libero. Questo rilascio permette anche
    % chiamate dirette con uno stato legacy inizialmente vincolato.
    initialTrace = [];
    if detailed && traceUnloading, initialTrace = record; end
    [initialSigma,initialAlpha,initialPlastic,initialDeltaKappa,initialAxial, ...
        initialConverged,initialResidual,initialIterations,initialMaterialConverged,initialPlasticWork] = unloadSection( ...
        p.Initial_Sigma,p.Initial_Alpha,p.Initial_Eps_Pl,z,p,initialTrace, ...
        struct('Stage','initial_release','Cycle',0,'Z',z));
    initialKappa = p.Initial_Kappa+initialDeltaKappa;
    contactTrace = [];
    if detailed && traceContact
        contactTrace = @(event) recordCycle(event,1);
    end
    geometry = solveRollerContact(p,initialKappa, ...
        struct('X',inf,'Kappa',initialKappa),contactTrace);
    contactConverged = geometry.Converged;
    geometryIterations = geometry.Iterations;
    contactIteration = 1;
    count = numel(geometry.X);
    stressHistory = repmat(initialSigma',count,1);
    alphaHistory = repmat(initialAlpha',count,1);
    plasticHistory = repmat(initialPlastic',count,1);
    yieldHistory = false(count,51);
    sigma = initialSigma; alpha = initialAlpha; plastic = initialPlastic;
    loadingWorkDensity = zeros(size(z));
    workHistoryPerLength = [];
    if nargout >= 2, workHistoryPerLength = zeros(count,1); end
    previousKappa = initialKappa;
    loadingMaterialConverged = true;
    for k = 1:count
        increment = -z*(geometry.Kappa(k)-previousKappa);
        materialTrace = [];
        if detailed && traceMaterial, materialTrace = record; end
        [sigma,alpha,plastic,yielded,~,stepMaterialConverged,stepPlasticWork] = linearMaterialStep( ...
            increment,sigma,alpha,plastic,p,materialTrace, ...
            struct('Stage','loading','Cycle',contactIteration, ...
                'Station',k,'X',geometry.X(k),'Z',z, ...
                'Kappa',geometry.Kappa(k)));
        loadingWorkDensity = loadingWorkDensity+stepPlasticWork;
        if nargout >= 2
            % Preallocato sopra nello stesso ramo nargout >= 2.
            workHistoryPerLength(k) = p.W*trapz(z,loadingWorkDensity); %#ok<AGROW>
        end
        loadingMaterialConverged = loadingMaterialConverged && ...
            all(stepMaterialConverged);
        stressHistory(k,:) = sigma';
        alphaHistory(k,:) = alpha';
        plasticHistory(k,:) = plastic';
        yieldHistory(k,:) = yielded';
        previousKappa = geometry.Kappa(k);
    end
    unloadTrace = [];
    if detailed && traceUnloading, unloadTrace = record; end
    [residualStress,finalAlpha,finalPlastic,deltaKappa,axialStrain, ...
        unloadConverged,unloadResidual,unloadIterations,unloadMaterialConverged,unloadingWorkDensity] = ...
        unloadSection(sigma,alpha,plastic,z,p,unloadTrace, ...
            struct('Stage','final_release','Cycle',contactIteration, ...
                'Station',count,'X',geometry.X(end),'Z',z));
    finalKappa = geometry.Kappa(end)+deltaKappa;
    finalWorkDensity = loadingWorkDensity+unloadingWorkDensity;
    plasticWorkPerLength = p.W*trapz(z,finalWorkDensity);
    plasticWorkDensityMean = trapz(z,finalWorkDensity)/p.t;
    loadingWorkPerLength = p.W*trapz(z,loadingWorkDensity);
    unloadingWorkPerLength = p.W*trapz(z,unloadingWorkDensity);
    initialReleaseWorkPerLength = p.W*trapz(z,initialPlasticWork);
    if detailed && ~isempty(record)
        record(struct('Type','kernel_contact_cycle','Cycle',contactIteration, ...
            'EntryX_mm',geometry.X(1),'ExitX_mm',geometry.X(end), ...
            'EndCurvature_per_mm',geometry.Kappa(end), ...
            'FinalFreeCurvature_per_mm',finalKappa, ...
            'GeometryConverged',geometry.Converged, ...
            'UnloadConverged',unloadConverged));
    end
    axialHistory = zeros(count,1);
    momentHistory = p.W*trapz(z,stressHistory.*z',2);
    rmsStress = sqrt(trapz(z,residualStress.^2)/p.t);
    maxStress = max(abs([p.Initial_Sigma;stressHistory(:);residualStress]));
    finite = all(isfinite([geometry.X;geometry.Y;geometry.Kappa;stressHistory(:); ...
        residualStress;finalAlpha;finalPlastic;finalKappa;rmsStress; ...
        finalWorkDensity;plasticWorkPerLength;plasticWorkDensityMean]));
    materialConverged = initialMaterialConverged && ...
        loadingMaterialConverged && unloadMaterialConverged;
    converged = initialConverged && contactConverged && unloadConverged && ...
        materialConverged && finite;
    stressFeasible = maxStress <= p.Rm+1e-8*max(1,p.Rm);
    reasons = {};
    if ~initialConverged, reasons{end+1} = 'Rilascio dello stato iniziale non convergente'; end
    if ~contactConverged, reasons{end+1} = 'Contatto unilaterale con incastri non convergente'; end
    if ~unloadConverged, reasons{end+1} = 'Scarico finale non convergente'; end
    if ~materialConverged, reasons{end+1} = 'Ritorno plastico non convergente'; end
    if ~finite, reasons{end+1} = 'Risultati non finiti'; end
    if ~stressFeasible, reasons{end+1} = 'Tensione massima superiore a Rm'; end

    Metrics.Curvature_Distribution = interp1(geometry.X,geometry.Kappa,geometry.Span_X);
    Metrics.Curvature = finalKappa;
    Metrics.Residual_Stress_RMS = rmsStress;
    Metrics.Plastic_Work_Per_Length = plasticWorkPerLength;
    Metrics.Plastic_Work_Density = plasticWorkDensityMean;
    Metrics.Residual_Stress_Surface = rmsStress; % compatibilita': e' RMS
    Metrics.Max_Stress = maxStress;
    Metrics.Max_Total_Stress = maxStress;
    Metrics.Converged = converged;
    Metrics.Feasible = converged && stressFeasible;
    Metrics.Finite = finite;
    Metrics.Stress_Feasible = stressFeasible;
    Metrics.FailureReason = strjoin(reasons,'; ');
    Metrics.Geometry_Converged = contactConverged;
    Metrics.Material_Converged = materialConverged;
    Metrics.Geometry_Residual = max([geometry.Residual;max(-geometry.Minimum_Clearance,0)]);
    Metrics.Clamp_Height_ResidualMm = geometry.BoundaryResidualMm;
    Metrics.Clamp_Slope_Residual = geometry.BoundarySlopeResidual;
    Metrics.Geometry_Iterations = geometryIterations;
    Metrics.Contact_Iterations = contactIteration;
    Metrics.Unload_Converged = unloadConverged;
    Metrics.Unload_Residual = unloadResidual;
    Metrics.Unload_Iterations = unloadIterations;
    Metrics.No_Contact = ~any(geometry.Active);
    Metrics.Contact_Model = 'Clamped unilateral elastic geometry with sequential plastic history';
    Metrics.Free_Path_Verified = Metrics.No_Contact && contactConverged;
    Metrics.Contact_Feasible = contactConverged;
    if Metrics.No_Contact
        Metrics.ContactMessage = 'Traiettoria incastrata verificata; nessun contatto con i rulli.';
    else
        Metrics.ContactMessage = 'Contatti geometrici unilaterali con estremi incastrati.';
    end
    Metrics.Residual_Axial_Force = p.W*trapz(z,residualStress);
    Metrics.Residual_Bending_Moment = p.W*trapz(z,residualStress.*z);
    Metrics.Initial_Release_Converged = initialConverged;
    Metrics.Initial_Release_Residual = initialResidual;
    Metrics.Initial_Release_Iterations = initialIterations;
    if ~isempty(record)
        record(struct('Type','material_plastic_work_result', ...
            'Stage','process_work','HistoryStatus','accepted_physical_summary', ...
            'PlasticWorkPerLength_J_per_m',plasticWorkPerLength, ...
            'PlasticWorkDensity_MJ_per_m3',plasticWorkDensityMean, ...
            'LoadingWorkPerLength_J_per_m',loadingWorkPerLength, ...
            'UnloadingWorkPerLength_J_per_m',unloadingWorkPerLength, ...
            'InitialReleaseWorkExcluded_J_per_m',initialReleaseWorkPerLength, ...
            'Z_mm',z,'WorkDensityProfile_MJ_per_m3',finalWorkDensity));
        record(struct('Type','curvature_array','X',geometry.X, ...
            'Kappa',geometry.Kappa));
    end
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
    rollAlpha = zeros(51,p.N);
    rollPlastic = zeros(51,p.N);
    yieldRolls = false(51,p.N);
    for roll = 1:p.N
        position = geometry.Machine_X(roll);
        if geometry.Active(roll), position = geometry.Contact_X(roll); end
        [~,index] = min(abs(geometry.X-position));
        rollLoadedStress(:,roll) = stressHistory(index,:)';
        rollAlpha(:,roll) = alphaHistory(index,:)';
        rollPlastic(:,roll) = plasticHistory(index,:)';
        yieldRolls(:,roll) = yieldHistory(index,:)';
    end
    Data.Machine = struct('Xc',geometry.Machine_X,'Yc',geometry.Machine_Y,'R',p.R, ...
        'Y_targets',zeros(p.N+2,1),'Active',geometry.Active, ...
        'Contact_X',geometry.Contact_X,'Contact_Y',geometry.Contact_Y, ...
        'Contact_Slope',geometry.Contact_Slope,'Reaction',geometry.Reaction, ...
        'Reaction_Moment',geometry.Reaction_Moment,'Minimum_Clearance',geometry.Minimum_Clearance, ...
        'Clamp_X',[geometry.X(1);geometry.X(end)], ...
        'Clamp_Y',geometry.Boundary_Y_ResidualMm, ...
        'Clamp_Slope',geometry.Boundary_Slope_Residual, ...
        'Clamp_Reaction_Force',geometry.Clamp_Reaction_Force, ...
        'Clamp_Reaction_Moment',geometry.Clamp_Reaction_Moment, ...
        'Contact_Model',Metrics.Contact_Model);
    Data.x = geometry.X;
    Data.Kappa = geometry.Kappa;
    Data.Kappa_Geo = geometry.Kappa;
    Data.Sigma_Res = residualStress;
    Data.z = z;
    Data.Stress_History = stressHistory;
    Data.Roll_Loaded_Stress = rollLoadedStress;
    Data.Roll_Alpha = rollAlpha;
    Data.Roll_Eps_Pl = rollPlastic;
    Data.Roll_Residuals = [];
    Data.Yield_Rolls = yieldRolls;
    Data.Roll_Unload_Converged = [];
    Data.Roll_Residuals_Computed = false;
    Data.Segments = segments;
    Data.Plastic_Profile = 100*sum(yieldHistory,2)/51;
    Data.Alpha_Final = finalAlpha;
    Data.Eps_Pl_Final = finalPlastic;
    Data.Axial_Strain_History = axialHistory;
    arcLength = trapz(geometry.X,sqrt(1+geometry.Slope.^2));
    Data.Geometric_Elongation_Pct = 100*(arcLength/(geometry.X(end)-geometry.X(1))-1);
    Data.Avg_Elongation_Pct = Data.Geometric_Elongation_Pct;
    Data.Plastic_Strain_Accumulated_Mean = trapz(z,finalPlastic)/p.t;
    Data.Plastic_Work_History_Per_Length = workHistoryPerLength;
    Data.Plastic_Work_Density_Profile = finalWorkDensity;
    Data.Plastic_Work_Loading_Density_Profile = loadingWorkDensity;
    Data.Plastic_Work_Unloading_Density_Profile = unloadingWorkDensity;
    Data.Plastic_Work_Loading_Per_Length = loadingWorkPerLength;
    Data.Plastic_Work_Unloading_Per_Length = unloadingWorkPerLength;
    Data.Plastic_Work_Final_Per_Length = plasticWorkPerLength;
    Data.Plastic_Work_Initial_Release_Per_Length = initialReleaseWorkPerLength;
    Data.Unload_Axial_Strain = axialStrain;
    Data.Initial_Release_Axial_Strain = initialAxial;
    Data.Initial_Release_Delta_Kappa = initialDeltaKappa;
    Data.Max_Total_Stress = maxStress;
    Data.Initial_Kappa = initialKappa;
    if computeRollStress
        Data = completeRollStressData(Data,p);
    end

    function recordCycle(event,cycle)
        event.Cycle = cycle;
        record(event);
    end
end
