function message = compareReplay(app,entry,metrics)
%COMPAREREPLAY Confronta le metriche ricalcolate con quelle del punto originale.
    message = 'Ricalcolo diagnostico; nessuna metrica originale disponibile.';
    originalRMS = NaN;
    originalKappa = NaN;
    originalFile = app.resolveLogFile(entry);
    if ~isempty(originalFile) && isfile(originalFile)
        stored = load(originalFile,'PointTrace');
        if isfield(stored,'PointTrace') && isfield(stored.PointTrace,'Metrics')
            old = stored.PointTrace.Metrics;
            if isfield(old,'Residual_Stress_RMS')
                originalRMS = old.Residual_Stress_RMS;
            end
            if isfield(old,'Curvature'), originalKappa = old.Curvature; end
        end
    elseif (strcmp(char(string(entry.RunID)),'unrecorded') || ...
            strcmp(char(string(entry.RunID)),app.StreamingRunID)) && ...
            ~isempty(app.GridResults) && ...
            entry.EvaluationID >= 1 && ...
            entry.EvaluationID <= numel(app.GridResults.SignedCurvature) && ...
            isequal(entry.Input,app.GridResults.Points(entry.EvaluationID,:))
        originalRMS = app.GridResults.Objectives(entry.EvaluationID,1);
        originalKappa = app.GridResults.SignedCurvature(entry.EvaluationID);
    end
    if isfinite(originalRMS) && isfinite(originalKappa)
        message = sprintf(['Ricalcolo rispetto al punto originale: ' ...
            'Delta RMS %.6g MPa; Delta curvatura %.6g 1/m.'], ...
            metrics.Residual_Stress_RMS-originalRMS, ...
            (metrics.Curvature-originalKappa)*1000);
    end
end
