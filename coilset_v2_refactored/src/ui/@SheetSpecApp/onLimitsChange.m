function onLimitsChange(app)
    lower = app.Edit_K0_Min.Value; upper = app.Edit_K0_Max.Value;
    if lower >= upper || ~isfinite(lower) || ~isfinite(upper)
        app.Edit_K0_Min.Value = app.Sld_K0.Limits(1);
        app.Edit_K0_Max.Value = app.Sld_K0.Limits(2);
        uialert(app.ControlFigure, 'Use finite limits with minimum < maximum.', 'Invalid range');
        return;
    end
    value = min(max(app.Sld_K0.Value, lower), upper);
    app.Sld_K0.Limits = [lower upper];
    app.setSliderValue(value);
    app.onInputChange();
end
