function field = numericField(app, parent, label, value, positive)
    uilabel(parent, 'Text', label);
    field = uieditfield(parent, 'numeric', 'Value', value, 'Limits', [0 Inf], ...
        'ValueChangedFcn', @(~, ~) app.onInputChange());
    if positive, field.LowerLimitInclusive = 'off'; end
end
