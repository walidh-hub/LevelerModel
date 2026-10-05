function result = diagnoseInitialStress(sigma, thickness, width)
%DIAGNOSEINITIALSTRESS Risultanti e RMS con la quadratura usata dal kernel.
%   Sigma in MPa, thickness/width in mm. Force in N, Moment in N*mm.
%   MeanStress e MomentStress esprimono lo squilibrio in MPa; il secondo e'
%   la tensione superficiale della retta equivalente al momento (6*M/W/t^2).
if nargin < 3, width = 1; end
validateattributes(thickness, {'numeric'}, {'real','finite','scalar','positive'});
validateattributes(width, {'numeric'}, {'real','finite','scalar','positive'});
validateattributes(sigma, {'numeric'}, {'real','finite','vector','numel',51});
sigma = double(sigma(:));
z = linspace(-thickness/2, thickness/2, 51)';
forcePerWidth = trapz(z, sigma);
momentPerWidth = trapz(z, z.*sigma);
result.z = z;
result.RMS = sqrt(trapz(z, sigma.^2)/thickness);
result.MeanStress = forcePerWidth/thickness;
result.MomentStress = 6*momentPerWidth/thickness^2;
result.Force = width*forcePerWidth;
result.Moment = width*momentPerWidth;
result.Tolerance = 1e-7*max(1, max(abs(sigma)));
result.IsBalanced = abs(result.MeanStress) <= result.Tolerance && ...
    abs(result.MomentStress) <= result.Tolerance;
end
