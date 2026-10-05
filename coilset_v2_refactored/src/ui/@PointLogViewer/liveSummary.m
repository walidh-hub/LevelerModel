function summary = liveSummary(app,index,key)
    summary = [];
    summaries = app.field(app.Manifest,'LiveSummaries',{});
    if iscell(summaries) && numel(summaries) >= index && ...
            isstruct(summaries{index}) && isscalar(summaries{index}) && ...
            strcmp(app.asChar(app.field(summaries{index},'ID','')),key)
        summary = summaries{index};
    end
end
