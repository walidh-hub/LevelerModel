function tests = test_kernel
% Test fisici e di contratto; eseguire runtests('tests/test_kernel.m').
    tests = functiontests(localfunctions);
end

function testFlatVirginSheet(testCase)
    p = parameters();
    [metrics, data] = Leveler_Kernel(p);
    verifyTrue(testCase, metrics.Converged);
    verifyTrue(testCase, metrics.Feasible);
    verifyEqual(testCase, metrics.Curvature, 0, 'AbsTol', 1e-13);
    verifyEqual(testCase, metrics.Residual_Stress_RMS, 0, 'AbsTol', 1e-10);
    verifyEqual(testCase, data.Avg_Elongation_Pct, 0, 'AbsTol', 1e-10);
    verifyTrue(testCase, all(diff(data.x) > 0));
    verifySize(testCase, data.Roll_Residuals, [51, p.N]);
    verifyEqual(testCase, numel(data.Segments), p.N+1);
end

function testElasticCoilsetRecoversSignedInitialCurvature(testCase)
    for initialCurvature = [-2e-4, 2e-4]
        p = parameters();
        p.K0 = initialCurvature;
        [metrics, data] = Leveler_Kernel(p);
        verifyTrue(testCase, metrics.Converged);
        verifyEqual(testCase, metrics.Curvature, p.K0, 'AbsTol', 1e-12);
        verifyEqual(testCase, metrics.Residual_Stress_RMS, 0, 'AbsTol', 1e-8);
        verifyEqual(testCase, data.Eps_Pl_Final, zeros(51, 1), 'AbsTol', 1e-12);
    end
end

function testElasticRollPathAndClampedTables(testCase)
    p = parameters();
    p.Sy = 1e7; p.Rm = 2e7;
    p.I_in = 1; p.I_out = 0.3; p.K0 = -1e-4;
    [metrics, data] = Leveler_Kernel(p);
    verifyTrue(testCase, metrics.Converged);
    verifyEqual(testCase, data.Segments(1).Slope(1), 0, 'AbsTol', 1e-12);
    verifyEqual(testCase, data.Segments(end).Slope(end), 0, 'AbsTol', 1e-8);
    verifyEqual(testCase, data.Segments(end).Deflection(end), 0, 'AbsTol', 1e-7);
    verifyEqual(testCase, metrics.Curvature, p.K0, 'AbsTol', 1e-11);
    verifyEqual(testCase, metrics.Residual_Stress_RMS, 0, 'AbsTol', 1e-6);
end

function testMixedReturnMappingAndReversal(testCase)
    p = parameters();
    for moduli = [0, 0; 1200, 0; 0, 1800; 1200, 1800]'
        p.H_iso = moduli(1); p.H_kin = moduli(2);
        sigma = 0; alpha = 0; plastic = 0;
        for increment = [0.001, 0.004, -0.001, -0.009, 0.008]
            oldPlastic = plastic;
            [sigma, alpha, plastic, yielded] = linearMaterialStep(increment, sigma, alpha, plastic, p);
            verifyGreaterThanOrEqual(testCase, plastic, oldPlastic);
            yieldFunction = abs(sigma-alpha)-(p.Sy+p.H_iso*plastic);
            verifyLessThanOrEqual(testCase, yieldFunction, 1e-8);
            if yielded
                verifyEqual(testCase, yieldFunction, 0, 'AbsTol', 1e-8);
            end
        end
    end
end

function testMonotonicLinearHardeningExactSolution(testCase)
    p = parameters();
    strain = 0.004;
    expectedIncrement = (p.E*strain-p.Sy)/(p.E+p.H_iso+p.H_kin);
    [sigma, alpha, plastic] = linearMaterialStep(strain, 0, 0, 0, p);
    verifyEqual(testCase, plastic, expectedIncrement, 'AbsTol', 1e-14);
    verifyEqual(testCase, alpha, p.H_kin*expectedIncrement, 'AbsTol', 1e-10);
    verifyEqual(testCase, sigma, p.Sy+(p.H_iso+p.H_kin)*expectedIncrement, 'AbsTol', 1e-10);
