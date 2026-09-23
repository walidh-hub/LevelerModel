function [sigma, alpha, plasticStrain, yielded, tangent] = ...
    linearMaterialStep(deltaStrain, sigma, alpha, plasticStrain, p)
% LINEARMATERIALSTEP Return mapping uniaxiale con incrudimento misto lineare.
% Sy, E, H_iso, H_kin, sigma e alpha sono espressi in MPa.
% plasticStrain e' cumulata e non negativa, non e' deformazione assiale netta.
% H_iso = 0 disabilita l'isotropo; H_kin = 0 disabilita il cinematico.
% Gli ingressi vettoriali hanno la stessa forma. Il kernel li valida a monte.

    trialStress = sigma + p.E * deltaStrain;
    relativeStress = trialStress - alpha;
    yieldRadius = p.Sy + p.H_iso * plasticStrain;
    excess = abs(relativeStress) - yieldRadius;
    yielded = excess > 0;

    plasticIncrement = max(excess, 0) / (p.E + p.H_iso + p.H_kin);
    direction = sign(relativeStress);
    sigma = trialStress - p.E * plasticIncrement .* direction;
    alpha = alpha + p.H_kin * plasticIncrement .* direction;
    plasticStrain = plasticStrain + plasticIncrement;

    tangent = p.E * ones(size(sigma));
    tangent(yielded) = p.E * (p.H_iso + p.H_kin) / ...
        (p.E + p.H_iso + p.H_kin);
end
