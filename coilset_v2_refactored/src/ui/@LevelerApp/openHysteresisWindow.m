function openHysteresisWindow(app)
%OPENHYSTERESISWINDOW Apre la finestra del ciclo materiale con selezione della fibra.
    if isempty(app.HysteresisWindow) || ~isgraphics(app.HysteresisWindow)
        halfThickness = 1;
        if ~isempty(app.CurrentDetailData)
            halfThickness = app.CurrentDetailData.p.t/2;
        elseif ~isempty(app.CurrentSheetData)
            halfThickness = app.CurrentSheetData.Geo.t/2;
        end
        app.HysteresisWindow = uifigure('Name','Interactive Hysteresis Cycle', ...
            'Position',[150 150 850 600], ...
            'Tag','HardeningCycle','Visible',app.UIFigure.Visible);
        app.DetailWindows(end+1) = app.HysteresisWindow;
        gl = uigridlayout(app.HysteresisWindow,[3 1]);
        gl.RowHeight = {'1x',24,60};
        app.HysteresisAxes = uiaxes(gl);
        app.HysteresisLabel = uilabel(gl, ...
            'Text','Fiber position through thickness [mm]');
        app.HysteresisSlider = uislider(gl, ...
            'Limits',[-halfThickness halfThickness],'Value',halfThickness, ...
            'ValueChangedFcn',@(~,~) app.drawHysteresisFiber());
    end
    app.refreshHysteresisWindow();
end
