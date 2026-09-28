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

    if nargin < 3, release = struct('X',inf,'Kappa',naturalKappa); end
    if nargin < 4, traceFcn = []; end
    release.DeltaKappa = release.Kappa-naturalKappa;
    radius = p.R+p.t/2;
    machineX = (0:p.N-1)'*p.P;
    lowerRoll = mod((1:p.N)',2)==1;
    machineY = radius-linspace(p.I_in,p.I_out,p.N)';
    machineY(lowerRoll) = -radius;
    spanX = unique([-p.L_before;machineX;machineX(end)+p.L_after]);
    nodes = [];
    for h = 1:numel(spanX)-1
        nodes = [nodes;linspace(spanX(h),spanX(h+1),4)']; %#ok<AGROW>
    end
    if isfinite(release.X) && release.X > spanX(1) && release.X < spanX(end)
        nodes = [nodes;release.X];
    end
    nodes = unique(nodes);
    mesh = integrationMesh(nodes,p.P);
    count = numel(nodes);
    preferred = naturalKappa*p.P^2*ones(count,1);
    H = zeros(count+2);
    H(3:end,3:end) = mesh.Mass;
    f = -H*[0;0;preferred];

    % Gli incastri eliminano i due modi rigidi. Le curvature devono inoltre
    % soddisfare quota e pendenza nulle alla fine della lamiera. Si risolve
    % prima il problema elastico con soli incastri; la sua Hessiana ridotta
    % e' definita positiva anche se nessun rullo tocca la lamiera.
    [particular,nullBasis,Hreduced,freduced,freeCoordinates,clampBasis] = ...
        clampReducedProblem(mesh,p,preferred,release);
    q = particular+nullBasis*freeCoordinates;
    [freeClearance,freeCriticalX] = checkClearance(q,mesh,p,machineX,machineY,radius,release);
    freeVerified = all(freeClearance>=-contactToleranceMm());
    freePenetration = max([0;-freeClearance]);
    emitContactTrace(traceFcn,struct('Type',"contact_clamped_path", ...
        'LeftXmm',spanX(1),'RightXmm',spanX(end), ...
        'MinimumClearanceMm',freeClearance,'CriticalXmm',freeCriticalX, ...
        'PenetrationMm',freePenetration,'Verified',freeVerified));
    if freeVerified
        [geometry,criticalX] = makeResult(q,mesh,spanX,p,machineX,machineY,lowerRoll, ...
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
        [A,b] = contactConstraints(locations,rolls,mesh,p,machineX, ...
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
            contactQuadraticProgram(Hreduced,freduced,A,b,coordinates,qpTrace,refinement);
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
        [clearance,criticalX] = checkClearance(q,mesh,p,machineX,machineY,radius,release);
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
    % Un vincolo trovato nell'ultimo giro non e' stato ancora risolto dal
    % QP: non associargli il lambda del sistema precedente.
    if numel(locations) > numel(lambda)
        locations = locations(1:numel(lambda));
        rolls = rolls(1:numel(lambda));
    end
    [geometry,criticalX] = makeResult(q,mesh,spanX,p,machineX,machineY,lowerRoll, ...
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

function [particular,nullBasis,Hreduced,freduced,freeCoordinates,clampBasis] = ...
    clampReducedProblem(mesh,p,preferred,release)
% Riduce esattamente y=0 e P*theta=0 ai due estremi. Le due incognite
% rigide sono fissate al capo sinistro; due combinazioni delle curvature
% nodali sono fissate al capo destro. Nel sottospazio rimanente l'energia
% elastica ha Hessiana definita positiva, indipendentemente dai contatti.
    [leftY,leftSlope] = basisAt(mesh.X(1),mesh,p.P);
    [rightY,rightSlope] = basisAt(mesh.X(end),mesh,p.P);
    clampBasis = [leftY;p.P*leftSlope;rightY;p.P*rightSlope];
    distance = max([mesh.X(1);mesh.X(end)]-release.X,0);
    correction = release.DeltaKappa* ...
        [distance(1)^2/2;p.P*distance(1); ...
         distance(2)^2/2;p.P*distance(2)];
    if isinf(release.X), correction(:) = 0; end
    target = -correction;

    rigid = target(1:2);
    curvatureBasis = clampBasis(3:4,3:end);
    curvatureTarget = target(3:4)-clampBasis(3:4,1:2)*rigid;
    % Le due righe hanno entrambe unita' di mm, ma possono avere scale
    % diverse se le estensioni sono lunghe. Normalizzarle migliora il QR.
    rowScale = vecnorm(curvatureBasis,2,2);
    if any(rowScale<=eps)
        error('Leveler:InvalidGeometry','Gli incastri non sono indipendenti.');
    end
    scaledBasis = curvatureBasis./rowScale;
    scaledTarget = curvatureTarget./rowScale;
    if rank(scaledBasis)<2
        error('Leveler:InvalidGeometry','Gli incastri non sono indipendenti.');
    end
    curvatureParticular = preferred+scaledBasis' * ...
        ((scaledBasis*scaledBasis')\(scaledTarget-scaledBasis*preferred));
    curvatureNull = null(scaledBasis);
    particular = [rigid;curvatureParticular];
    nullBasis = [zeros(2,size(curvatureNull,2));curvatureNull];
    Hreduced = curvatureNull'*mesh.Mass*curvatureNull;
    Hreduced = (Hreduced+Hreduced')/2;
    freduced = curvatureNull'*mesh.Mass*(curvatureParticular-preferred);
    freeCoordinates = -Hreduced\freduced;
end

function mesh = integrationMesh(nodes,pitch)
    count = numel(nodes);
    position = zeros(count);
    slope = zeros(count);
    mass = zeros(count);
    for h = 1:count-1
        L = (nodes(h+1)-nodes(h))/pitch;
        slope(h+1,:) = slope(h,:);
        slope(h+1,h:h+1) = slope(h+1,h:h+1)+L/2;
        position(h+1,:) = position(h,:)+L*slope(h,:);
        position(h+1,h:h+1) = position(h+1,h:h+1)+L^2*[1/3,1/6];
        mass(h:h+1,h:h+1) = mass(h:h+1,h:h+1)+L/6*[2,1;1,2];
    end
    mesh = struct('X',nodes,'Position',position,'Slope',slope,'Mass',mass);
end

function [position,slope,curvature] = basisAt(x,mesh,pitch)
    x = x(:);
    count = numel(mesh.X);
    position = zeros(numel(x),count+2);
    slope = position;
    curvature = position;
    for k = 1:numel(x)
        h = find(mesh.X<=x(k),1,'last');
        h = min(max(h,1),count-1);
        L = (mesh.X(h+1)-mesh.X(h))/pitch;
        s = (x(k)-mesh.X(h))/pitch;
        row = mesh.Position(h,:)+s*mesh.Slope(h,:);
        row(h:h+1) = row(h:h+1)+[s^2/2-s^3/(6*L),s^3/(6*L)];
        derivative = mesh.Slope(h,:);
        derivative(h:h+1) = derivative(h:h+1)+[s-s^2/(2*L),s^2/(2*L)];
        position(k,:) = [1,(x(k)-mesh.X(1))/pitch,row];
        slope(k,:) = [0,1,derivative]/pitch;
        curvature(k,h+2:h+3) = [1-s/L,s/L]/pitch^2;
    end
end

function [y,slope,kappa] = evaluateCurve(x,q,mesh,p,release)
    [Y,S,K] = basisAt(x,mesh,p.P);
    distance = max(x(:)-release.X,0);
    if isinf(release.X), distance(:) = 0; end
    deltaKappa = release.DeltaKappa;
    y = Y*q+deltaKappa*distance.^2/2;
    slope = S*q+deltaKappa*distance;
    kappa = K*q+deltaKappa*double(x(:)>release.X);
end

function [A,b] = contactConstraints(x,rolls,mesh,p,machineX,machineY,lowerRoll,radius,release)
    [Y,~,~] = basisAt(x,mesh,p.P);
    direction = 2*double(lowerRoll(rolls))-1;
    offset = x-machineX(rolls);
    boundary = machineY(rolls)+direction.*sqrt(max(0,radius^2-offset.^2));
    distance = max(x-release.X,0);
    if isinf(release.X), distance(:) = 0; end
    correction = release.DeltaKappa*distance.^2/2;
    A = direction.*Y;
    b = direction.*(boundary-correction);
end

function [q,lambda,converged,residual,iterations,stopReason] = ...
    contactQuadraticProgram(H,f,A,b,q,traceFcn,refinement)
% Metodo primal-dual a punto interno, predittore/correttore di Mehrotra.
% A*q-b>=0. Gli incastri sono gia' eliminati: H e' definita positiva
% anche quando tutte le disuguaglianze di contatto sono inattive.
    count = numel(b);
    slack = max(1,A*q-b);
    lambda = ones(count,1);
    converged = false;
    residual = inf;
    stopReason = "maximum_iterations";
    % Il residuo KKT combina fattibilita' primale, duale scalata e
    % complementarita': la sua soglia numerica non e' una distanza in mm.
    % La distanza esatta dai cerchi resta verificata con 0.001 mm.
    % Un arresto KKT a 1e-3 lascia invece gap di vari micron sui contatti
    % deboli e puo' far sembrare inattivo un rullo ancora in presa.
    tolerance = 1e-6;
    scale = max(1,norm(f,inf));
    % QR della matrice impilata evita di formare A'*D*A: vicino al contatto
    % D puo' essere enorme e la somma farebbe perdere la rigidezza elastica.
    energyFactor = chol(H);
    for iterations = 1:80
        primal = A*q-b-slack;
        dual = H*q+f-A'*lambda;
        mu = (slack'*lambda)/count;
        primalNorm = norm(primal,inf);
        dualNorm = norm(dual,inf)/scale;
        residual = max([primalNorm,dualNorm,mu]);
        if residual < tolerance
            converged = true;
            stopReason = "kkt_tolerance";
            emitQPIteration(traceFcn,refinement,iterations,q,slack,lambda, ...
                primalNorm,dualNorm,mu,residual,nan,nan,nan,stopReason);
            break;
        end
        ratio = lambda./slack;
        stacked = [energyFactor;sqrt(ratio).*A];
        if any(~isfinite(stacked(:)))
            stopReason = "nonfinite_factor";
            emitQPIteration(traceFcn,refinement,iterations,q,slack,lambda, ...
                primalNorm,dualNorm,mu,residual,nan,nan,nan,stopReason);
            break;
        end
        [~,factor] = qr(stacked,0);
        if rcond(factor)<eps
            stopReason = "singular_factor";
            emitQPIteration(traceFcn,refinement,iterations,q,slack,lambda, ...
                primalNorm,dualNorm,mu,residual,nan,nan,nan,stopReason);
            break;
        end
        [~,ds,dl] = direction(slack.*lambda);
        stepPrimal = positiveStep(slack,ds,1);
        stepDual = positiveStep(lambda,dl,1);
        muAffine = ((slack+stepPrimal*ds)'*(lambda+stepDual*dl))/count;
        centering = min(1,max(0,(muAffine/mu)^3));
        correction = slack.*lambda+ds.*dl-centering*mu;
        [dq,ds,dl] = direction(correction);
        stepPrimal = positiveStep(slack,ds,0.995);
        stepDual = positiveStep(lambda,dl,0.995);
        if ~isempty(traceFcn)
            qBefore = q;
            slackBefore = slack;
            lambdaBefore = lambda;
        end
        q = q+stepPrimal*dq;
        slack = slack+stepPrimal*ds;
        lambda = lambda+stepDual*dl;
        invalidIterate = any(~isfinite([q;slack;lambda])) || any(slack<=0) || any(lambda<=0);
        if invalidIterate, stopReason = "invalid_iterate"; end
        if ~isempty(traceFcn)
            if invalidIterate || iterations == 80
                iterationStop = stopReason;
            else
                iterationStop = "";
            end
            emitQPIteration(traceFcn,refinement,iterations,qBefore,slackBefore,lambdaBefore, ...
                primalNorm,dualNorm,mu,residual,stepPrimal,stepDual,centering,iterationStop);
        end
        if invalidIterate, break; end
    end

    function [dq,ds,dl] = direction(complementarity)
        rhs = -dual-A'*((complementarity+lambda.*primal)./slack);
        dq = factor\(factor'\rhs);
        ds = A*dq+primal;
        dl = -(complementarity+lambda.*ds)./slack;
    end
end

function emitQPIteration(traceFcn,refinement,iteration,q,slack,lambda, ...
    primalNorm,dualNorm,mu,residual,stepPrimal,stepDual,centering,stopReason)
    if isempty(traceFcn), return; end
    emitContactTrace(traceFcn,struct('Type',"contact_qp_iteration", ...
        'Refinement',refinement,'Iteration',iteration, ...
        'PrimalResidualMm',primalNorm,'ScaledDualResidual',dualNorm, ...
        'Complementarity',mu,'KKTResidual',residual, ...
        'PrimalStep',stepPrimal,'DualStep',stepDual,'Centering',centering, ...
        'StateQ',q,'SlackMm',slack,'Lambda',lambda,'StopReason',stopReason));
end

function step = positiveStep(value,increment,fraction)
    negative = increment<0;
    if any(negative)
        step = min(1,fraction*min(-value(negative)./increment(negative)));
    else
        step = 1;
    end
end

function [clearance,criticalX] = checkClearance(q,mesh,p,machineX,machineY,radius,release)
% Un segmento cubico y(u), u in [0,1], minimizza distanza^2 dove
% (x-xc)*dx/du+(y-yc)*dy/du=0: polinomio di grado cinque.
    clearance = inf(p.N,1);
    criticalX = nan(p.N,1);
    cuts = unique([mesh.X;release.X]);
    cuts = cuts(isfinite(cuts) & cuts>=mesh.X(1) & cuts<=mesh.X(end));
    for h = 1:numel(cuts)-1
        x0 = cuts(h); L = cuts(h+1)-x0;
        [~,~,k0] = evaluateCurve(x0+min(1e-8*L,1e-8),q,mesh,p,release);
        [~,~,k1] = evaluateCurve(cuts(h+1)-min(1e-8*L,1e-8),q,mesh,p,release);
        [y0,s0,~] = evaluateCurve(x0,q,mesh,p,release);
        polynomial = [(k1-k0)*L^2/6,k0*L^2/2,s0*L,y0];
        derivative = polyder(polynomial);
        for roll = 1:p.N
            if x0 > machineX(roll)+radius || x0+L < machineX(roll)-radius, continue; end
            relative = polynomial;
            relative(end) = relative(end)-machineY(roll);
            equation = conv(relative,derivative);
            equation(end-1:end) = equation(end-1:end)+[L^2,(x0-machineX(roll))*L];
            stationary = roots(equation);
            stationary = real(stationary(abs(imag(stationary))<1e-8));
            candidates = [0;stationary(stationary>0 & stationary<1);1];
            x = x0+L*candidates;
            y = polyval(polynomial,candidates);
            [distance,index] = min(hypot(x-machineX(roll),y-machineY(roll)));
            if distance-radius < clearance(roll)
                clearance(roll) = distance-radius;
                criticalX(roll) = x(index);
            end
        end
    end
end

function [geometry,criticalX] = makeResult(q,mesh,spanX,p,machineX,machineY,lowerRoll,radius, ...
    release,locations,rolls,lambda,converged,residual,iterations,clampBasis,H,f)
    [clearance,criticalX] = checkClearance(q,mesh,p,machineX,machineY,radius,release);
    reaction = zeros(p.N,1); active = false(p.N,1);
    contactX = nan(p.N,1); contactY = contactX; contactSlope = contactX;
    reactionMoment = zeros(p.N,1);
    if ~isempty(lambda)
        threshold = max(1e-8,1e-5*max(lambda));
        factor = p.E*p.W*p.t^3/(12*p.P^3);
        for roll = 1:p.N
            mask = rolls==roll;
            forces = (2*double(lowerRoll(roll))-1)*factor*lambda(mask);
            reaction(roll) = sum(forces);
            reactionMoment(roll) = sum(forces.*locations(mask));
            if any(lambda(mask)>threshold) && clearance(roll)<2e-3
                active(roll) = true;
                contactX(roll) = criticalX(roll);
                [contactY(roll),contactSlope(roll)] = evaluateCurve(contactX(roll),q,mesh,p,release);
            end
        end
    end
    % I moltiplicatori dei vincoli di uguaglianza completano l'equilibrio
    % del QP. Quelli delle quote sono forze; quelli di P*theta, moltiplicati
    % per P, sono momenti. Si tengono distinti dalle reazioni dei rulli.
    gradient = H*q+f;
    if ~isempty(lambda)
        [A,~] = contactConstraints(locations,rolls,mesh,p,machineX, ...
            machineY,lowerRoll,radius,release);
        gradient = gradient-A'*lambda;
    end
    clampMultiplier = clampBasis'\(-gradient);
    stiffnessScale = p.E*p.W*p.t^3/(12*p.P^3);
    clampForce = -stiffnessScale*clampMultiplier([1,3]);
    clampMoment = -stiffnessScale*p.P*clampMultiplier([2,4]);
    samples = [];
    for h = 1:numel(spanX)-1
        span = linspace(spanX(h),spanX(h+1),51)';
        if h>1, span=span(2:end); end
        samples = [samples;span]; %#ok<AGROW>
    end
    % Includere il contatto finale evita di scaricare a un campione vicino.
    samples = unique([samples;mesh.X;contactX(active)]);
    [y,slope,kappa] = evaluateCurve(samples,q,mesh,p,release);
    boundaryY = y([1,end]);
    boundarySlope = slope([1,end]);
    geometry = struct('X',samples,'Y',y,'Slope',slope,'Kappa',kappa, ...
        'Span_X',spanX,'Node_X',mesh.X,'Node_Curvature',q(3:end)/p.P^2, ...
        'Machine_X',machineX,'Machine_Y',machineY,'Active',active, ...
        'Contact_X',contactX,'Contact_Y',contactY,'Contact_Slope',contactSlope, ...
        'Reaction',reaction,'Reaction_Moment',reactionMoment,'Minimum_Clearance',clearance, ...
        'Clamp_Reaction_Force',clampForce,'Clamp_Reaction_Moment',clampMoment, ...
        'Boundary_Y_ResidualMm',boundaryY, ...
        'Boundary_Slope_Residual',boundarySlope, ...
        'BoundaryResidualMm',max(abs(boundaryY)), ...
        'BoundarySlopeResidual',max(abs(boundarySlope)), ...
        'Converged',converged && all(clearance>=-contactToleranceMm()), ...
        'Residual',residual,'Iterations',iterations,'Release',release);
end
