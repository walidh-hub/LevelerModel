function Sheet = normalizeSheet(inputSheet)
%NORMALIZESHEET Valida una lamiera coilset e restituisce lo schema canonico.
%   Sheet = normalizeSheet() crea una lamiera di esempio.
%   K0_Geo e' in 1/mm; tensioni e moduli sono in MPa; lunghezze in mm.
%   I profili di stato contengono 51 punti dallo spessore inferiore al superiore.
%   La memoria plastica caricata non viene ricostruita dai difetti geometrici.

if nargin == 0
    inputSheet.Mat = struct('E', 210000, 'Sy', 300, 'Rm', 450, ...
        'Model', 'Linear', 'H_iso', 1000, 'H_kin', 2000);
    inputSheet.Geo = struct('t', 6, 'W', 1500);
    inputSheet.Defects = struct('K0_Geo', -0.2e-3, 'Sig_Long', -100);
end
requireStruct(inputSheet, 'Sheet');
for name = {'Mat', 'Geo', 'Defects'}
    requireField(inputSheet, name{1}, 'Sheet');
    requireStruct(inputSheet.(name{1}), ['Sheet.' name{1}]);
end
material = inputSheet.Mat;
requireField(material, 'Model', 'Mat');
if ~(ischar(material.Model) && isrow(material.Model)) && ...
        ~(isstring(material.Model) && isscalar(material.Model))
    error('Coilset:InvalidSheet', 'Mat.Model deve essere il testo Linear.');
end
if ~strcmpi(strtrim(string(material.Model)), "Linear")
    error('Coilset:UnsupportedModel', ...
        'Sono supportati solo incrudimenti lineari isotropi e cinematici.');
end

Sheet.Mat.E = scalarField(material, 'E', 'positive', 'Mat');
Sheet.Mat.Sy = scalarField(material, 'Sy', 'positive', 'Mat');
if ~isfield(material, 'Rm'), material.Rm = 1.5 * Sheet.Mat.Sy; end
Sheet.Mat.Rm = scalarField(material, 'Rm', 'positive', 'Mat');
if Sheet.Mat.Rm < Sheet.Mat.Sy
    error('Coilset:InvalidSheet', 'Mat.Rm deve essere maggiore o uguale a Mat.Sy.');
end
Sheet.Mat.Model = 'Linear';
% P1 era il nome generico del modulo isotropo nei file della prima versione.
if ~isfield(material, 'H_iso')
    requireField(material, 'P1', 'Mat (oppure H_iso)');
    material.H_iso = material.P1;
end
if ~isfield(material, 'H_kin'), material.H_kin = 0; end
Sheet.Mat.H_iso = scalarField(material, 'H_iso', 'nonnegative', 'Mat');
Sheet.Mat.H_kin = scalarField(material, 'H_kin', 'nonnegative', 'Mat');
Sheet.Geo.t = scalarField(inputSheet.Geo, 't', 'positive', 'Geo');
Sheet.Geo.W = scalarField(inputSheet.Geo, 'W', 'positive', 'Geo');

defects = inputSheet.Defects;
% Rifiutiamo i difetti attivi: importarli come coilset darebbe risultati falsi.
unsupported = {'K_Trans_Geo', 'Sig_Trans', 'H_mm', 'I_Units'};
for index = 1:numel(unsupported)
    name = unsupported{index};
    if isfield(defects, name)
        value = scalarField(defects, name, '', 'Defects');
        if value ~= 0
            error('Coilset:UnsupportedDefect', ...
                'Il difetto %s e'' diverso da zero e non e'' supportato.', name);
        end
    end
end
% L_mm e WaveType sono metadati inerti quando H_mm = 0: non vengono esportati.
Sheet.Defects.K0_Geo = scalarField(defects, 'K0_Geo', '', 'Defects');
if ~isfield(defects, 'Sig_Long'), defects.Sig_Long = 0; end
Sheet.Defects.Sig_Long = scalarField(defects, 'Sig_Long', '', 'Defects');

state = struct();
if isfield(inputSheet, 'State')
    requireStruct(inputSheet.State, 'State');
    state = inputSheet.State;
end
Sheet.State.Sigma_Res = stateProfile(state, 'Sigma_Res');
Sheet.State.Eps_Pl_Final = stateProfile(state, 'Eps_Pl_Final');
Sheet.State.Alpha_Final = stateProfile(state, 'Alpha_Final');
if any(Sheet.State.Eps_Pl_Final < 0)
    error('Coilset:InvalidSheet', 'Eps_Pl_Final e'' la deformazione plastica cumulata e deve essere >= 0.');
end

% I vecchi generatori salvavano Sig_Long ma lasciavano vuoto lo stato.
% Il ripiego si applica solo a una lamiera senza tensione ne' memoria plastica.
virginState = all(Sheet.State.Sigma_Res == 0) && ...
    all(Sheet.State.Eps_Pl_Final == 0) && all(Sheet.State.Alpha_Final == 0);
if virginState && Sheet.Defects.Sig_Long ~= 0
    Sheet.State.Sigma_Res = linspace(-1, 1, 51)' * Sheet.Defects.Sig_Long;
end
% Non esportiamo uno stato che il primo incremento del kernel dovrebbe
% correggere senza una deformazione imposta. Il limite include la memoria.
yieldRadius = Sheet.Mat.Sy + Sheet.Mat.H_iso * Sheet.State.Eps_Pl_Final;
relativeStress = abs(Sheet.State.Sigma_Res - Sheet.State.Alpha_Final);
tolerance = 1e-8 * max(1, Sheet.Mat.Sy);
if any(relativeStress > yieldRadius + tolerance)
    error('Coilset:InvalidSheet', ...
        'Lo stato iniziale supera lo snervamento: |sigma-alpha| > Sy + H_iso*eps_pl.');
end
end

function requireStruct(value, label)
if ~isstruct(value) || ~isscalar(value)
    error('Coilset:InvalidSheet', '%s deve essere una struttura scalare.', label);
end
end

function requireField(value, name, label)
if ~isfield(value, name)
    error('Coilset:InvalidSheet', 'Manca il campo %s.%s.', label, name);
end
end

function value = scalarField(source, name, rule, label)
requireField(source, name, label);
value = source.(name);
if ~isnumeric(value) || ~isreal(value) || ~isscalar(value) || ~isfinite(value)
    error('Coilset:InvalidSheet', '%s.%s deve essere un numero reale finito.', label, name);
end
if (strcmp(rule, 'positive') && value <= 0) || ...
        (strcmp(rule, 'nonnegative') && value < 0)
    error('Coilset:InvalidSheet', '%s.%s non rispetta il limite %s.', label, name, rule);
end
value = double(value);
end

function values = stateProfile(state, name)
if ~isfield(state, name)
    values = zeros(51, 1);
    return;
end
values = state.(name);
if ~isnumeric(values) || ~isreal(values) || ~isvector(values) || ...
        numel(values) ~= 51 || any(~isfinite(values(:)))
    error('Coilset:InvalidSheet', 'State.%s deve contenere 51 numeri reali finiti.', name);
end
values = double(values(:));
end
