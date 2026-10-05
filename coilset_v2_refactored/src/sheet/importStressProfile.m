function [sigma, diagnostics] = importStressProfile(samples, thickness, width)
%IMPORTSTRESSPROFILE Importa colonne z [mm], sigma_x [MPa] senza riequilibrarle.
%   La coordinata e' centrata nello spessore, dalla faccia -t/2 alla +t/2.
%   Non ordiniamo, estrapoliamo o correggiamo tacitamente i dati misurati.
if nargin < 3, width = 1; end
validateattributes(thickness, {'numeric'}, {'real','finite','scalar','positive'});
if ~isnumeric(samples) || ~isreal(samples) || size(samples,2) ~= 2 || ...
        size(samples,1) < 2 || any(~isfinite(samples(:)))
    error('Coilset:InvalidStressProfile', ...
        'Il profilo deve avere almeno due righe finite: z [mm], sigma_x [MPa].');
end
zInput = double(samples(:,1));
if any(diff(zInput) <= 0)
    error('Coilset:InvalidStressProfile', ...
        'Le coordinate z devono essere crescenti e senza duplicati.');
end
coordinateTolerance = 1e-9*max(1, thickness);
if abs(zInput(1)+thickness/2) > coordinateTolerance || ...
        abs(zInput(end)-thickness/2) > coordinateTolerance
    error('Coilset:InvalidStressProfile', ...
        'Il profilo deve coprire esattamente le facce z=-t/2 e z=+t/2.');
end
% Accettiamo il solo arrotondamento numerico delle coordinate di faccia.
zInput([1 end]) = [-thickness/2; thickness/2];
z = linspace(-thickness/2, thickness/2, 51)';
sigma = interp1(zInput, double(samples(:,2)), z, 'linear');
diagnostics = diagnoseInitialStress(sigma, thickness, width);
if ~diagnostics.IsBalanced
    error('Coilset:UnbalancedStressProfile', ...
        ['Il profilo interpolato non descrive una lamiera libera: ', ...
        'tensione media %.6g MPa, tensione di momento %.6g MPa. ', ...
        'Verificare misura, riferimento e discretizzazione; i dati non sono stati corretti.'], ...
        diagnostics.MeanStress, diagnostics.MomentStress);
end
end
