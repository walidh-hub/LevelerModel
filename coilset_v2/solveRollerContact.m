function geometry = solveRollerContact(p, naturalKappa, release)
%SOLVEROLLERCONTACT Tracciato 2D con contatti unilaterali senza toolbox.
% Incognite: quota, pendenza*P e curvature nodali*P^2. La curvatura di base
% e' lineare a tratti, quindi la deformata e' cubica C2. Si minimizza
% integral((kappa-kappa_naturale)^2 dx)/2 con vincoli sopra/sotto i cerchi
% di raggio R+t/2. Nessun rullo viene attivato in base all'intermesh.
% Il problema geometrico e' elastico; le reazioni non rappresentano una
% soluzione accoppiata delle tensioni elastoplastiche della lamiera.
% release consente una curvatura naturale diversa nella coda gia' scaricata.
% Il raccordo e' C1 ed e' incluso nei vincoli, mai aggiunto dopo la verifica.

    if nargin < 3, release = struct('X',inf,'Kappa',naturalKappa); end
    release.DeltaKappa = release.Kappa-naturalKappa;
    radius = p.R+p.t/2;
    machineX = (0:p.N-1)'*p.P;
    lowerRoll = mod((1:p.N)',2)==1;
    machineY = radius-linspace(p.I_in,p.I_out,p.N)';
    machineY(lowerRoll) = -radius;
    extent = max(p.P,radius);
    spanX = [-extent;machineX;machineX(end)+extent];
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

    % Prima si verifica la parabola naturale con quota/pendenza libere.
    % Solo questo caso puo' conservare il materiale senza alcun contatto.
    [height,slope,freeVerified,~,~,freeIterations] = ...
        fitFreePath(naturalKappa,machineX,machineY,radius,lowerRoll);
    center = mean(machineX);
    delta = nodes(1)-center;
    q = [height+slope*delta+naturalKappa*delta^2/2; ...
         p.P*(slope+naturalKappa*delta); preferred];
    if freeVerified && ~isfinite(release.X)
        geometry = makeResult(q,mesh,spanX,p,machineX,machineY,lowerRoll, ...
            radius,release,[],[],[],true,0,freeIterations);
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
    lambda = [];
    converged = false;
    residual = inf;
    totalIterations = 0;
    for refinement = 1:14
        [A,b] = contactConstraints(locations,rolls,mesh,p,machineX, ...
            machineY,lowerRoll,radius,release);
        [q,lambda,solved,residual,iterations] = contactQuadraticProgram(H,f,A,b,q);
        totalIterations = totalIterations+iterations;
        if ~solved, break; end
        [clearance,criticalX] = checkClearance(q,mesh,p,machineX,machineY,radius,release);
        bad = find(clearance < -2e-6);
        if isempty(bad)
            converged = true;
            break;
        end
        added = false;
        for roll = bad'
            if ~any(rolls==roll & abs(locations-criticalX(roll))<1e-8*p.P)
                locations(end+1,1) = criticalX(roll); %#ok<AGROW>
                rolls(end+1,1) = roll; %#ok<AGROW>
                added = true;
            end
        end
        if ~added, break; end
    end
    geometry = makeResult(q,mesh,spanX,p,machineX,machineY,lowerRoll, ...
        radius,release,locations,rolls,lambda,converged,residual,totalIterations);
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

function [q,lambda,converged,residual,iterations] = contactQuadraticProgram(H,f,A,b,q)
% Metodo primal-dual a punto interno, predittore/correttore di Mehrotra.
% A*q-b>=0. I vincoli alle diverse ascisse eliminano i due modi rigidi:
% H+A'*diag(lambda/slack)*A e' definita positiva anche con H semidefinita.
    count = numel(b);
    slack = max(1,A*q-b);
    lambda = ones(count,1);
    converged = false;
    residual = inf;
    % La verifica indipendente sui cerchi e' a 2e-6 mm. Una soglia KKT
    % molto piu' stretta rende fragile Cholesky sui vincoli quasi coincidenti
    % senza migliorare la geometria. La soglia interna di 1e-6 e' seguita
    % sempre dalla verifica geometrica indipendente, anche dopo lo scarico.
    tolerance = 1e-6;
    scale = max(1,norm(f,inf));
    % H ha due modi rigidi: fattorizziamo solo la parte delle curvature.
    % QR della matrice impilata evita di formare A'*D*A: vicino al contatto
    % D puo' essere enorme e la somma farebbe perdere la rigidezza elastica.
    energyFactor = [zeros(size(H,1)-2,2),chol(H(3:end,3:end))];
    for iterations = 1:80
        primal = A*q-b-slack;
        dual = H*q+f-A'*lambda;
        mu = (slack'*lambda)/count;
        residual = max([norm(primal,inf),norm(dual,inf)/scale,mu]);
        if residual < tolerance
            converged = true;
            break;
        end
        ratio = lambda./slack;
        stacked = [energyFactor;sqrt(ratio).*A];
        if any(~isfinite(stacked(:))), break; end
        [~,factor] = qr(stacked,0);
        if rcond(factor)<eps, break; end
        [~,ds,dl] = direction(slack.*lambda);
        stepPrimal = positiveStep(slack,ds,1);
        stepDual = positiveStep(lambda,dl,1);
        muAffine = ((slack+stepPrimal*ds)'*(lambda+stepDual*dl))/count;
        centering = min(1,max(0,(muAffine/mu)^3));
        correction = slack.*lambda+ds.*dl-centering*mu;
        [dq,ds,dl] = direction(correction);
        stepPrimal = positiveStep(slack,ds,0.995);
        stepDual = positiveStep(lambda,dl,0.995);
        q = q+stepPrimal*dq;
        slack = slack+stepPrimal*ds;
        lambda = lambda+stepDual*dl;
        if any(~isfinite([q;slack;lambda])) || any(slack<=0) || any(lambda<=0), break; end
    end

    function [dq,ds,dl] = direction(complementarity)
        rhs = -dual-A'*((complementarity+lambda.*primal)./slack);
        dq = factor\(factor'\rhs);
        ds = A*dq+primal;
        dl = -(complementarity+lambda.*ds)./slack;
    end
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

function geometry = makeResult(q,mesh,spanX,p,machineX,machineY,lowerRoll,radius, ...
    release,locations,rolls,lambda,converged,residual,iterations)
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
    samples = [];
    for h = 1:numel(spanX)-1
        span = linspace(spanX(h),spanX(h+1),51)';
        if h>1, span=span(2:end); end
        samples = [samples;span]; %#ok<AGROW>
    end
    % Includere il contatto finale evita di scaricare a un campione vicino.
    samples = unique([samples;mesh.X;contactX(active)]);
    [y,slope,kappa] = evaluateCurve(samples,q,mesh,p,release);
    geometry = struct('X',samples,'Y',y,'Slope',slope,'Kappa',kappa, ...
        'Span_X',spanX,'Node_X',mesh.X,'Node_Curvature',q(3:end)/p.P^2, ...
        'Machine_X',machineX,'Machine_Y',machineY,'Active',active, ...
        'Contact_X',contactX,'Contact_Y',contactY,'Contact_Slope',contactSlope, ...
        'Reaction',reaction,'Reaction_Moment',reactionMoment,'Minimum_Clearance',clearance, ...
        'Converged',converged && all(clearance>=-3e-6), ...
        'Residual',residual,'Iterations',iterations,'Release',release);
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
