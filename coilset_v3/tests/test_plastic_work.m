function tests = test_plastic_work
% Verifiche del lavoro plastico, delle unita' e della storia accettata.
    tests = functiontests(localfunctions);
end

function testElasticStepsHaveNoPlasticWork(testCase)
    for model = 1:2
        p = parameters(model);
        strain = [-0.25;0;0.25]*p.Sy/p.E;
        [~,~,q,~,~,converged,work] = linearMaterialStep( ...
            strain,zeros(3,1),zeros(3,1),0.01*ones(3,1),p);
        verifyTrue(testCase,all(converged));
        verifyEqual(testCase,q,0.01*ones(3,1));
        verifyEqual(testCase,work,zeros(3,1));
    end
end

function testLinearMonotonicWorkIntegratesOnlyPlasticBranch(testCase)
    p = parameters(1);
    strain = 0.004;
    dq = (p.E*strain-p.Sy)/(p.E+p.H_iso+p.H_kin);
    [sigma,alpha,q,~,~,converged,work] = linearMaterialStep(strain,0,0,0,p);
    expected = p.Sy*dq+0.5*(p.H_iso+p.H_kin)*dq^2;
    verifyTrue(testCase,converged);
    verifyEqual(testCase,q,dq,'AbsTol',1e-14);
    verifyEqual(testCase,alpha,p.H_kin*dq,'AbsTol',1e-10);
    verifyEqual(testCase,sigma,p.Sy+(p.H_iso+p.H_kin)*dq,'AbsTol',1e-10);
    verifyEqual(testCase,work,expected,'AbsTol',1e-12);
    % L'area totale contiene anche l'energia elastica conservata.
    totalArea = 0.5*p.Sy^2/p.E + ...
        0.5*(p.Sy+sigma)*(strain-p.Sy/p.E);
    verifyEqual(testCase,totalArea,work+sigma^2/(2*p.E),'AbsTol',1e-12);
end

function testReversalsMatchHardeningEnergyBalanceForBothLaws(testCase)
    for model = 1:2
        p = parameters(model);
        sigma = 0; alpha = 30; q = 0.012;
        oldAlpha = alpha; oldQ = q;
        work = 0; reversed = false;
        for increment = [0.005,-0.013,0.011,-0.009]
            before = alpha;
            [sigma,alpha,q,~,~,converged,stepWork] = ...
                linearMaterialStep(increment,sigma,alpha,q,p);
            verifyTrue(testCase,converged);
            reversed = reversed || alpha < before;
            work = work+stepWork;
        end
        expected = isotropicPrimitive(q,p)-isotropicPrimitive(oldQ,p) + ...
            (alpha^2-oldAlpha^2)/(2*p.H_kin);
        verifyTrue(testCase,reversed);
        verifyGreaterThan(testCase,q,oldQ);
        verifyEqual(testCase,work,expected,'AbsTol',1e-9);
    end
end

function testHollomonWorkForPrescribedPlasticIncrementAndTinySteps(testCase)
    p = parameters(2);
    oldQ = 0.017; oldAlpha = 25; oldSigma = 0; dq = 0.0023;
    for direction = [-1,1]
        radius = hardeningRadius(oldQ+dq,p);
        expectedAlpha = oldAlpha+p.H_kin*direction*dq;
        expectedSigma = expectedAlpha+direction*radius;
        strain = (expectedSigma-oldSigma)/p.E+direction*dq;
        [sigma,alpha,q,~,~,converged,work] = ...
            linearMaterialStep(strain,oldSigma,oldAlpha,oldQ,p);
        expected = isotropicPrimitive(oldQ+dq,p)-isotropicPrimitive(oldQ,p) + ...
            direction*oldAlpha*dq+0.5*p.H_kin*dq^2;
        verifyTrue(testCase,converged);
        verifyEqual(testCase,q,oldQ+dq,'AbsTol',1e-12);
        verifyEqual(testCase,alpha,expectedAlpha,'AbsTol',1e-8);
        verifyEqual(testCase,sigma,expectedSigma,'AbsTol',1e-7);
        verifyEqual(testCase,work,expected,'AbsTol',1e-9);
    end
    % La differenza diretta delle primitive perderebbe questo incremento.
    q = 0.5; dq = 1e-18;
    expected = hardeningRadius(q,p)*dq;
    verifyEqual(testCase,plasticWorkIncrement(dq,1,q,0,p),expected,'RelTol',1e-12);
