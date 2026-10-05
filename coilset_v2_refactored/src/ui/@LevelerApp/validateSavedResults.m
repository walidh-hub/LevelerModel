function validateSavedResults(~, r, bounds)
%VALIDATESAVEDRESULTS Controlla la coerenza dei risultati caricati da una sessione.
    fields = {'X','Y','S','C','Fail','Base','Points','Objectives','Feasible','ParetoIndices'};
    assert(isstruct(r) && all(isfield(r,fields)), 'Leveler:SessionResults','Risultati incompleti.');
    validateLevelerParameters(r.Base);
    assert(isequal(size(r.X),size(r.Y),size(r.S),size(r.C),size(r.Fail)), ...
        'Leveler:SessionResults','Dimensioni delle mappe incoerenti.');
    validateattributes(r.Points,{'numeric'},{'2d','ncols',2,'finite','real'});
    validateattributes(r.Objectives,{'numeric'},{'size',size(r.Points),'real'});
    assert(numel(r.Feasible)==size(r.Points,1), 'Leveler:SessionResults','Maschera non valida.');
    assert(all(r.Points>=bounds(:,1)' & r.Points<=bounds(:,2)','all'), ...
        'Leveler:SessionResults','Punti fuori dagli intervalli.');
    valid = r.Feasible(:);
    assert(all(isfinite(r.Objectives(valid,:)) & r.Objectives(valid,:)>=0,'all'), ...
        'Leveler:SessionResults','Obiettivi non validi.');
    assert(isequal(sort(r.ParetoIndices(:)),find(paretoMask(r.Objectives,valid))), ...
        'Leveler:SessionResults','Frontiera di Pareto incoerente.');
end
