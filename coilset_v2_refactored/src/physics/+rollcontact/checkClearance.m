function [clearance,criticalX] = checkClearance(q,mesh,p,machineX,machineY,radius,release)
%CHECKCLEARANCE Distanza minima esatta delle cubiche dai cerchi dei rulli.
% clearance [mm] e negativa quando la linea media penetra il raggio
% effettivo R+t/2; criticalX [mm] individua il punto da aggiungere ai vincoli.
% Questa verifica include gli estremi e i punti stazionari di ogni tratto.
% Un segmento cubico y(u), u in [0,1], minimizza distanza^2 dove
% (x-xc)*dx/du+(y-yc)*dy/du=0: polinomio di grado cinque.
    clearance = inf(p.N,1);
    criticalX = nan(p.N,1);
    cuts = unique([mesh.X;release.X]);
    cuts = cuts(isfinite(cuts) & cuts>=mesh.X(1) & cuts<=mesh.X(end));
    for h = 1:numel(cuts)-1
        x0 = cuts(h); L = cuts(h+1)-x0;
        [~,~,k0] = rollcontact.evaluateCurve(x0+min(1e-8*L,1e-8),q,mesh,p,release);
        [~,~,k1] = rollcontact.evaluateCurve(cuts(h+1)-min(1e-8*L,1e-8),q,mesh,p,release);
        [y0,s0,~] = rollcontact.evaluateCurve(x0,q,mesh,p,release);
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
