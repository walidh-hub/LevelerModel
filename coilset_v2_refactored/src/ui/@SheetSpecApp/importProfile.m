function importProfile(app, samples)
    % CSV con coordinate fisiche centrate: niente extrapolazione o
    % riequilibrio implicito dei dati misurati. Sostituzione atomica.
    if ischar(samples) || (isstring(samples) && isscalar(samples))
        data = readtable(samples, 'VariableNamingRule', 'preserve');
        if ~all(ismember({'z_mm', 'sigma_MPa'}, data.Properties.VariableNames))
            error('Coilset:InvalidProfile', 'CSV headers must include z_mm and sigma_MPa.');
        end
        samples = [data.z_mm, data.sigma_MPa];
    end
    Sheet = app.readControls(false);
    sigma = importStressProfile(samples, Sheet.Geo.t, Sheet.Geo.W);
    Sheet.State.Sigma_Res = sigma;
    Sheet.Initial.ProfileType = 'sampled';
    Sheet.Initial.Coefficients = [0 0 0];
    Sheet.Initial.Source = 'measured';
    Sheet.Initial.Reference = 'free';
    app.setSheet(Sheet);
end
