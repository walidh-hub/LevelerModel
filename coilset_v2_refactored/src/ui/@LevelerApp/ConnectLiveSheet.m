function ConnectLiveSheet(app, sheetApp)
%CONNECTLIVESHEET Collega un editor SheetSpecApp e ascolta i cambiamenti della lamiera.
    % Collegamento esplicito all'editor: niente file temporanei,
    % variabili globali o ricerca di finestre per titolo.
    assert(~app.IsRunning,'Leveler:Busy','Attendere la fine del calcolo.');
    if nargin < 2 || isempty(sheetApp)
        if ~isempty(app.LiveSheetApp) && isvalid(app.LiveSheetApp)
            sheetApp = app.LiveSheetApp;
        elseif ~isempty(app.LastSheetEditor) && isvalid(app.LastSheetEditor)
            sheetApp = app.LastSheetEditor;
        elseif ~isempty(app.LiveSheetProvider)
            sheetApp = app.LiveSheetProvider();
        else
            sheetApp = [];
        end
        % La Suite puo' essere stata chiusa mentre il simulatore
        % resta aperto: in quel caso l'editor diventa autonomo.
        if isempty(sheetApp)
            sheet = app.CurrentSheetData;
            if isempty(sheet), sheet = normalizeSheet(); end
            sheetApp = SheetSpecApp(sheet,char(app.UIFigure.Visible));
        end
    end
    assert(isa(sheetApp,'SheetSpecApp') && isscalar(sheetApp) && ...
        isvalid(sheetApp) && isgraphics(sheetApp.ControlFigure), ...
        'Leveler:InvalidLiveSource','Collegare una pagina SheetSpecApp aperta.');
    app.detachLiveListeners();
    app.LiveSheetApp = sheetApp;
    app.LastSheetEditor = sheetApp;
    app.Check_Live.Value = true;
    app.LiveRefreshPending = false;
    app.LiveSheetListeners = { ...
        addlistener(sheetApp,'SheetChanged',@(~,~) app.onLiveSheetChanged()), ...
        addlistener(sheetApp,'ObjectBeingDestroyed',@(~,~) app.onLiveSheetClosed())};
    app.refreshLiveSheet();
end
