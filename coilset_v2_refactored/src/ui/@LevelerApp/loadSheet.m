function loadSheet(app)
%LOADSHEET Carica un file lamiera e applica la revisione dello stato iniziale.
    [file, folder] = uigetfile('*.sheet','Select Sheet File');
    if isequal(file,0), return; end
    loaded = load(fullfile(folder,file),'-mat');
    assert(isfield(loaded,'Sheet'),'Leveler:SheetFile','Il file non contiene Sheet.');
    sheet = normalizeSheet(loaded.Sheet);
    if strcmp(sheet.Initial.Reference,'legacy-loaded')
        sheet = app.reviewLegacySheet(sheet);
        if isempty(sheet), return; end
    end
    app.setSheet(sheet);
end
