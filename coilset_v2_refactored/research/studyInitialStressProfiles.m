function results = studyInitialStressProfiles(outputFigure)
%STUDYINITIALSTRESSPROFILES Studio dello stato iniziale, senza modificare l'app.
%   Eseguire dalla cartella coilset_v2_refactored:
%       addpath('research'); results = studyInitialStressProfiles();
%   Per esportare anche la figura scientifica:
%       studyInitialStressProfiles('research/initial-stress-profiles.png');
%
%   I profili sono esempi matematici, NON misure o preset caldo/freddo.
%   Si usa la stessa quadratura trapz e gli stessi 51 strati del kernel.
%   Le ampiezze dei modi sono in MPa; ogni modo vale 1 sulla faccia z=+t/2.
%   K0 e' la curvatura libera [1/mm], indipendente dal profilo autoequilibrato.

    arguments
        outputFigure (1, 1) string = ""
    end

    folder = fileparts(fileparts(mfilename('fullpath')));
    addpath(folder);
    setupCoilset();
    sheet = normalizeSheet();
    sheet.Defects.Sig_Long = 0; % Il vettore di stato rimane autorevole.
    sheet.State.Sigma_Res = zeros(51, 1);
    sheet.State.Eps_Pl_Final = zeros(51, 1);
    sheet.State.Alpha_Final = zeros(51, 1);
    machine = struct('N', 11, 'P', 90, 'R', 80, 'I_in', -6, 'I_out', -2);
    parameters = sheetToParameters(sheet, machine);
    z = linspace(-sheet.Geo.t/2, sheet.Geo.t/2, 51)';
    xi = 2*z/sheet.Geo.t;

    % I polinomi di Legendre sono equilibrati nell'integrale continuo.
    % La proiezione discreta elimina il piccolo errore introdotto da trapz.
    rawModes = [(3*xi.^2-1)/2, (5*xi.^3-3*xi)/2, ...
        (35*xi.^4-30*xi.^2+3)/8];
    modes = zeros(size(rawModes));
    for index = 1:size(rawModes, 2)
        modes(:, index) = equilibratedMode(z, rawModes(:, index));
    end

    names = ["Nessuna tensione", "P2 simmetrico", "P3 antisimmetrico", ...
        "P4 simmetrico", "Combinazione P2+P3+P4", "Lineare legacy"];
    amplitudes = [0, 0, 0; -100, 0, 0; 0, -100, 0; 0, 0, -100; ...
        -60, -30, -10; 0, 0, 0];
    profiles = modes*amplitudes';
    profiles(:, end) = -100*xi;
    caseCount = numel(names);
    emptyCase = struct('Name', "", 'InitialSigma', [], 'FinalSigma', [], ...
        'InitialRMS_MPa', 0, 'FinalRMS_MPa', 0, 'InitialMeanStress_MPa', 0, ...
        'InitialMomentPerWidth_N', 0, 'InitialCurvature_per_m', 0, ...
        'FinalCurvature_per_m', 0, 'MaxProfileChange_MPa', 0, ...
        'MaxStressDuringCycle_MPa', 0);
    cases = repmat(emptyCase, caseCount, 1);

    for index = 1:caseCount
        initialSigma = profiles(:, index);
        parameters.Initial_Sigma = initialSigma;
        [metrics, data] = Leveler_Kernel(parameters);
        assert(metrics.Converged, 'Il kernel non converge nel caso %s.', names(index));
        assert(all(data.Eps_Pl_Final == 0), ...
            'Il caso %s non e'' interamente elastico.', names(index));

        item = emptyCase;
        item.Name = names(index);
        item.InitialSigma = initialSigma;
        item.FinalSigma = data.Sigma_Res;
        item.InitialRMS_MPa = sqrt(trapz(z, initialSigma.^2)/sheet.Geo.t);
        item.FinalRMS_MPa = metrics.Residual_Stress_RMS;
        item.InitialMeanStress_MPa = trapz(z, initialSigma)/sheet.Geo.t;
        item.InitialMomentPerWidth_N = trapz(z, z.*initialSigma);
        item.InitialCurvature_per_m = 1000*parameters.K0;
        item.FinalCurvature_per_m = 1000*metrics.Curvature;
        item.MaxProfileChange_MPa = max(abs(data.Sigma_Res-initialSigma));
        item.MaxStressDuringCycle_MPa = max(abs(data.Stress_History(:)));
        cases(index) = item;

        if index < caseCount
            % Profili liberi: risultante e momento nulli con la quadratura reale.
            assert(abs(item.InitialMeanStress_MPa) < 1e-10);
            assert(abs(item.InitialMomentPerWidth_N) < 1e-9);
            assert(item.MaxProfileChange_MPa < 1e-8);
            assert(abs(metrics.Curvature-parameters.K0) < 1e-12);
        else
            % Il profilo lineare ha un momento iniziale: cambia la forma libera.
            expectedCurvature = parameters.K0 + trapz(z, z.*initialSigma) / ...
                (parameters.E*trapz(z, z.^2));
            assert(item.FinalRMS_MPa < 1e-8);
            assert(abs(metrics.Curvature-expectedCurvature) < 1e-12);
        end
    end

    results.z_mm = z;
    results.xi = xi;
    results.Modes = modes;
    results.Amplitudes_MPa = amplitudes;
    results.Cases = cases;
    results.Summary = struct2table(rmfield(cases, {'InitialSigma', 'FinalSigma'}));
    disp(results.Summary);
    fprintf('Verifiche superate: equilibrio discreto e ritorno elastico.\n');
    fprintf(['Nota: questo confronto verifica lo stato scaricato; ', ...
        'per il passaggio reale controllare anche Metrics.Contact_Feasible.\n']);
    if strlength(outputFigure) > 0
        exportProfileFigure(outputFigure, z, cases(2:4));
    end