end

function testSignedWorkCanReleaseInheritedKinematicEnergy(testCase)
    p = parameters(1); p.H_iso = 0; p.H_kin = 1e6;
    oldSigma = 500; oldAlpha = 500; oldQ = 0.001; dq = 1e-4;
    expectedSigma = oldAlpha-p.H_kin*dq-p.Sy;
    strain = (expectedSigma-oldSigma)/p.E-dq;
    [~,~,q,~,~,converged,work] = ...
        linearMaterialStep(strain,oldSigma,oldAlpha,oldQ,p);
    verifyTrue(testCase,converged);
    verifyEqual(testCase,q,oldQ+dq,'AbsTol',1e-14);
    verifyEqual(testCase,work,-0.02,'AbsTol',1e-12);
    verifyLessThan(testCase,work,0);
end

function testUnloadCountsOnlyFinalAcceptedMaterialReturn(testCase)
    p = parameters(1); p.H_iso = 0; p.H_kin = 10000;
    z = linspace(-p.t/2,p.t/2,51)';
    events = {};
    [sigma,alpha,q,~,~,converged,~,iterations,materialConverged,work] = ...
        unloadSection(500*ones(51,1),500*ones(51,1),0.1*ones(51,1), ...
        z,p,@capture,struct('Stage','final_release'));
    verifyTrue(testCase,converged && materialConverged);
    verifyGreaterThan(testCase,iterations,1);
    verifyEqual(testCase,sigma,zeros(51,1),'AbsTol',1e-7);
    verifyEqual(testCase,alpha,250*ones(51,1),'AbsTol',1e-7);
    verifyEqual(testCase,q,0.125*ones(51,1),'AbsTol',1e-10);
    verifyEqual(testCase,work,-3.125*ones(51,1),'AbsTol',1e-8);
    material = cellfun(@(e) strcmp(e.Type,'material_step'),events);
    accepted = material & cellfun(@(e) isfield(e,'UnloadTrialKind') && ...
        strcmp(e.UnloadTrialKind,'final'),events);
    verifyEqual(testCase,nnz(accepted),1);
    finalEvent = events{find(accepted,1)};
    verifyEqual(testCase,work,finalEvent.PlasticWorkIncrement_MJ_per_m3);
    allTrialWork = sum(cellfun(@(e) e.PlasticWorkIncrement_MJ_per_m3(1),events(material)));
    verifyGreaterThan(testCase,abs(allTrialWork-work(1)),1e-3);

    function capture(event)
        events{end+1} = event;
    end
end

