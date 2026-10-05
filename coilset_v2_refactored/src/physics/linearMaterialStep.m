function [sigma, alpha, plasticStrain, yielded, tangent, materialConverged] = ...
    linearMaterialStep(deltaStrain, sigma, alpha, plasticStrain, p, traceFcn, traceContext)
%LINEARMATERIALSTEP Compatibilita con gli script della versione 2.
% Il nome storico copriva gia sia la legge lineare sia Hollomon/Swift.
% Per intervenire sul return mapping modificare materialStep.m; questa
% funzione conserva soltanto la firma pubblica utilizzata dagli script.
    if nargin < 6, traceFcn = []; end
    if nargin < 7 || isempty(traceContext), traceContext = struct(); end
    [sigma, alpha, plasticStrain, yielded, tangent, materialConverged] = ...
        materialStep(deltaStrain, sigma, alpha, plasticStrain, p, traceFcn, traceContext);
end
