function saveSheet(app, filename)
    Sheet = app.getSheet();
    if ~strcmp(Sheet.Initial.Reference, 'free')
        error('Coilset:InitialStateNotFree', ...
            'Release the legacy loaded state before exporting a free sheet.');
    end
    showConfirmation = nargin < 2;
    if showConfirmation
        [file, folder] = uiputfile('*.sheet', 'Save coilset sheet');
        if isequal(file, 0), return; end
        filename = fullfile(folder, file);
    end
    save(filename, 'Sheet', '-mat');
    if showConfirmation
        uialert(app.ControlFigure, 'Sheet saved successfully.', 'Saved', 'Icon', 'success');
    end
end
