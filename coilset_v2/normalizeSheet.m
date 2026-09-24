function Sheet = normalizeSheet(inputSheet)
%NORMALIZESHEET Valida una lamiera coilset e restituisce lo schema canonico.
%   Sheet = normalizeSheet() crea una lamiera libera, priva di stress per ipotesi.
%   K0_Geo e' in 1/mm; tensioni e moduli sono in MPa; lunghezze in mm.
%   I profili di stato contengono 51 punti dallo spessore inferiore al superiore.
%   La memoria plastica caricata non viene ricostruita dai difetti geometrici.

if nargin == 0
    inputSheet.Mat = struct('E', 210000, 'Sy', 300, 'Rm', 450, ...
        'Model', 'Linear', 'H_iso', 1000, 'H_kin', 2000);
    inputSheet.Geo = struct('t', 6, 'W', 1500);
    inputSheet.Defects = struct('K0_Geo', -0.2e-3, 'Sig_Long', 0);
    inputSheet.Initial = struct('Source', 'assumed');
end
requireStruct(inputSheet, 'Sheet');
if isfield(inputSheet, 'SchemaVersion') && ...
        (~isnumeric(inputSheet.SchemaVersion) || ~isscalar(inputSheet.SchemaVersion) || ...
        ~ismember(inputSheet.SchemaVersion, [1 2 3]))
    error('Coilset:InvalidSheet', 'Versione dello schema lamiera non supportata.');
end
Sheet.SchemaVersion = 3;
for name = {'Mat', 'Geo', 'Defects'}
    requireField(inputSheet, name{1}, 'Sheet');
    requireStruct(inputSheet.(name{1}), ['Sheet.' name{1}]);
end
material = inputSheet.Mat;
requireField(material, 'Model', 'Mat');
if ~(ischar(material.Model) && isrow(material.Model)) && ...
        ~(isstring(material.Model) && isscalar(material.Model))
    error('Coilset:InvalidSheet', 'Mat.Model deve essere il testo Linear o Hollomon.');
end
model = strtrim(string(material.Model));
if ~strcmpi(model, "Linear") && ~strcmpi(model, "Hollomon")
    error('Coilset:UnsupportedModel', ...
        'Sono supportati solo gli incrudimenti Linear e Hollomon.');
end

Sheet.Mat.E = scalarField(material, 'E', 'positive', 'Mat');
Sheet.Mat.Sy = scalarField(material, 'Sy', 'positive', 'Mat');
if ~isfield(material, 'Rm'), material.Rm = 1.5 * Sheet.Mat.Sy; end
Sheet.Mat.Rm = scalarField(material, 'Rm', 'positive', 'Mat');
if Sheet.Mat.Rm < Sheet.Mat.Sy
    error('Coilset:InvalidSheet', 'Mat.Rm deve essere maggiore o uguale a Mat.Sy.');
end
if strcmpi(model, "Linear")
    Sheet.Mat.Model = 'Linear';
    % P1 era il nome generico del modulo isotropo nei file della prima versione.
    if ~isfield(material, 'H_iso')
        requireField(material, 'P1', 'Mat (oppure H_iso)');
        material.H_iso = material.P1;
    end
    Sheet.Mat.H_iso = scalarField(material, 'H_iso', 'nonnegative', 'Mat');
else
    Sheet.Mat.Model = 'Hollomon';
    Sheet.Mat.K_hol = scalarField(material, 'K_hol', 'positive', 'Mat');
    Sheet.Mat.n_hol = scalarField(material, 'n_hol', 'positive', 'Mat');
    if Sheet.Mat.n_hol > 1
        error('Coilset:InvalidSheet', 'Mat.n_hol deve essere minore o uguale a 1.');
    end
    % La parte isotropa e' definita da K_hol e n_hol: H_iso non si somma.
    if isfield(material, 'H_iso') && scalarField(material, 'H_iso', 'nonnegative', 'Mat') ~= 0
        error('Coilset:InvalidSheet', 'Mat.H_iso deve essere 0 quando Mat.Model e'' Hollomon.');
    end
    Sheet.Mat.H_iso = 0;
end
if ~isfield(material, 'H_kin'), material.H_kin = 0; end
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
legacySurfaceStress = scalarField(defects, 'Sig_Long', '', 'Defects');

state = struct();
if isfield(inputSheet, 'State')
    requireStruct(inputSheet.State, 'State');
    state = inputSheet.State;
end
hasStress = isfield(state, 'Sigma_Res');
Sheet.State.Sigma_Res = stateProfile(state, 'Sigma_Res');
Sheet.State.Eps_Pl_Final = stateProfile(state, 'Eps_Pl_Final');
Sheet.State.Alpha_Final = stateProfile(state, 'Alpha_Final');
if any(Sheet.State.Eps_Pl_Final < 0)
    error('Coilset:InvalidSheet', 'Eps_Pl_Final e'' la deformazione plastica cumulata e deve essere >= 0.');
end

hasMemory = any(Sheet.State.Eps_Pl_Final ~= 0) || any(Sheet.State.Alpha_Final ~= 0);
isLegacy = ~isfield(inputSheet, 'Initial');
if isLegacy
    % Il vecchio generatore salvava vettori nulli anche con Sig_Long attivo.
    % Conserviamo quella interpretazione SOLO nei file senza schema Initial;
    % nello schema nuovo un vettore presente, anche nullo, prevale sempre.
    if all(Sheet.State.Sigma_Res == 0) && ~hasMemory
        Sheet.State.Sigma_Res = linspace(-1, 1, 51)'*legacySurfaceStress;
    end
    initial = struct('Source', 'legacy', 'ProfileType', 'sampled');
    if hasMemory, initial.Memory = 'preserved'; end
    legacyDiagnostics = diagnoseInitialStress(Sheet.State.Sigma_Res, Sheet.Geo.t);
    if ~legacyDiagnostics.IsBalanced, initial.Reference = 'legacy-loaded'; end
