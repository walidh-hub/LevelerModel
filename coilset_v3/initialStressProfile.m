function [sigma, z, modes] = initialStressProfile(thickness, coefficients)
%INITIALSTRESSPROFILE Profili sintetici autoequilibrati sul reticolo del kernel.
%   coefficients = [A2 A3 A4] in MPa; thickness in mm.
%   Ogni modo vale 1 sulla faccia superiore. I coefficienti NON sono RMS.
%   La correzione discreta riguarda solo questi modi matematici, mai misure.

validateattributes(thickness, {'numeric'}, {'real','finite','scalar','positive'});
validateattributes(coefficients, {'numeric'}, {'real','finite','vector','numel',3});
z = linspace(-thickness/2, thickness/2, 51)';
xi = 2*z/thickness;
modes = [(3*xi.^2-1)/2, (5*xi.^3-3*xi)/2, ...
    (35*xi.^4-30*xi.^2+3)/8];
% Eliminazione delle componenti costante e lineare rispetto a trapz.
resultantMatrix = [trapz(z, ones(size(z))), trapz(z, z); ...
    trapz(z, z), trapz(z, z.^2)];
for index = 1:3
    affine = resultantMatrix \ [trapz(z, modes(:,index)); ...
        trapz(z, z.*modes(:,index))];
    modes(:,index) = modes(:,index)-affine(1)-affine(2)*z;
    modes(:,index) = modes(:,index)/modes(end,index);
end
sigma = modes*double(coefficients(:));
end
