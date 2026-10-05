function field = signedField(app, parent, label)
    uilabel(parent, 'Text', label);
    field = uieditfield(parent, 'numeric', 'Value', 0, ...
        'ValueChangedFcn', @(~, ~) app.onProfileChange());
end
