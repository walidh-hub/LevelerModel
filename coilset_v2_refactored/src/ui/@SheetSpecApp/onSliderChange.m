function onSliderChange(app, value)
    if ~isfinite(value)
        app.Edit_K0_Val.Value = app.Sld_K0.Value;
        uialert(app.ControlFigure, 'Use a finite numeric value.', 'Invalid value');
        return;
    end
    app.setSliderValue(value);
    app.onInputChange();
end
