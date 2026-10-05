function [particular,nullBasis,Hreduced,freduced,freeCoordinates,clampBasis] = ...
    clampReducedProblem(mesh,p,preferred,release)
%CLAMPREDUCEDPROBLEM Impone i quattro incastri prima del contatto.
% Ingresso: mesh geometrica, parametri in mm/MPa, curvature scalate con P^2.
% Uscita: q = particular + nullBasis*coordinates soddisfa quota/pendenza
% ai due capi; Hreduced e freduced descrivono la stessa energia nel
% sottospazio ammissibile. Nessuna penalizzazione numerica degli incastri.
% Riduce esattamente y=0 e P*theta=0 ai due estremi. Le due incognite
% rigide sono fissate al capo sinistro; due combinazioni delle curvature
% nodali sono fissate al capo destro. Nel sottospazio rimanente l'energia
% elastica ha Hessiana definita positiva, indipendentemente dai contatti.
    [leftY,leftSlope] = rollcontact.basisAt(mesh.X(1),mesh,p.P);
    [rightY,rightSlope] = rollcontact.basisAt(mesh.X(end),mesh,p.P);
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
