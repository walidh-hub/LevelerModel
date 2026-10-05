function setSliderValue(app, value)
    limits = [min(app.Sld_K0.Limits(1), value), max(app.Sld_K0.Limits(2), value)];
    app.Sld_K0.Limits = limits;
    app.Sld_K0.Value = value;
    app.Sld_K0.MajorTicks = linspace(limits(1), limits(2), 3);
    app.Edit_K0_Min.Value = limits(1);
    app.Edit_K0_Max.Value = limits(2);
    app.Edit_K0_Val.Value = value;
end
