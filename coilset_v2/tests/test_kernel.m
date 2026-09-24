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

function testElasticContactHasFreeEndsAndRecoversCoilset(testCase)
    p = parameters();
    p.Sy = 1e7; p.Rm = 2e7;
    p.I_in = 1; p.I_out = 0.3; p.K0 = -1e-4;
    [metrics, data] = Leveler_Kernel(p);
    verifyTrue(testCase, metrics.Converged);
    verifyGreaterThan(testCase,abs(data.Segments(1).Slope(1)),1e-5);
    verifyTrue(testCase,any(data.Machine.Active));
    verifyGreaterThanOrEqual(testCase,min(data.Machine.Minimum_Clearance),-contactToleranceMm());
    verifyEqual(testCase,sum(data.Machine.Reaction),0,'AbsTol',1e-2);
    verifyEqual(testCase,sum(data.Machine.Reaction_Moment),0,'AbsTol',1);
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
    verifyEqual(testCase, data.Stress_History(1, :), zeros(1, 51), 'AbsTol', 1e-10);
    verifyEqual(testCase, data.Sigma_Res, zeros(51, 1), 'AbsTol', 1e-8);
    verifyEqual(testCase, data.Initial_Release_Axial_Strain, -50/p.E, 'AbsTol', 1e-12);
    verifyEqual(testCase, data.Unload_Axial_Strain, 0, 'AbsTol', 1e-12);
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

function testDisengagedFreeStatePreservedEvenWhenFlatteningWouldYield(testCase)
    for initialCurvature = [-0.003,0.003]
        p = parameters();
        p.I_in = -120; p.I_out = -120;
        p.K0 = initialCurvature;
        z = linspace(-p.t/2,p.t/2,51)';
        xi = 2*z/p.t;
        profile = (3*xi.^2-1)/2;
        profile = profile-trapz(z,profile)/p.t;
        p.Initial_Sigma = -100*profile/profile(end);
        p.Initial_Alpha = 20*xi;
        p.Initial_Eps_Pl = 0.004*ones(51,1);
        [metrics,data] = Leveler_Kernel(p);
        verifyTrue(testCase,metrics.Converged);
        verifyTrue(testCase,metrics.Feasible);
        verifyTrue(testCase,metrics.No_Contact);
        verifyTrue(testCase,metrics.Free_Path_Verified);
        verifyFalse(testCase,any(data.Machine.Active));
        verifyEqual(testCase,metrics.Curvature,p.K0,'AbsTol',1e-13);
        verifyEqual(testCase,data.Kappa,repmat(p.K0,numel(data.x),1),'AbsTol',1e-13);
        verifyEqual(testCase,data.Sigma_Res,p.Initial_Sigma,'AbsTol',1e-9);
        verifyEqual(testCase,data.Alpha_Final,p.Initial_Alpha,'AbsTol',1e-12);
        verifyEqual(testCase,data.Eps_Pl_Final,p.Initial_Eps_Pl,'AbsTol',1e-12);
        verifyEqual(testCase,metrics.Residual_Stress_RMS, ...
            sqrt(trapz(z,p.Initial_Sigma.^2)/p.t),'AbsTol',1e-10);
        verifyGreaterThan(testCase,p.E*p.t*abs(p.K0)/2,p.Sy);
        verifyEqual(testCase,data.Plastic_Profile,zeros(numel(data.x),1));
        curveX = vertcat(data.Segments.x_global);
        curveY = vertcat(data.Segments.Deflection);
        for roll = 1:p.N
            distances = hypot(curveX-data.Machine.Xc(roll),curveY-data.Machine.Yc(roll));
            verifyGreaterThanOrEqual(testCase,min(distances),p.R+p.t/2-2e-6);
        end
    end
end

function testNegativeIntermeshProducesContactAndPlasticBending(testCase)
    p = parameters();
    p.I_in = -0.5; p.I_out = -0.5; p.K0 = 0.003;
    [metrics,data] = Leveler_Kernel(p);
    verifyTrue(testCase,metrics.Converged);
    verifyTrue(testCase,metrics.Feasible);
    verifyTrue(testCase,metrics.Contact_Feasible);
    verifyFalse(testCase,metrics.Free_Path_Verified);
    verifyTrue(testCase,any(data.Machine.Active));
    verifyGreaterThan(testCase,max(data.Eps_Pl_Final),1e-4);
    verifyGreaterThan(testCase,abs(metrics.Curvature-p.K0),1e-4);
    verifyGreaterThanOrEqual(testCase,min(data.Machine.Minimum_Clearance),-contactToleranceMm());
    verifyContactClearance(testCase,data,p);
