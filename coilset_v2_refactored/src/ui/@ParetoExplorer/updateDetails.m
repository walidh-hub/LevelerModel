function updateDetails(app)
    counts = sprintf('%d punti nei limiti su %d ammissibili.\n%d simulazioni complessive.', ...
        nnz(app.Eligible), nnz(app.Result.Feasible), app.Result.EvaluationCount);
    if isfield(app.Result, 'Cancelled') && app.Result.Cancelled
        % IsPartial descrive un run ancora in corso. Anche dopo
        % l'arresto volontario il campione resta incompleto.
        summary = sprintf('Run annullato: risultati parziali.\n%s', counts);
    elseif isempty(app.Result.Points)
        summary = sprintf('In attesa dati.\n%s', counts);
    elseif isfield(app.Result, 'IsPartial') && app.Result.IsPartial
        phase = '';
        if isfield(app.Result, 'Phase') && ~isempty(app.Result.Phase)
            phase = sprintf(' (%s)', char(app.Result.Phase));
        end
        summary = sprintf('Risultati parziali%s.\n%s', phase, counts);
    else
        summary = counts;
    end
    app.setLabelText(app.SummaryLabel, summary);
    if isempty(app.SelectedIndex)
        if app.PointSelector.Value ~= 0, app.PointSelector.Value = 0; end
        app.setLabelText(app.DetailLabel, app.UnselectedText);
        app.setEnabled(app.ApplyButton, false);
        return;
    end
    index = app.SelectedIndex;
    if app.PointSelector.Value ~= index, app.PointSelector.Value = index; end
    point = app.Result.Points(index, :);
    values = app.Result.Objectives(index, :);
    if app.Eligible(index)
        state = 'Soluzione nei limiti impostati';
    else
        state = 'Soluzione ESCLUSA dai limiti impostati';
    end
    if ismember(index, app.Result.ParetoIndices)
        membership = 'Punto della frontiera campionata';
    else
        membership = 'Punto dominato da un altro campione';
    end
    detail = sprintf([ ...
        'Campione n. %d\n\nIntermesh ingresso: %.6g mm\n' ...
        'Intermesh uscita: %.6g mm\n\n' ...
        'Tensione residua RMS: %.6g MPa\n' ...
        '|Curvatura finale|: %.6g 1/m\n\n%s\n\n%s'], ...
        index, point(1), point(2), values(1), values(2), membership, state);
    app.setLabelText(app.DetailLabel, detail);
    app.setEnabled(app.ApplyButton, ~isempty(app.ApplyFcn));
end
