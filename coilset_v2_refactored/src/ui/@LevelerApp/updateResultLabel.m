function updateResultLabel(app,result)
%UPDATERESULTLABEL Aggiorna il riepilogo del punto visualizzato e l avanzamento del run.
    % Il contatore segue le mappe; i valori descrivono sempre il
    % campione effettivamente visualizzato, anche fra due frame.
    if ~isempty(app.CurrentDetailData)
        p = app.CurrentDetailData.p; metrics = app.CurrentDetailData.Metrics;
        initial = diagnoseInitialStress(p.Initial_Sigma,p.t,p.W);
        label = sprintf(['IN %.4g / OUT %.4g mm\n' ...
            'RMS %.4g -> %.4g MPa\n|curvature| %.4g -> %.4g 1/m'], ...
            p.I_in,p.I_out,initial.RMS,metrics.Residual_Stress_RMS, ...
            abs(p.K0)*1000,abs(metrics.Curvature)*1000);
        label = [label newline sprintf('Residual bending moment %.4g N mm', ...
            metrics.Residual_Bending_Moment)];
        if ~metrics.Feasible
            label = [label newline 'Excluded: ' metrics.FailureReason];
        elseif metrics.No_Contact
            label = [label newline 'No roll contact; end clamps still bend the sheet.'];
        end
    elseif result.EvaluationCount>0
        label = sprintf('%d completed evaluations. Waiting for a converged point detail.', ...
            result.EvaluationCount);
    else
        label = 'Run a simulation or optimize the intermeshes.';
    end
    if isfield(result,'IsPartial') && result.IsPartial && result.EvaluationCount>0
        label = [label newline sprintf('Partial results: %d evaluations',result.EvaluationCount)];
    elseif result.Cancelled
        label = [label newline sprintf('Cancelled: %d evaluated points. Partial results shown.', ...
            result.EvaluationCount)];
    end
    if ~strcmp(app.Lbl_Result.Text,label), app.Lbl_Result.Text = label; end
end