end

function mode = equilibratedMode(z, rawMode)
% Toglie solo dai modi sintetici le componenti di forza e momento.
% Non usare automaticamente questa operazione su dati misurati/importati.
    matrix = [trapz(z, ones(size(z))), trapz(z, z); ...
        trapz(z, z), trapz(z, z.^2)];
    resultants = [trapz(z, rawMode); trapz(z, z.*rawMode)];
    affinePart = matrix\resultants;
    mode = rawMode-affinePart(1)-affinePart(2)*z;
    mode = mode/mode(end);
end

function exportProfileFigure(outputFigure, z, cases)
% Una stessa scala permette il confronto delle tre forme ipotizzate.
    figureHandle = figure('Visible', 'off', 'Color', 'white', ...
        'Position', [100, 100, 1400, 620]);
    figureCleanup = onCleanup(@() close(figureHandle));
    layout = tiledlayout(figureHandle, 1, 3, ...
        'TileSpacing', 'compact', 'Padding', 'loose');
    title(layout, {'Profili ipotizzati di tensione residua', ...
        'Esempi matematici: non sono misure o preset caldo/freddo'}, ...
        'FontSize', 17, 'FontWeight', 'bold');
    subtitle(layout, ['Spessore 6 mm | 51 nodi | faccia superiore -100 MPa', ...
        ' | risultante e momento nulli con quadratura trapz'], 'FontSize', 12);
    for index = 1:3
        axesHandle = nexttile(layout);
        plot(axesHandle, cases(index).InitialSigma, z, '.-', ...
            'Color', [0.08, 0.32, 0.60], 'LineWidth', 2, 'MarkerSize', 8);
        xline(axesHandle, 0, ':', 'Color', [0.4, 0.4, 0.4]);
        yline(axesHandle, 0, ':', 'Color', [0.4, 0.4, 0.4]);
        grid(axesHandle, 'on');
        xlim(axesHandle, [-115, 115]);
        ylim(axesHandle, [-3, 3]);
        xticks(axesHandle, -100:50:100);
        yticks(axesHandle, -3:1:3);
        axesHandle.FontSize = 12;
        xlabel(axesHandle, '\sigma_x [MPa]   (- compressione / + trazione)');
        ylabel(axesHandle, 'Coordinata nello spessore z [mm]');
        title(axesHandle, {char(cases(index).Name), ...
            sprintf('RMS = %.3f MPa', cases(index).InitialRMS_MPa)}, ...
            'FontWeight', 'normal', 'FontSize', 14);
    end
    exportgraphics(figureHandle, outputFigure, 'Resolution', 150);
end
