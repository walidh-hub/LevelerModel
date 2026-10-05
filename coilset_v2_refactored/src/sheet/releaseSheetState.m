function [Sheet, report] = releaseSheetState(Sheet)
%RELEASESHEETSTATE Scarico esplicito di uno stato vincolato a forza/momento nulli.
%   Lo scarico modifica la curvatura e, se necessario, la memoria plastica.
%   Non e' una semplice correzione o proiezione del vettore delle tensioni.
Sheet = normalizeSheet(Sheet);
report.Initial = diagnoseInitialStress(Sheet.State.Sigma_Res, Sheet.Geo.t, Sheet.Geo.W);
report.DeltaKappa = 0;
report.AxialStrain = 0;
report.Iterations = 0;
if strcmp(Sheet.Initial.Reference, 'free')
    report.Final = report.Initial;
    return;
end
p = struct('t', Sheet.Geo.t, 'E', Sheet.Mat.E, 'Sy', Sheet.Mat.Sy, ...
    'H_iso', Sheet.Mat.H_iso, 'H_kin', Sheet.Mat.H_kin, 'ModelType', 1);
if strcmp(Sheet.Mat.Model, 'Hollomon')
    p.ModelType = 2;
    p.K_hol = Sheet.Mat.K_hol;
    p.n_hol = Sheet.Mat.n_hol;
end
[sigma, alpha, q, deltaKappa, epsilon0, converged, residual, iterations] = ...
    unloadSection(Sheet.State.Sigma_Res, Sheet.State.Alpha_Final, ...
    Sheet.State.Eps_Pl_Final, report.Initial.z, p);
if ~converged
    error('Coilset:ReleaseFailed', ...
        'Scarico libero non convergente (residuo %.6g MPa). Lo stato non e'' stato sostituito.', residual);
end
Sheet.State.Sigma_Res = sigma;
Sheet.State.Alpha_Final = alpha;
Sheet.State.Eps_Pl_Final = q;
Sheet.Defects.K0_Geo = Sheet.Defects.K0_Geo+deltaKappa;
Sheet.Initial.ProfileType = 'sampled';
Sheet.Initial.Coefficients = [0 0 0];
Sheet.Initial.Source = 'simulated';
Sheet.Initial.Memory = 'preserved';
Sheet.Initial.Reference = 'free';
if ~isempty(Sheet.Initial.Notes), Sheet.Initial.Notes = [Sheet.Initial.Notes, newline]; end
Sheet.Initial.Notes = [Sheet.Initial.Notes, ...
    'Explicit free release of the loaded reference; stress and plastic memory updated.'];
Sheet = normalizeSheet(Sheet);
report.Final = diagnoseInitialStress(sigma, Sheet.Geo.t, Sheet.Geo.W);
report.DeltaKappa = deltaKappa;
report.AxialStrain = epsilon0;
report.Iterations = iterations;
end
