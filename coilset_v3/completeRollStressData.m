function data = completeRollStressData(data, p)
%COMPLETEROLLSTRESSDATA Scarico delle sezioni ai rulli dai loro stati salvati.
% p deve essere quello del campione originale. Si usano gli stessi sigma,
% backstress e deformazione plastica campionati da Leveler_Kernel ai contatti.
% Non si ripetono la geometria, il caricamento o il calcolo degli obiettivi.
% Un risultato gia' completo viene restituito senza altri calcoli.

if ~isstruct(data) || ~isscalar(data)
    error('Leveler:InvalidRollStressData', 'data deve essere una struttura scalare.');
end
if isfield(data,'Roll_Residuals_Computed')
    computed = data.Roll_Residuals_Computed;
    if ~(islogical(computed) || isnumeric(computed)) || ~isreal(computed) || ...
            ~isscalar(computed) || ~isfinite(computed) || ~ismember(computed,[0 1])
        error('Leveler:InvalidRollStressData', 'Roll_Residuals_Computed deve essere true oppure false.');
    end
    if computed, return; end
end
p = validateLevelerParameters(p);
if ~isfield(data,'z') || ~isnumeric(data.z) || ~isreal(data.z) || ...
        ~isvector(data.z) || numel(data.z) ~= 51 || any(~isfinite(data.z(:)))
    error('Leveler:InvalidRollStressData', 'Mancano le 51 quote di spessore del campione.');
end
z = data.z(:);
expectedZ = linspace(-p.t/2,p.t/2,51)';
if any(abs(z-expectedZ)>1e-12*max(1,p.t))
    error('Leveler:InvalidRollStressData', 'Lo spessore di p non coincide con quello del campione.');
end
% Le vecchie sessioni hanno gia' lo scarico completo, ma non il nuovo flag
% o le memorie ai rulli. Non occorre ricalcolare uno stato gia' disponibile.
if ~isfield(data,'Roll_Residuals_Computed') && ...
        isfield(data,'Roll_Residuals') && isfield(data,'Roll_Unload_Converged') && ...
        isequal(size(data.Roll_Residuals),[numel(z),p.N]) && ...
        isequal(size(data.Roll_Unload_Converged),[1,p.N])
    data.Roll_Residuals_Computed = true;
    return;
end
stateFields = {'Roll_Loaded_Stress','Roll_Alpha','Roll_Eps_Pl'};
for k = 1:numel(stateFields)
    name = stateFields{k};
    if ~isfield(data,name) || ~isnumeric(data.(name)) || ~isreal(data.(name)) || ...
            ~isequal(size(data.(name)),[numel(z),p.N])
        error('Leveler:MissingRollStressState', ...
            'Manca lo stato %s con 51 fibre per ciascun rullo.',name);
    end
end
residuals = zeros(numel(z),p.N);
converged = false(1,p.N);
for roll = 1:p.N
    [residuals(:,roll),~,~,~,~,converged(roll)] = unloadSection( ...
        data.Roll_Loaded_Stress(:,roll),data.Roll_Alpha(:,roll), ...
        data.Roll_Eps_Pl(:,roll),z,p);
end
data.Roll_Residuals = residuals;
data.Roll_Unload_Converged = converged;
data.Roll_Residuals_Computed = true;
end
