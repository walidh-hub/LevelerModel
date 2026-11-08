function Res = Leveler_Solver_3D(~, ~, ~)
%LEVELER_SOLVER_3D Calcolo multi-strip disabilitato.
% Il simulatore usa direttamente Leveler_Kernel_CIM per una singola striscia.
error('Leveler_Solver_3D:Disabled', ...
    'The 3D multi-strip calculation is disabled. Use Leveler_Kernel_CIM.');
end