else
    requireStruct(inputSheet.Initial, 'Initial');
    initial = inputSheet.Initial;
end
Sheet.Initial.ProfileType = textChoice(initial, 'ProfileType', 'zero', ...
    {'zero','legendre','sampled'});
if ~isfield(initial, 'Coefficients'), initial.Coefficients = [0 0 0]; end
coefficients = initial.Coefficients;
if ~isnumeric(coefficients) || ~isreal(coefficients) || numel(coefficients) ~= 3 || ...
        ~isvector(coefficients) || any(~isfinite(coefficients(:)))
    error('Coilset:InvalidSheet', 'Initial.Coefficients deve contenere [A2 A3 A4] in MPa.');
end
Sheet.Initial.Coefficients = double(coefficients(:)');
Sheet.Initial.Source = textChoice(initial, 'Source', 'assumed', ...
    {'assumed','measured','simulated','legacy'});
Sheet.Initial.Process = textChoice(initial, 'Process', 'unspecified', ...
    {'unspecified','hot-rolled','cold-rolled'});
Sheet.Initial.Memory = textChoice(initial, 'Memory', 'as-received', ...
    {'as-received','preserved'});
Sheet.Initial.Reference = textChoice(initial, 'Reference', 'free', ...
    {'free','legacy-loaded'});
if ~isfield(initial, 'Notes'), initial.Notes = ''; end
Sheet.Initial.Notes = textValue(initial.Notes, 'Initial.Notes');
if hasMemory && strcmp(Sheet.Initial.Memory, 'as-received')
    error('Coilset:InvalidSheet', ...
        ['La memoria plastica non e'' nulla. Impostare Initial.Memory=preserved ', ...
        'oppure azzerarla esplicitamente come nuova ipotesi di materiale ricevuto.']);
end
if ~hasStress && ~isLegacy
    switch Sheet.Initial.ProfileType
        case 'legendre'
            Sheet.State.Sigma_Res = initialStressProfile(Sheet.Geo.t, Sheet.Initial.Coefficients);
        case 'sampled'
            error('Coilset:InvalidSheet', 'Un profilo sampled richiede State.Sigma_Res.');
    end
end
% Lo stato e' autorevole anche quando i metadati descrivono un'altra forma.
% In quel caso lo presentiamo come profilo campionato, senza cambiarlo.
if hasStress && ~strcmp(Sheet.Initial.ProfileType, 'sampled')
    expectedSigma = zeros(51,1);
    if strcmp(Sheet.Initial.ProfileType, 'legendre')
        expectedSigma = initialStressProfile(Sheet.Geo.t, Sheet.Initial.Coefficients);
    end
    shapeTolerance = 1e-10*max(1, max(abs(Sheet.State.Sigma_Res)));
    if max(abs(Sheet.State.Sigma_Res-expectedSigma)) > shapeTolerance
        Sheet.Initial.ProfileType = 'sampled';
        Sheet.Initial.Coefficients = [0 0 0];
    end
end
% Campo di compatibilita' derivato dal vettore: non e' piu' un comando.
Sheet.Defects.Sig_Long = Sheet.State.Sigma_Res(end);
% Non esportiamo uno stato che il primo incremento del kernel dovrebbe
% correggere senza una deformazione imposta. Il limite include la memoria.
hardening = struct('Sy', Sheet.Mat.Sy, 'H_iso', Sheet.Mat.H_iso, 'ModelType', 1);
if strcmp(Sheet.Mat.Model, 'Hollomon')
    hardening.ModelType = 2;
    hardening.K_hol = Sheet.Mat.K_hol;
    hardening.n_hol = Sheet.Mat.n_hol;
end
yieldRadius = hardeningRadius(Sheet.State.Eps_Pl_Final, hardening);
relativeStress = abs(Sheet.State.Sigma_Res - Sheet.State.Alpha_Final);
tolerance = 1e-8 * max(1, Sheet.Mat.Sy);
if any(relativeStress > yieldRadius + tolerance)
    error('Coilset:InvalidSheet', ...
        'Lo stato iniziale supera lo snervamento: |sigma-alpha| e'' oltre il raggio di snervamento.');
end
diagnostics = diagnoseInitialStress(Sheet.State.Sigma_Res, Sheet.Geo.t, Sheet.Geo.W);
if strcmp(Sheet.Initial.Reference, 'free') && ~diagnostics.IsBalanced
    error('Coilset:UnbalancedInitialState', ...
        ['Una lamiera libera richiede risultante e momento nulli. ', ...
        'Media %.6g MPa; tensione di momento %.6g MPa. ', ...
        'Per un vecchio stato vincolato usare lo scarico libero esplicito.'], ...
        diagnostics.MeanStress, diagnostics.MomentStress);
end
end

function value = textChoice(source, name, fallback, options)
if ~isfield(source, name), source.(name) = fallback; end
value = lower(strtrim(textValue(source.(name), ['Initial.' name])));
if ~any(strcmp(value, options))
    error('Coilset:InvalidSheet', 'Initial.%s non valido: %s.', name, value);
end
end

function value = textValue(value, label)
if ~(ischar(value) && (isrow(value) || isempty(value))) && ...
        ~(isstring(value) && isscalar(value) && ~ismissing(value))
    error('Coilset:InvalidSheet', '%s deve essere testo scalare.', label);
end
value = char(value);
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
