function [sigma, alpha, plasticStrain, yielded, tangent] = ...
    linearMaterialStep(deltaStrain, sigma, alpha, plasticStrain, p)
% LINEARMATERIALSTEP Return mapping uniaxiale isotropo/cinematico.
% Sy, E, H_iso, H_kin, sigma e alpha sono espressi in MPa.
% plasticStrain e' cumulata e non negativa, non e' deformazione assiale netta.
% H_iso = 0 disabilita l'isotropo; H_kin = 0 disabilita il cinematico.
% Gli ingressi vettoriali hanno la stessa forma. Il kernel li valida a monte.

    trialStress = sigma + p.E * deltaStrain;
    relativeStress = trialStress - alpha;
    modelType = 1;
    if isfield(p,'ModelType'), modelType = p.ModelType; end
    [yieldRadius,~] = hardeningRadius(plasticStrain,p);
    excess = abs(relativeStress) - yieldRadius;
    yielded = excess > 0;

    if modelType == 1
        plasticIncrement = max(excess, 0) / (p.E + p.H_iso + p.H_kin);
    else
        % Per la legge di potenza il modulo isotropo varia con la deformazione
        % plastica. Risolviamo il moltiplicatore con Newton salvaguardato
        % nell'intervallo [0, excess/(E+H_kin)], dove la radice e' unica.
        plasticIncrement = zeros(size(excess));
        active = find(yielded);
        if ~isempty(active)
            oldPlastic = plasticStrain(active);
            oldRadius = yieldRadius(active);
            drivingForce = excess(active);
            elasticKinematic = p.E+p.H_kin;
            lower = zeros(size(drivingForce));
            upper = drivingForce/elasticKinematic;
            increment = upper/2;
            for iteration = 1:60
                [radius,slope] = hardeningRadius(oldPlastic+increment,p);
                residual = elasticKinematic*increment+radius-oldRadius-drivingForce;
                done = abs(residual) <= 1e-10*max(1,p.Sy);
                if all(done), break; end
                upper(residual>0 & ~done) = increment(residual>0 & ~done);
                lower(residual<=0 & ~done) = increment(residual<=0 & ~done);
                next = increment-residual./(elasticKinematic+slope);
                midpoint = (lower+upper)/2;
                outside = ~isfinite(next) | next<=lower | next>=upper;
                next(outside) = midpoint(outside);
                increment(~done) = next(~done);
            end
            plasticIncrement(active) = increment;
        end
    end
    direction = sign(relativeStress);
    sigma = trialStress - p.E * plasticIncrement .* direction;
    alpha = alpha + p.H_kin * plasticIncrement .* direction;
    plasticStrain = plasticStrain + plasticIncrement;

    [~,isotropicSlope] = hardeningRadius(plasticStrain,p);
    tangent = p.E * ones(size(sigma));
    tangent(yielded) = p.E * (isotropicSlope(yielded) + p.H_kin) ./ ...
        (p.E + isotropicSlope(yielded) + p.H_kin);
end
