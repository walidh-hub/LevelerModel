function unit = fieldUnit(~, name)
    % Solo unita' esplicite nel nome o inequivocabili (X/Z).
    lowerName = lower(name);
    if endsWith(lowerName, '_mpa') || endsWith(lowerName, 'mpa')
        unit = 'MPa';
    elseif contains(lowerName, 'kappa') || ...
            contains(lowerName, 'curvature') || ...
            endsWith(lowerName, '_per_mm')
        unit = '1/mm';
    elseif endsWith(lowerName, '_mm') || endsWith(lowerName, 'mm') || ...
            any(strcmp(lowerName, {'x', 'z', 'context.x', 'context.z'}))
        unit = 'mm';
    else
        unit = '';
    end
end
