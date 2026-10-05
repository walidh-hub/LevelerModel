function [geometry,criticalX] = makeResult(q,mesh,spanX,p,machineX,machineY,lowerRoll,radius, ...
    release,locations,rolls,lambda,converged,residual,iterations,clampBasis,H,f)
%MAKERESULT Traduce la soluzione algebrica nella geometria del kernel.
% Campiona la curva, identifica i contatti, calcola le reazioni geometriche
% e conserva i residui agli incastri. Le reazioni derivano dal modello
% elastico di geometria, non dalla storia elastoplastica successiva.
    [clearance,criticalX] = rollcontact.checkClearance(q,mesh,p,machineX,machineY,radius,release);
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
                [contactY(roll),contactSlope(roll)] = rollcontact.evaluateCurve(contactX(roll),q,mesh,p,release);
            end
        end
    end
    % I moltiplicatori dei vincoli di uguaglianza completano l'equilibrio
    % del QP. Quelli delle quote sono forze; quelli di P*theta, moltiplicati
    % per P, sono momenti. Si tengono distinti dalle reazioni dei rulli.
    gradient = H*q+f;
    if ~isempty(lambda)
        [A,~] = rollcontact.contactConstraints(locations,rolls,mesh,p,machineX, ...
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
    [y,slope,kappa] = rollcontact.evaluateCurve(samples,q,mesh,p,release);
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
