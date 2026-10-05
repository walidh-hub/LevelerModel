function openStressWindow(app)
%OPENSTRESSWINDOW Apre la finestra delle tensioni per rullo anche prima dei risultati.
    if isempty(app.StressWindow) || ~isgraphics(app.StressWindow)
        app.StressWindow = uifigure('Name','Stress Analysis by Roller', ...
            'Position',[100 100 1100 650], ...
            'Tag','StressAnalysisByRoller','Visible',app.UIFigure.Visible);
        app.DetailWindows(end+1) = app.StressWindow;
    end
    app.refreshStressWindow();
end