function testKernelThicknessIntegrationAndDetailIndependence(testCase)
    for model = 1:2
        p = parameters(model); p.I_in = 1.5; p.I_out = 0.25; p.K0 = 0.003;
        z = linspace(-p.t/2,p.t/2,51)';
        p.Initial_Eps_Pl = 0.005*ones(51,1);
        p.Initial_Alpha = 20*(2*z/p.t);
        [metrics,data] = Leveler_Kernel(p);
        verifyTrue(testCase,metrics.Converged);
        expectedProfile = isotropicPrimitive(data.Eps_Pl_Final,p) - ...
            isotropicPrimitive(p.Initial_Eps_Pl,p) + ...
            (data.Alpha_Final.^2-p.Initial_Alpha.^2)/(2*p.H_kin);
        verifyEqual(testCase,data.Plastic_Work_Density_Profile,expectedProfile,'AbsTol',1e-8);
        verifyEqual(testCase,metrics.Plastic_Work_Per_Length, ...
            p.W*trapz(z,expectedProfile),'AbsTol',1e-5);
        verifyEqual(testCase,metrics.Plastic_Work_Density, ...
            trapz(z,expectedProfile)/p.t,'AbsTol',1e-8);
        verifyEqual(testCase,metrics.Plastic_Work_Per_Length, ...
            p.W*p.t*metrics.Plastic_Work_Density,'AbsTol',1e-9);
        verifySize(testCase,data.Plastic_Work_History_Per_Length,size(data.x));
        verifyEqual(testCase,data.Plastic_Work_History_Per_Length(end), ...
            data.Plastic_Work_Loading_Per_Length,'AbsTol',1e-9);
        verifyEqual(testCase,data.Plastic_Work_Final_Per_Length, ...
            data.Plastic_Work_Loading_Per_Length+data.Plastic_Work_Unloading_Per_Length,'AbsTol',1e-9);
        verifyEqual(testCase,Leveler_Kernel(p),metrics);
        [deferredMetrics,deferred] = Leveler_Kernel(p,[],struct('RollStress',false));
        verifyEqual(testCase,deferredMetrics,metrics);
        verifyEqual(testCase,completeRollStressData(deferred,p),data);
    end
end

function testInheritedMemoryAloneDoesNotCountAsNewWork(testCase)
    p = parameters(1); p.I_in = -120; p.I_out = -120;
    p.Initial_Eps_Pl = 0.08*ones(51,1);
    p.Initial_Alpha = 100*linspace(-1,1,51)';
    [metrics,data] = Leveler_Kernel(p,[],struct('RollStress',false));
    verifyTrue(testCase,metrics.Converged);
    verifyEqual(testCase,metrics.Plastic_Work_Per_Length,0,'AbsTol',1e-10);
    verifyEqual(testCase,metrics.Plastic_Work_Density,0,'AbsTol',1e-12);
    verifyEqual(testCase,data.Eps_Pl_Final,p.Initial_Eps_Pl);
    verifyEqual(testCase,data.Plastic_Work_Density_Profile,zeros(51,1));
end

function testInitialReleaseIsSeparateFromLevelerWork(testCase)
    p = parameters(1); p.I_in = -120; p.I_out = -120;
    p.H_iso = 0; p.H_kin = 10000;
    p.Initial_Sigma = 500*ones(51,1);
    p.Initial_Alpha = 500*ones(51,1);
    p.Initial_Eps_Pl = 0.1*ones(51,1);
    [metrics,data] = Leveler_Kernel(p,[],struct('RollStress',false));
    verifyTrue(testCase,metrics.Converged);
    verifyEqual(testCase,metrics.Plastic_Work_Per_Length,0,'AbsTol',1e-7);
    verifyEqual(testCase,data.Plastic_Work_Initial_Release_Per_Length, ...
        -3.125*p.W*p.t,'AbsTol',1e-5);
    verifyGreaterThan(testCase,min(data.Eps_Pl_Final),0.1);
end

function value = isotropicPrimitive(q,p)
% Forma indipendente per il controllo energetico; valori non infinitesimi.
    if p.ModelType == 1
        value = p.Sy*q+0.5*p.H_iso*q.^2;
    else
        eps0 = (p.Sy/p.K_hol)^(1/p.n_hol);
        value = p.K_hol/(p.n_hol+1)*(eps0+q).^(p.n_hol+1);
    end
end

function p = parameters(model)
    p = struct('N',7,'P',80,'R',30,'I_in',0,'I_out',0, ...
        'L_before',80,'L_after',80,'t',2,'W',1000, ...
        'E',210000,'Sy',250,'Rm',5000,'H_iso',1200,'H_kin',1800, ...
        'K0',0,'ModelType',model,'K_hol',1000,'n_hol',0.2);
    if model == 2, p.H_iso = 0; end
end
