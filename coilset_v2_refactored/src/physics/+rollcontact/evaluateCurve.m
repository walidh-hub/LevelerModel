function [y,slope,kappa] = evaluateCurve(x,q,mesh,p,release)
%EVALUATECURVE Ricostruisce quota [mm], pendenza e curvatura [1/mm].
% Applica anche il raccordo di curvatura naturale descritto da release.
% release.X = Inf disabilita il raccordo; il kernel corrente usa questo caso.
    [Y,S,K] = rollcontact.basisAt(x,mesh,p.P);
    distance = max(x(:)-release.X,0);
    if isinf(release.X), distance(:) = 0; end
    deltaKappa = release.DeltaKappa;
    y = Y*q+deltaKappa*distance.^2/2;
    slope = S*q+deltaKappa*distance;
    kappa = K*q+deltaKappa*double(x(:)>release.X);
end
