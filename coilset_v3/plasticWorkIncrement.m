function workDensity = plasticWorkIncrement(deltaPlastic, direction, oldPlastic, oldAlpha, p)
%PLASTICWORKINCREMENT Integrale firmato sigma*d(epsilon_pl) per una fibra.
% deltaPlastic e' l'incremento cumulato dq >= 0; direction*dq e' il flusso
% plastico firmato. Il risultato e' in MPa, equivalente a MJ/m^3.
% Si integra solo il ramo plastico, a partire dalla superficie di snervamento.
% Il lavoro comprende l'incrudimento; non coincide con il calore dissipato.

    workDensity = zeros(size(deltaPlastic));
    active = deltaPlastic > 0;
    if ~any(active(:)), return; end
    dq = deltaPlastic(active);
    q = oldPlastic(active);
    modelType = 1;
    if isfield(p,'ModelType'), modelType = p.ModelType; end
    if modelType == 1
        isotropicWork = (p.Sy+p.H_iso*q).*dq + 0.5*p.H_iso*dq.^2;
    else
        initialStrain = (p.Sy/p.K_hol)^(1/p.n_hol);
        before = initialStrain+q;
        after = before+dq;
        % F(q+dq)-F(q), F'=K*(eps0+q)^n. log1p/expm1 conservano
        % incrementi molto piccoli senza sottrarre due primitive quasi uguali.
        fraction = -expm1(-(p.n_hol+1)*log1p(dq./before));
        isotropicWork = p.K_hol*after.^p.n_hol .* ...
            (after/(p.n_hol+1)).*fraction;
    end
    kinematicWork = direction(active).*oldAlpha(active).*dq + ...
        0.5*p.H_kin*dq.^2;
    workDensity(active) = isotropicWork+kinematicWork;
end
