function refreshHysteresisWindow(app)
%REFRESHHYSTERESISWINDOW Aggiorna i controlli e i dati della finestra di isteresi.
    if isempty(app.CurrentDetailData)
        cla(app.HysteresisAxes);
        app.HysteresisGraphics = [];
        title(app.HysteresisAxes,'Waiting for a completed simulation point.');
        app.HysteresisLabel.Text = 'The material history appears when data are available.';
        app.HysteresisSlider.Enable = 'off';
        return;
    end
    halfThickness = app.CurrentDetailData.p.t/2;
    slider = app.HysteresisSlider;
    slider.Enable = 'on';
    % Il valore scelto resta fisso finche' rientra nel nuovo spessore.
    slider.Value = min(max(slider.Value,-halfThickness),halfThickness);
    slider.Limits = [-halfThickness halfThickness];
    app.drawHysteresisFiber();
end
