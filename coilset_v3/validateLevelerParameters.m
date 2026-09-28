function p = validateLevelerParameters(p)
% VALIDATELEVELERPARAMETERS Controlla e normalizza gli ingressi del kernel.
% Unita': lunghezze mm, curvature 1/mm, tensioni/moduli MPa (= N/mm^2).
% Lo stato iniziale usa 51 campioni equispaziati da -t/2 a +t/2.

    if ~isstruct(p) || ~isscalar(p)
        error('Leveler:InvalidParameter', 'p deve essere una struttura scalare.');
    end
    required = {'N','P','R','I_in','I_out','t','W','E','Sy', ...
                'H_iso','H_kin','K0','Rm'};
    for k = 1:numel(required)
        name = required{k};
        if ~isfield(p, name)
            error('Leveler:MissingParameter', 'Parametro obbligatorio assente: %s.', name);
        end
        value = p.(name);
        if ~isnumeric(value) || ~isreal(value) || ~isscalar(value) || ~isfinite(value)
            error('Leveler:InvalidParameter', '%s deve essere uno scalare reale finito.', name);
        end
        p.(name) = double(value);
    end
    positive = {'P','R','t','W','E','Sy','Rm'};
    for k = 1:numel(positive)
        if p.(positive{k}) <= 0
            error('Leveler:InvalidParameter', '%s deve essere positivo.', positive{k});
        end
    end
    if p.N < 3 || p.N ~= fix(p.N)
        error('Leveler:InvalidParameter', 'N deve essere un intero maggiore o uguale a 3.');
    end
    % Le chiamate e le sessioni precedenti non specificavano le estensioni.
    % Per compatibilita' si usa un passo come valore predefinito.
    for name = {'L_before','L_after'}
        field = name{1};
        if ~isfield(p,field), p.(field) = p.P; end
        value = p.(field);
        if ~isnumeric(value) || ~isreal(value) || ~isscalar(value) || ...
                ~isfinite(value) || value <= 0
            error('Leveler:InvalidParameter', ...
                '%s deve essere una lunghezza positiva e finita [mm].',field);
        end
        p.(field) = double(value);
    end
    if p.H_iso < 0 || p.H_kin < 0
        error('Leveler:InvalidParameter', 'H_iso e H_kin devono essere non negativi.');
    end
    if p.Rm < p.Sy
        error('Leveler:InvalidParameter', 'Rm deve essere maggiore o uguale a Sy.');
    end
    if ~isfield(p, 'ModelType'), p.ModelType = 1; end
    if ~isnumeric(p.ModelType) || ~isreal(p.ModelType) || ...
            ~isscalar(p.ModelType) || ~isfinite(p.ModelType) || ...
            ~ismember(p.ModelType, [1 2])
        error('Leveler:UnsupportedModel', ...
            'ModelType deve essere 1 (Linear) o 2 (Hollomon).');
    end
    p.ModelType = double(p.ModelType);
    if p.ModelType == 2
        for name = {'K_hol', 'n_hol'}
            field = name{1};
            if ~isfield(p, field)
                error('Leveler:MissingParameter', 'Parametro obbligatorio assente: %s.', field);
            end
            value = p.(field);
            if ~isnumeric(value) || ~isreal(value) || ~isscalar(value) || ...
                    ~isfinite(value) || value <= 0
                error('Leveler:InvalidParameter', '%s deve essere positivo e finito.', field);
            end
            p.(field) = double(value);
        end
        if p.n_hol > 1
            error('Leveler:InvalidParameter', 'n_hol deve essere minore o uguale a 1.');
        end
        if p.H_iso ~= 0
            error('Leveler:InvalidParameter', ...
                'H_iso deve essere 0 per il modello Hollomon.');
        end
    end

    stateFields = {'Initial_Sigma','Initial_Alpha','Initial_Eps_Pl'};
    for k = 1:numel(stateFields)
        name = stateFields{k};
        if ~isfield(p, name)
            p.(name) = zeros(51, 1);
        end
        value = p.(name);
        if ~isnumeric(value) || ~isreal(value) || ~isvector(value) || ...
                numel(value) ~= 51 || any(~isfinite(value(:)))
            error('Leveler:InvalidParameter', '%s deve contenere 51 valori reali finiti.', name);
        end
        p.(name) = double(value(:));
    end
    if any(p.Initial_Eps_Pl < 0)
        error('Leveler:InvalidParameter', 'Initial_Eps_Pl e'' la deformazione plastica cumulata: deve essere non negativa.');
    end
    if ~isfield(p, 'Initial_Kappa')
        p.Initial_Kappa = p.K0;
    end
    if ~isnumeric(p.Initial_Kappa) || ~isreal(p.Initial_Kappa) || ...
            ~isscalar(p.Initial_Kappa) || ~isfinite(p.Initial_Kappa)
        error('Leveler:InvalidParameter', 'Initial_Kappa deve essere una curvatura reale finita [1/mm].');
    end
    initialRadius = hardeningRadius(p.Initial_Eps_Pl, p);
    if any(abs(p.Initial_Sigma - p.Initial_Alpha) > initialRadius + 1e-8 * max(1, p.Sy))
        error('Leveler:InvalidInitialState', ...
            'Lo stato iniziale supera la superficie di snervamento del materiale.');
    end
end
