function geometry = solveRollerContact(p, naturalKappa, release, traceFcn)
%SOLVEROLLERCONTACT Tracciato 2D con contatti unilaterali senza toolbox.
% Incognite: quota, pendenza*P e curvature nodali*P^2. La curvatura di base
% e' lineare a tratti, quindi la deformata e' cubica C2. Si minimizza
% integral((kappa-kappa_naturale)^2 dx)/2 con quattro vincoli d'incastro
% (quota e pendenza nulle ad entrambi i capi) e vincoli unilaterali sui
% cerchi di raggio R+t/2. Nessun rullo viene attivato in base all'intermesh.
% Il problema geometrico e' elastico; le reazioni non rappresentano una
% soluzione accoppiata delle tensioni elastoplastiche della lamiera.
% release consente una curvatura naturale diversa nella coda gia' scaricata.
% Il raccordo e' C1 ed e' incluso nei vincoli, mai aggiunto dopo la verifica.
% traceFcn, se fornita, riceve eventi struct per documentare la ricerca dei
% contatti senza modificare il problema geometrico o la sua soluzione.
% I passaggi numerici sono in +rollcontact; questo file ne coordina l'ordine.
% Per unita, responsabilita e limiti del modello vedere README.md qui accanto.

    %% 1. Geometria macchina e discretizzazione della lamiera
    if nargin < 3, release = struct('X',inf,'Kappa',naturalKappa); end
    if nargin < 4, traceFcn = []; end
    release.DeltaKappa = release.Kappa-naturalKappa;
    radius = p.R+p.t/2;
    % P is the center-to-center pitch within one roller bank. Since the
    % rolls alternate between banks, adjacent rolls are separated by P/2.
    machineX = (0:p.N-1)'*(p.P/2);
    lowerRoll = mod((1:p.N)',2)==1;
    upperRoll = ~lowerRoll;
    machineY = -radius*ones(p.N,1);
    upperCount = nnz(upperRoll);
    if upperCount == 1
        % One upper roll cannot occupy both end intermeshes; use their mean.
        upperIntermesh = (p.I_in+p.I_out)/2;
    else
        upperIntermesh = linspace(p.I_in,p.I_out,upperCount)';
    end
    machineY(upperRoll) = radius-upperIntermesh;
    spanX = unique([-p.L_before;machineX;machineX(end)+p.L_after]);
    nodes = [];
    for h = 1:numel(spanX)-1
        nodes = [nodes;linspace(spanX(h),spanX(h+1),4)']; %#ok<AGROW>
    end
    if isfinite(release.X) && release.X > spanX(1) && release.X < spanX(end)
        nodes = [nodes;release.X];
    end
    nodes = unique(nodes);
    mesh = rollcontact.integrationMesh(nodes,p.P);
    count = numel(nodes);
    preferred = naturalKappa*p.P^2*ones(count,1);
    H = zeros(count+2);
    H(3:end,3:end) = mesh.Mass;
    f = -H*[0;0;preferred];

    %% 2. Traiettoria con soli incastri e verifica dei rulli
    % Gli incastri eliminano i due modi rigidi. Le curvature devono inoltre
    % soddisfare quota e pendenza nulle alla fine della lamiera. Si risolve
    % prima il problema elastico con soli incastri; la sua Hessiana ridotta
    % e' definita positiva anche se nessun rullo tocca la lamiera.
    [particular,nullBasis,Hreduced,freduced,freeCoordinates,clampBasis] = ...
        rollcontact.clampReducedProblem(mesh,p,preferred,release);
    q = particular+nullBasis*freeCoordinates;
    [freeClearance,freeCriticalX] = rollcontact.checkClearance(q,mesh,p,machineX,machineY,radius,release);
    freeVerified = all(freeClearance>=-contactToleranceMm());
    freePenetration = max([0;-freeClearance]);
    emitContactTrace(traceFcn,struct('Type',"contact_clamped_path", ...
        'LeftXmm',spanX(1),'RightXmm',spanX(end), ...
        'MinimumClearanceMm',freeClearance,'CriticalXmm',freeCriticalX, ...
        'PenetrationMm',freePenetration,'Verified',freeVerified));
    if freeVerified
        [geometry,criticalX] = rollcontact.makeResult(q,mesh,spanX,p,machineX,machineY,lowerRoll, ...
            radius,release,[],[],[],true,0,0,clampBasis,H,f);
        if ~isempty(traceFcn)
            emitContactTrace(traceFcn,struct('Type',"contact_result", ...
                'Method',"clamped_free_path",'StopReason',"clamped_path_verified", ...
                'Converged',geometry.Converged,'Iterations',geometry.Iterations, ...
                'KKTResidual',geometry.Residual,'MinimumClearanceMm',geometry.Minimum_Clearance, ...
                'ContactCriticalXmm',criticalX, ...
                'ActiveRolls',find(geometry.Active),'ActiveContactXmm',geometry.Contact_X, ...
                'ClampForceN',geometry.Clamp_Reaction_Force, ...
                'ClampMomentNmm',geometry.Clamp_Reaction_Moment, ...
                'BoundaryResidualMm',geometry.BoundaryResidualMm, ...
                'BoundarySlopeResidual',geometry.BoundarySlopeResidual, ...
                'FreePathVerified',freeVerified,'FreePathCompleted',true, ...
                'FreePathPenetrationMm',freePenetration));
        end
        return;
    end

    %% 3. Contatto unilaterale: QP e aggiunta dei punti critici
    % Campioni iniziali sugli archi; i punti critici veri vengono aggiunti
    % dal controllo esatto della distanza del polinomio cubico dal cerchio.
    offsets = radius*[-0.96,-0.8,-0.5,0,0.5,0.8,0.96]';
    locations = []; rolls = [];
    for roll = 1:p.N
        locations = [locations;machineX(roll)+offsets]; %#ok<AGROW>
        rolls = [rolls;repmat(roll,numel(offsets),1)]; %#ok<AGROW>
    end
    onSheet = locations>=spanX(1) & locations<=spanX(end);
    locations = locations(onSheet);
    rolls = rolls(onSheet);
    lambda = [];
    coordinates = freeCoordinates;
    converged = false;
    residual = inf;
    totalIterations = 0;
    stopReason = "maximum_refinements";
    for refinement = 1:14
        [A,b] = rollcontact.contactConstraints(locations,rolls,mesh,p,machineX, ...
            machineY,lowerRoll,radius,release);
        Aoriginal = A;
        A = A*nullBasis;
        b = b-Aoriginal*particular;
        % Un vincolo al capo incastrato puo' essere un'identita' 0 >= 0:
        % tale riga impedirebbe la complementarita' stretta del punto interno.
        fixed = vecnorm(A,2,2)<=1e-12*max(1,max(vecnorm(A,2,2)));
        if any(fixed & b>contactToleranceMm())
            stopReason = "clamp_contact_conflict";
            residual = max(b(fixed));
            emitContactTrace(traceFcn,struct('Type',"contact_refinement", ...
                'Refinement',refinement,'ConstraintXmm',locations, ...
                'ConstraintRoll',rolls,'NumberConstraints',numel(b), ...
                'FixedConstraintCount',sum(fixed),'QPConverged',false, ...
                'KKTResidual',residual,'StopReason',stopReason));
            break;
        end
        if any(fixed)
            A = A(~fixed,:);
            b = b(~fixed);
            locations = locations(~fixed);
            rolls = rolls(~fixed);
        end
        if isempty(b)
            stopReason = "no_variable_contact_constraints";
            emitContactTrace(traceFcn,struct('Type',"contact_refinement", ...
                'Refinement',refinement,'NumberConstraints',0, ...
                'FixedConstraintCount',sum(fixed),'QPConverged',false, ...
                'KKTResidual',inf,'StopReason',stopReason));
            break;
        end
        qpTrace = [];
        if ~isempty(traceFcn)
            qpTrace = @(event) emitReducedTrace(traceFcn,event,particular,nullBasis);
        end
        [coordinates,lambda,solved,residual,iterations,qpStopReason] = ...
            rollcontact.contactQuadraticProgram(Hreduced,freduced,A,b,coordinates,qpTrace,refinement);
        q = particular+nullBasis*coordinates;
        totalIterations = totalIterations+iterations;
        if ~solved
            stopReason = "qp_"+qpStopReason;
            emitContactTrace(traceFcn,struct('Type',"contact_refinement", ...
                'Refinement',refinement,'ConstraintXmm',locations,'ConstraintRoll',rolls, ...
                'NumberConstraints',numel(b),'QPIterations',iterations, ...
                'QPConverged',false,'KKTResidual',residual, ...
                'ClearanceMm',nan(p.N,1),'CriticalXmm',nan(p.N,1), ...
                'AddedCriticalXmm',zeros(0,1),'AddedRolls',zeros(0,1), ...
                'StopReason',stopReason));
            break;
        end
        [clearance,criticalX] = rollcontact.checkClearance(q,mesh,p,machineX,machineY,radius,release);
        bad = find(clearance < -contactToleranceMm());
        if isempty(bad)
            converged = true;
            stopReason = "clearance_within_tolerance";
            emitContactTrace(traceFcn,struct('Type',"contact_refinement", ...
                'Refinement',refinement,'ConstraintXmm',locations,'ConstraintRoll',rolls, ...
                'NumberConstraints',numel(b),'QPIterations',iterations, ...
                'QPConverged',true,'KKTResidual',residual, ...
                'ClearanceMm',clearance,'CriticalXmm',criticalX, ...
                'AddedCriticalXmm',zeros(0,1),'AddedRolls',zeros(0,1), ...
                'StopReason',stopReason));
            break;
        end
        added = false;
        addedX = zeros(0,1);
        addedRolls = zeros(0,1);
        for roll = bad'
            if ~any(rolls==roll & abs(locations-criticalX(roll))<1e-8*p.P)
                locations(end+1,1) = criticalX(roll); %#ok<AGROW>
                rolls(end+1,1) = roll; %#ok<AGROW>
                addedX(end+1,1) = criticalX(roll); %#ok<AGROW>
                addedRolls(end+1,1) = roll; %#ok<AGROW>
                added = true;
            end
        end
        if added
            refinementReason = "critical_point_added";
        else
            stopReason = "no_new_constraints";
            refinementReason = stopReason;
        end
        emitContactTrace(traceFcn,struct('Type',"contact_refinement", ...
            'Refinement',refinement,'ConstraintXmm',locations(1:numel(b)), ...
            'ConstraintRoll',rolls(1:numel(b)), ...
            'NumberConstraints',numel(b),'QPIterations',iterations, ...
            'QPConverged',true,'KKTResidual',residual, ...
            'ClearanceMm',clearance,'CriticalXmm',criticalX, ...
            'AddedCriticalXmm',addedX,'AddedRolls',addedRolls, ...
            'StopReason',refinementReason));
        if ~added, break; end
    end
    %% 4. Risultato e diagnostica finale
    % Un vincolo trovato nell'ultimo giro non e' stato ancora risolto dal
    % QP: non associargli il lambda del sistema precedente.
    if numel(locations) > numel(lambda)
        locations = locations(1:numel(lambda));
        rolls = rolls(1:numel(lambda));
    end
    [geometry,criticalX] = rollcontact.makeResult(q,mesh,spanX,p,machineX,machineY,lowerRoll, ...
        radius,release,locations,rolls,lambda,converged,residual,totalIterations, ...
        clampBasis,H,f);
    if ~isempty(traceFcn)
        emitContactTrace(traceFcn,struct('Type',"contact_result", ...
            'Method',"constrained",'StopReason',stopReason, ...
            'Converged',geometry.Converged,'Iterations',geometry.Iterations, ...
            'KKTResidual',geometry.Residual,'MinimumClearanceMm',geometry.Minimum_Clearance, ...
            'ContactCriticalXmm',criticalX, ...
            'ActiveRolls',find(geometry.Active),'ActiveContactXmm',geometry.Contact_X, ...
            'Reaction',geometry.Reaction,'ConstraintXmm',locations(1:numel(lambda)), ...
            'ConstraintRoll',rolls(1:numel(lambda)),'ConstraintLambda',lambda, ...
            'ClampForceN',geometry.Clamp_Reaction_Force, ...
            'ClampMomentNmm',geometry.Clamp_Reaction_Moment, ...
            'BoundaryResidualMm',geometry.BoundaryResidualMm, ...
            'BoundarySlopeResidual',geometry.BoundarySlopeResidual, ...
            'FreePathVerified',freeVerified,'FreePathCompleted',true, ...
            'FreePathPenetrationMm',freePenetration));
    end
end

function emitContactTrace(traceFcn,event)
    if ~isempty(traceFcn), traceFcn(event); end
end

function emitReducedTrace(traceFcn,event,particular,nullBasis)
% La soluzione iterativa e' nelle coordinate del sottospazio ammissibile;
% nel log StateQ mantiene il significato originale della curva completa.
    event.StateQReduced = event.StateQ;
    event.StateQ = particular+nullBasis*event.StateQ;
    traceFcn(event);
end
