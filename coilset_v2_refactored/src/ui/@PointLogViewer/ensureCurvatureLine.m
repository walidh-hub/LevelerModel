function ensureCurvatureLine(app)
    % plot(ax,[],[]) puo' restituire un array di handle vuoto. Il
    % costruttore della linea crea invece un oggetto anche in attesa.
    if isempty(app.CurvatureLine) || ~isgraphics(app.CurvatureLine)
        app.CurvatureLine = line('Parent',app.CurvatureAxes, ...
            'XData',[],'YData',[],'Color',[0 0 1], ...
            'LineWidth',1.4,'Tag','LogCurvatureLine');
    end
end
