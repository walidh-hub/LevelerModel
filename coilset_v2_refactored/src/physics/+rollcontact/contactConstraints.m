function [A,b] = contactConstraints(x,rolls,mesh,p,machineX,machineY,lowerRoll,radius,release)
%CONTACTCONSTRAINTS Assembla le disuguaglianze A*q >= b.
% Ogni coppia x/rolls identifica un punto di controllo su un rullo.
% La direzione dipende dal banco: il raggio effettivo e R+t/2 [mm],
% perche la curva descrive la linea media della lamiera.
    [Y,~,~] = rollcontact.basisAt(x,mesh,p.P);
    direction = 2*double(lowerRoll(rolls))-1;
    offset = x-machineX(rolls);
    boundary = machineY(rolls)+direction.*sqrt(max(0,radius^2-offset.^2));
    distance = max(x-release.X,0);
    if isinf(release.X), distance(:) = 0; end
    correction = release.DeltaKappa*distance.^2/2;
    A = direction.*Y;
    b = direction.*(boundary-correction);
end
