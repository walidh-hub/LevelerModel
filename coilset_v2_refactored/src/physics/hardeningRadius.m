function [radius, slope] = hardeningRadius(plasticStrain, p)
%HARDENINGRADIUS Raggio isotropo e derivata rispetto a eps_pl [MPa].
% La deformazione plastica e' cumulata e non negativa. H_kin trasla il
% centro della superficie di snervamento ed e' gestito separatamente.

    modelType = 1;
    if isfield(p,'ModelType'), modelType = p.ModelType; end
    switch modelType
        case 1
            radius = p.Sy + p.H_iso*plasticStrain;
            slope = p.H_iso*ones(size(plasticStrain));
        case 2
            % Hollomon traslato (forma di Swift): R(0) = Sy e nessun salto
            % fra ramo elastico e plastico. eps0 non e' un input libero.
            initialStrain = (p.Sy/p.K_hol)^(1/p.n_hol);
            if ~isfinite(initialStrain) || initialStrain <= 0
                error('Leveler:InvalidParameter', ...
                    'K_hol e n_hol producono una deformazione iniziale non rappresentabile.');
            end
            totalStrain = initialStrain + plasticStrain;
            radius = p.K_hol*totalStrain.^p.n_hol;
            slope = p.K_hol*p.n_hol*totalStrain.^(p.n_hol-1);
        otherwise
            error('Leveler:UnsupportedModel','Modello di incrudimento non supportato.');
    end
    if any(~isfinite(radius(:))) || any(~isfinite(slope(:)))
        error('Leveler:InvalidParameter', ...
            'I parametri di incrudimento producono un raggio o una tangente non finita.');
    end
end
