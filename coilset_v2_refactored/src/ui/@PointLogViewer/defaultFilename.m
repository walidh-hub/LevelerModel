function name = defaultFilename(app, prefix, extension)
    identifier = app.asChar(app.field(app.Trace, 'ID', 'punto'));
    identifier = regexprep(identifier, '[^A-Za-z0-9_-]', '_');
    if isempty(identifier), identifier = 'punto'; end
    name = [prefix '_' identifier extension];
end
