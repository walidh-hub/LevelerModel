function [q,lambda,converged,residual,iterations,stopReason] = ...
    contactQuadraticProgram(H,f,A,b,q,traceFcn,refinement)
%CONTACTQUADRATICPROGRAM Risolve il contatto nel sottospazio degli incastri.
% Minimizza 0.5*q'*H*q + f'*q con A*q >= b. Restituisce moltiplicatori,
% residuo KKT e motivo di arresto; la distanza geometrica viene verificata
% separatamente da checkClearance. traceFcn e opzionale e osserva le iterazioni.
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

function emitContactTrace(traceFcn,event)
    if ~isempty(traceFcn), traceFcn(event); end
end
