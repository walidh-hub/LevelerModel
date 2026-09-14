function Res = Leveler_Solver_3D(~, ~, ~)
%LEVELER_SOLVER_3D Calcolo multi-strip disabilitato.
% Il simulatore usa direttamente Leveler_Kernel_CIM per una singola striscia.
error('Leveler_Solver_3D:Disabled', ...
    'Il calcolo multi-strip 3D e'' disabilitato. Usare Leveler_Kernel_CIM.');
end
