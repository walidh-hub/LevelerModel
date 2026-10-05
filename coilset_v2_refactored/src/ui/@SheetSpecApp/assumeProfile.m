function assumeProfile(app, coefficients)
    % Alternativa esplicita allo scarico: K0 e' gia' una misura libera
    % e si sostituisce la vecchia tensione con una nuova ipotesi.
    if nargin < 2
        coefficients = [app.Edit_A2.Value app.Edit_A3.Value app.Edit_A4.Value];
    end
    Sheet = app.readControls(false);
    Sheet.State.Sigma_Res = initialStressProfile(Sheet.Geo.t, coefficients);
    Sheet.Initial.ProfileType = 'legendre';
    Sheet.Initial.Coefficients = coefficients;
    Sheet.Initial.Source = 'assumed';
    Sheet.Initial.Reference = 'free';
    app.setSheet(Sheet);
end
