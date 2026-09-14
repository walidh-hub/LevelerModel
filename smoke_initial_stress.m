function smoke_initial_stress()
% Verifica il recupero dei vecchi .sheet e l'uso dello stress nel kernel.
app = LevelerApp;
cleanup = onCleanup(@() close('all', 'force'));
loaded = load('new_sheet.sheet', '-mat');
sheet = loaded.Sheet;
sheet.Defects.Sig_Long = -100;
sheet.State.Sigma_Res = zeros(51, 1); % formato generato in precedenza
sheet.State.Eps_Pl_Final = zeros(51, 1);
sheet.State.Alpha_Final = zeros(51, 1);
app.CurrentSheetData = sheet;
app.Btn_Run.Enable = 'on';
app.Drop_OptMode.Value = 'RES STRESS';

app.Btn_Run.ButtonPushedFcn(app.Btn_Run, []);
dialog = findall(groot, 'Name', 'Impostazioni Simulazione');
gridPoints = findall(dialog, 'Tag', 'GridPoints');
gridPoints.Value = 2;
fitterIterations = findall(dialog, 'Tag', 'FitterIterations');
fitterIterations.Value = 0;
start = findall(dialog, 'Tag', 'StartAnalysis');
start.ButtonPushedFcn(start, []);

expected = linspace(-1, 1, 51)' * sheet.Defects.Sig_Long;
assert(isequal(app.GridResults.Base.Initial_Sigma, expected));
assert(expected(1) == 100 && expected(end) == -100);

p = app.GridResults.Base;
p.I_in = 0; p.I_out = 0;
[withStress, dataWithStress] = Leveler_Kernel_CIM(p);
p.Initial_Sigma = zeros(51, 1);
[withoutStress, dataWithoutStress] = Leveler_Kernel_CIM(p);
assert(norm(dataWithStress.Stress_History(1,:) - ...
    dataWithoutStress.Stress_History(1,:)) > 1);
assert(abs(withStress.Residual_Stress_Surface - ...
    withoutStress.Residual_Stress_Surface) > 1e-3);
fprintf('INITIAL_STRESS_OK RMS %.6g vs %.6g MPa\n', ...
    withStress.Residual_Stress_Surface, withoutStress.Residual_Stress_Surface);

app.Btn_ShowStress.ButtonPushedFcn(app.Btn_ShowStress, []);
stressWindow = findall(groot, 'Name', 'Analisi Stress per Rullo');
exitAxes = findall(stressWindow, 'Tag', 'ExitResidualStress');
exitProfile = findall(exitAxes, 'Tag', 'ExitResidualStressProfile');
assert(isscalar(exitAxes) && isscalar(exitProfile));
assert(isequal(exitProfile.XData(:), app.CurrentDetailData.Sigma_Res(:)));
assert(isequal(exitProfile.YData(:), app.CurrentDetailData.z(:)));
fprintf('EXIT_STRESS_PLOT_OK %d layers\n', numel(exitProfile.XData));
clear cleanup;
end
