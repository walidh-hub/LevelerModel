function [metrics,objectives,signedCurvature,peakStress,feasible,status,message] = ...
    evaluateIntermeshPoint(p,kernelFcn)
%EVALUATEINTERMESHPOINT Calcola e classifica un singolo campione.
% Il contratto con il kernel e i motivi di esclusione vivono qui. Gli errori
% del materiale/geometria escludono il punto; gli errori del log interrompono
% il run. Budget, cache, callback e sequenza della ricerca restano nel driver.
% Unita': objectives = [RMS in MPa, |curvatura| in 1/m]; signedCurvature in 1/mm.
metrics = struct();
objectives = [NaN NaN];
signedCurvature = NaN;
peakStress = NaN;
feasible = false;
status = '';
message = '';
try
    metrics = kernelFcn(p);
    if ~isstruct(metrics) || ~isscalar(metrics)
        error('Leveler:InvalidMetrics', 'Il kernel deve restituire una struttura Metrics.');
    end
    if isfield(metrics, 'Residual_Stress_RMS')
        residual = intermesh.metric(metrics, 'Residual_Stress_RMS');
    else
        residual = intermesh.metric(metrics, 'Residual_Stress_Surface');
    end
    curvature = intermesh.metric(metrics, 'Curvature');
    peak = intermesh.metric(metrics, 'Max_Total_Stress');
    converged = intermesh.metric(metrics, 'Converged');
    % Il kernel puo' completare una verifica numerica e dimostrare
    % che la traiettoria non e' fisicamente ammissibile. Convergenza
    % e limite Rm, da soli, non bastano a includerla nel Pareto.
    kernelFeasible = 1;
    contactFeasible = 1;
    if isfield(metrics,'Feasible'), kernelFeasible = intermesh.metric(metrics,'Feasible'); end
    if isfield(metrics,'Contact_Feasible'), contactFeasible = intermesh.metric(metrics,'Contact_Feasible'); end
    curvatureObjective = abs(curvature) * 1000;
    objectives = [residual, curvatureObjective];
    signedCurvature = curvature;
    peakStress = peak;
    if ~all(isfinite([residual curvature curvatureObjective peak converged kernelFeasible contactFeasible]))
        status = 'nonfinite';
    elseif residual < 0 || peak < 0 || ...
            ~all(ismember([converged kernelFeasible contactFeasible], [0 1]))
        status = 'invalid_metrics';
    elseif ~converged
        status = 'not_converged';
    elseif ~contactFeasible
        status = 'contact_infeasible';
    elseif peak > p.Rm
        status = 'stress_limit';
    elseif ~kernelFeasible
        status = 'kernel_infeasible';
    else
        status = 'ok';
        feasible = true;
    end
    if isfield(metrics, 'FailureReason')
        message = char(string(metrics.FailureReason));
    end
catch exception
    if startsWith(exception.identifier,'Leveler:Log')
        rethrow(exception);
    end
    feasible = false;
    if strcmp(exception.identifier, 'Leveler:InvalidMetrics')
        status = 'invalid_metrics';
    else
        status = 'kernel_error';
    end
    message = exception.message;
end
end