end

function testPlasticResidualEquilibriumAndFinalYieldSurface(testCase)
    p = parameters();
    p.I_in = 1.5; p.I_out = 0.25; p.K0 = 0.003;
    [metrics, data] = Leveler_Kernel(p);
    verifyTrue(testCase, metrics.Converged);
    verifyGreaterThan(testCase, max(data.Eps_Pl_Final), 0);
    verifyEqual(testCase, trapz(data.z, data.Sigma_Res)/p.t, 0, 'AbsTol', 1e-6);
    verifyEqual(testCase, trapz(data.z, data.Sigma_Res.*(2*data.z/p.t))/p.t, 0, 'AbsTol', 1e-6);
    yieldFunction = abs(data.Sigma_Res-data.Alpha_Final)-(p.Sy+p.H_iso*data.Eps_Pl_Final);
    verifyLessThanOrEqual(testCase, max(yieldFunction), 1e-6);
    verifyEqual(testCase, metrics.Residual_Stress_RMS, sqrt(trapz(data.z, data.Sigma_Res.^2)/p.t), 'AbsTol', 1e-10);
    verifyEqual(testCase, metrics.Residual_Stress_Surface, metrics.Residual_Stress_RMS);
end

function testInitialStateAndMembraneUnload(testCase)
    p = parameters();
    p.Initial_Sigma = 50*ones(1, 51); % la normalizzazione accetta anche vettori riga
    [metrics, data] = Leveler_Kernel(p);
    verifyTrue(testCase, metrics.Converged);
    verifyEqual(testCase, data.Stress_History(1, :), 50*ones(1, 51), 'AbsTol', 1e-10);
    verifyEqual(testCase, data.Sigma_Res, zeros(51, 1), 'AbsTol', 1e-8);
    verifyEqual(testCase, data.Unload_Axial_Strain, -50/p.E, 'AbsTol', 1e-12);
end

function testRmConstraintSeparateFromConvergence(testCase)
    p = parameters();
    p.Rm = p.Sy; p.I_in = 1.5; p.I_out = 0.25; p.K0 = 0.003;
    metrics = Leveler_Kernel(p);
    verifyTrue(testCase, metrics.Converged);
    verifyFalse(testCase, metrics.Feasible);
    verifyGreaterThan(testCase, metrics.Max_Total_Stress, p.Rm);
    verifyNotEmpty(testCase, metrics.FailureReason);
end

function testMetricsOnlyEqualsDetailedSimulation(testCase)
    p = parameters(); p.I_in = 1.5; p.I_out = 0.25; p.K0 = 0.003;
    metricsOnly = Leveler_Kernel(p);
    [detailedMetrics, ~] = Leveler_Kernel(p);
    verifyEqual(testCase, metricsOnly, detailedMetrics);
end

function testInvalidInputsAreRejected(testCase)
    p = parameters(); p.t = 0;
    verifyError(testCase, @() Leveler_Kernel(p), 'Leveler:InvalidParameter');
    p = parameters(); p.N = 4.2;
    verifyError(testCase, @() Leveler_Kernel(p), 'Leveler:InvalidParameter');
    p = parameters(); p.Initial_Sigma = zeros(50, 1);
    verifyError(testCase, @() Leveler_Kernel(p), 'Leveler:InvalidParameter');
    p = parameters(); p.ModelType = 3;
    verifyError(testCase, @() Leveler_Kernel(p), 'Leveler:UnsupportedModel');
    p = parameters(); p.Initial_Sigma = 2*p.Sy*ones(51, 1);
    verifyError(testCase, @() Leveler_Kernel(p), 'Leveler:InvalidInitialState');
    p = rmfield(parameters(), 'E');
    verifyError(testCase, @() Leveler_Kernel(p), 'Leveler:MissingParameter');
end

function p = parameters()
    p = struct('N', 7, 'P', 80, 'R', 30, 'I_in', 0, 'I_out', 0, ...
        't', 2, 'W', 1000, 'E', 210000, 'Sy', 250, 'Rm', 600, ...
        'H_iso', 1200, 'H_kin', 1800, 'K0', 0);
end
