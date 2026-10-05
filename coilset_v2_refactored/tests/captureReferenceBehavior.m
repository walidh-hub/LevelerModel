function reference = captureReferenceBehavior(filename)
%CAPTUREREFERENCEBEHAVIOR Fotografia numerica ripetibile della versione attiva.
% Eseguire in due sessioni MATLAB separate, configurate rispettivamente
% sulla v2 originale e sulla copia refactored. Il codice non cambia il path:
% registra esplicitamente quale kernel sta misurando.
reference.Source = which('Leveler_Kernel');
sheet = normalizeSheet();
machine = struct('N',7,'P',90,'R',80,'I_in',2.5,'I_out',0.6, ...
    'L_before',90,'L_after',90);
for index = 1:4
    current = sheet;
    switch index
        case 1 % Lineare misto con coilset.
            label = 'linear_mixed';
        case 2 % Profilo iniziale autoequilibrato, distinto dal coilset.
            current = rmfield(current,'State');
            current.Initial.ProfileType = 'legendre';
            current.Initial.Coefficients = [-60 -30 -10];
            current = normalizeSheet(current);
            label = 'initial_stress';
        case 3 % Percorso libero da contatti e materiale inizialmente piano.
            current.Defects.K0_Geo = 0;
            label = 'no_contact';
        case 4 % Potenza isotropa con memoria cinematica lineare.
            current.Mat.Model = 'Hollomon';
            current.Mat.H_iso = 0;
            current.Mat.K_hol = 1000;
            current.Mat.n_hol = 0.2;
            label = 'hollomon';
    end
    p = sheetToParameters(current,machine);
    if index == 3, p.I_in = -2; p.I_out = -2; end
    [metrics,data] = Leveler_Kernel(p);
    reference.Kernel{index} = struct('Name',label,'Parameters',p, ...
        'Metrics',metrics,'Data',data);
end
% Confronta anche ordine dei campioni, Pareto, diagnosi e affinamento.
base = sheetToParameters(sheet,machine);
options = struct('GridSize',3,'RefinementRounds',1,'MaxEvaluations',18, ...
    'ProgressFcn',@(~) true);
result = optimizeIntermesh(base,[0 3;0 0.8],options);
reference.PhysicalOptimization = rmfield(result,'ElapsedSeconds');
options.KernelFcn = @smoothKernel;
options.GradientEnabled = true;
options.MaxEvaluations = 45;
options.GradientMaxIterations = 3;
result = optimizeIntermesh(base,[0 1;0 1],options);
reference.GradientOptimization = rmfield(result,'ElapsedSeconds');
if nargin > 0, save(filename,'reference','-mat'); end
end

function metrics = smoothKernel(p)
metrics = struct('Residual_Stress_RMS', ...
    5+(p.I_in-0.2)^2+(p.I_out-0.3)^2, ...
    'Curvature',(0.01+(p.I_in-0.8)^2+(p.I_out-0.7)^2)/1000, ...
    'Max_Total_Stress',100,'Converged',true);
end
