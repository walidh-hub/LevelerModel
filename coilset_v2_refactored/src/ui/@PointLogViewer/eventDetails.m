function details = eventDetails(app, event)
    if ~isstruct(event) || ~isscalar(event)
        details = app.valueText(event);
        return;
    end
    names = fieldnames(event);
    parts = cell(0, 1);
    for k = 1:numel(names)
        if strcmp(names{k}, 'Type'), continue; end
        parts{end+1, 1} = sprintf('%s=%s', names{k}, ...
            app.valueText(event.(names{k}))); %#ok<AGROW>
    end
    details = strjoin(parts, ' | ');
end