end

function testFlatDisengagedPathCanTranslateAwayFromLowerRolls(testCase)
    p = parameters(); p.I_in = -2; p.I_out = -2;
    [metrics,data] = Leveler_Kernel(p);
    verifyTrue(testCase,metrics.Feasible);
    verifyTrue(testCase,metrics.Contact_Feasible);
    verifyGreaterThan(testCase,min(vertcat(data.Segments.Deflection)),0);
    verifyLessThan(testCase,max(vertcat(data.Segments.Deflection)),2);
end

function testDisengagedLegacyLoadedStateIsStillPhysicallyReleased(testCase)
    p = parameters(); p.I_in = -120; p.I_out = -120;
    p.K0 = -2e-4;
    p.Initial_Sigma = -100*linspace(-1,1,51)';
    [metrics,data] = Leveler_Kernel(p);
    verifyTrue(testCase,metrics.Feasible);
    verifyEqual(testCase,metrics.Curvature,p.K0-200/(p.E*p.t),'AbsTol',1e-12);
    verifyEqual(testCase,data.Sigma_Res,zeros(51,1),'AbsTol',1e-9);
end

function testTailAfterLastActualContactHasNoForcedFlattening(testCase)
    p = parameters(); p.I_in = 1.5; p.I_out = -1; p.K0 = -2e-4;
    [metrics,data] = Leveler_Kernel(p);
    verifyTrue(testCase,metrics.Converged);
    lastContact = max(data.Machine.Contact_X(data.Machine.Active));
    freeIndices = data.x > lastContact;
    verifyEqual(testCase,data.Kappa(freeIndices), ...
        repmat(metrics.Curvature,sum(freeIndices),1),'AbsTol',1e-13);
    verifyEqual(testCase,data.Stress_History(freeIndices,:), ...
        repmat(data.Sigma_Res',sum(freeIndices),1),'AbsTol',1e-9);
    verifyContactClearance(testCase,data,p);
end

function testNegativeIntermeshElasticContactsPreserveInitialState(testCase)
    p = parameters(); p.I_in = -0.5; p.I_out = -0.5; p.K0 = 0.003;
    p.Sy = 1e7; p.Rm = 2e7;
    [metrics,data] = Leveler_Kernel(p);
    verifyTrue(testCase,metrics.Converged);
    verifyTrue(testCase,any(data.Machine.Active));
    verifyGreaterThan(testCase,max(abs(data.Stress_History(:))),100);
    verifyEqual(testCase,metrics.Curvature,p.K0,'AbsTol',1e-12);
    verifyEqual(testCase,data.Sigma_Res,zeros(51,1),'AbsTol',1e-8);
    verifyEqual(testCase,data.Eps_Pl_Final,zeros(51,1),'AbsTol',1e-12);
end

function testFreeTailIncludesAxialStrainFromAsymmetricYielding(testCase)
    p = parameters(); p.I_in = 1.5; p.I_out = -1; p.K0 = -2e-4;
    z = linspace(-p.t/2,p.t/2,51)';
    xi = 2*z/p.t;
    profile = (3*xi.^2-1)/2;
    profile = profile-trapz(z,profile)/p.t;
    p.Initial_Sigma = -100*profile/profile(end);
    [metrics,data] = Leveler_Kernel(p);
    verifyTrue(testCase,metrics.Converged);
    lastContact = max(data.Machine.Contact_X(data.Machine.Active));
    loaded = find(data.x <= lastContact,1,'last');
    verifyGreaterThan(testCase,abs(data.Unload_Axial_Strain),1e-7);
    verifyEqual(testCase,data.Axial_Strain_History(1:loaded),zeros(loaded,1));
    verifyEqual(testCase,data.Axial_Strain_History(loaded+1:end), ...
        repmat(data.Unload_Axial_Strain,numel(data.x)-loaded,1));
    % La fibra centrale non subisce deformazione di flessione ed e' elastica:
    % la sua variazione di sigma rivela direttamente l'incremento assiale.
    middle = 26;
    verifyLessThan(testCase,max(abs(data.Stress_History(:,middle))),p.Sy);
    strainFromStress = (data.Stress_History(end,middle)-data.Stress_History(loaded,middle))/p.E;
    verifyEqual(testCase,data.Axial_Strain_History(end),strainFromStress,'AbsTol',1e-12);
end

function testScreenshotCaseFindsContactsAtNegativeLocalIntermesh(testCase)
    p = parameters();
    p.N = 11; p.P = 90; p.R = 80; p.t = 6; p.W = 1500;
    p.Sy = 300; p.Rm = 450; p.K0 = -0.0002;
    p.I_in = -1.111; p.I_out = 0.2222;
    p.Initial_Sigma = initialStressProfile(p.t,[-100 0 0]);
    [metrics,data] = Leveler_Kernel(p);
    verifyTrue(testCase,metrics.Feasible);
    localIntermesh = linspace(p.I_in,p.I_out,p.N)';
    verifyTrue(testCase,any(data.Machine.Active & localIntermesh < -0.1));
    verifyFalse(testCase,all(data.Machine.Active));
    verifyContactClearance(testCase,data,p);
    active = data.Machine.Active;
    radius = hypot(data.Machine.Contact_X(active)-data.Machine.Xc(active), ...
        data.Machine.Contact_Y(active)-data.Machine.Yc(active));
    verifyEqual(testCase,radius,repmat(p.R+p.t/2,sum(active),1),'AbsTol',3e-3);
    % Contatto elastico: stress caricato diverso, stato libero conservato.
    verifyGreaterThan(testCase,max(abs(data.Stress_History(1,:)-data.Stress_History(round(end/2),:))),1);
    verifyEqual(testCase,data.Sigma_Res,p.Initial_Sigma,'AbsTol',1e-8);
end

function testContactReactionsAndMirroredMachine(testCase)
    p = parameters(); p.I_in = 1; p.I_out = 0.3; p.K0 = -1e-4;
    p.Sy = 1e7; p.Rm = 2e7;
    [m1,d1] = Leveler_Kernel(p);
    p.I_in = 0.3; p.I_out = 1;
    [m2,d2] = Leveler_Kernel(p);
    verifyTrue(testCase,m1.Converged && m2.Converged);
    verifyEqual(testCase,d1.Machine.Active,flipud(d2.Machine.Active));
    lower = mod((1:p.N)',2)==1;
    verifyGreaterThanOrEqual(testCase,min(d1.Machine.Reaction(lower)),-1e-6);
    verifyLessThanOrEqual(testCase,max(d1.Machine.Reaction(~lower)),1e-6);
    verifyEqual(testCase,sum(d1.Machine.Reaction),0,'AbsTol',1e-2);
    verifyEqual(testCase,sum(d1.Machine.Reaction_Moment),0,'AbsTol',1);
    x = linspace(0,(p.N-1)*p.P,501)';
    y1 = sampleDeflection(d1,x);
    y2 = sampleDeflection(d2,(p.N-1)*p.P-x);
    verifyEqual(testCase,y1,y2,'AbsTol',2e-3);
end

function verifyContactClearance(testCase,data,p)
% Controllo indipendente dai polinomi di distanza usati dal solver.
% Ogni intervallo, delimitato anche dai nodi interni, e' ricostruito con
% Hermite cubico usando solo quota e pendenza restituite al frontend.
    denseX = []; denseY = [];
    for segment = data.Segments'
        for k = 1:numel(segment.x_global)-1
            u = linspace(0,1,11)';
            L = segment.x_global(k+1)-segment.x_global(k);
            y = (2*u.^3-3*u.^2+1)*segment.Deflection(k) + ...
                (u.^3-2*u.^2+u)*L*segment.Slope(k) + ...
                (-2*u.^3+3*u.^2)*segment.Deflection(k+1) + ...
                (u.^3-u.^2)*L*segment.Slope(k+1);
            denseX = [denseX;segment.x_global(k)+L*u]; %#ok<AGROW>
            denseY = [denseY;y]; %#ok<AGROW>
        end
    end
    for roll = 1:p.N
        distance = hypot(denseX-data.Machine.Xc(roll),denseY-data.Machine.Yc(roll));
        verifyGreaterThanOrEqual(testCase,min(distance),p.R+p.t/2-contactToleranceMm()-2e-6);
    end
end

function y = sampleDeflection(data,x)
    sourceX = vertcat(data.Segments.x_global);
    sourceY = vertcat(data.Segments.Deflection);
    [sourceX,index] = unique(sourceX);
    y = interp1(sourceX,sourceY(index),x,'pchip');
end

function p = parameters()
    p = struct('N', 7, 'P', 80, 'R', 30, 'I_in', 0, 'I_out', 0, ...
        't', 2, 'W', 1000, 'E', 210000, 'Sy', 250, 'Rm', 600, ...
        'H_iso', 1200, 'H_kin', 1800, 'K0', 0);
end
