function loadSheet(app, filename)
    data = load(filename, '-mat');
    if ~isfield(data, 'Sheet')
        error('Coilset:InvalidSheet', 'The file must contain a variable named Sheet.');
    end
    app.setSheet(data.Sheet);
end
