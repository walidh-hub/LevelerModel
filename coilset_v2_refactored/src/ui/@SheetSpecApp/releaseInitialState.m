function releaseInitialState(app)
    % Scarico fisico: possono cambiare curvatura e variabili interne.
    app.setSheet(releaseSheetState(app.getSheet()));
end
