function key = entryKey(app, entry, index)
    key = app.asChar(app.field(entry,'ID',''));
    if isempty(key)
        runID = app.asChar(app.field(entry,'RunID',app.Manifest.RunID));
        evalID = app.field(entry,'EvaluationID',index);
        if ~isnumeric(evalID) || ~isscalar(evalID), evalID = index; end
        key = sprintf('%s:%g',runID,evalID);
    end
end
