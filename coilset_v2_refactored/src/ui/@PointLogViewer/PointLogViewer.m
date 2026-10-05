classdef PointLogViewer < handle
    %POINTLOGVIEWER Consultazione delle tracce di un punto di ottimizzazione.
    % viewer = PointLogViewer(manifest, initialIndex, replayFcn)
    %
    % Il manifest elenca anche le valutazioni fallite e quelle per cui non
    % esiste un file di dettaglio. replayFcn(entry) e' chiamata solo quando
    % l'utente preme il pulsante di ricalcolo. Una traccia ricalcolata non
    % viene mai presentata come traccia originale del run.
    % Ogni file MAT contiene PointTrace con Metrics, X, Kappa ed Events;
    % Type degli eventi inizia con contact_, material_, unload_ o kernel_.

    properties
        UIFigure
        PointSelector
        SelectedIndex = []
        FollowLatest = true
    end

    properties (SetAccess = private)
        IsRunning = false
    end

    properties (Access = private)
        Manifest
        ReplayFcn
        ReplayTraces
        NextReplayVersion = 0
        Trace
        LoadWarning = ''
        RenderedEntryKey = ''
        RenderedEntry
        RenderedTraceIdentity
        SelectorEntries = struct([])
        SelectorItems = {}
        Tabs
        ContactTab
        MaterialTab
        RawTab
        ContactEventIndices = []
        MaterialEventIndices = []
        ContactDirty = true
        MaterialDirty = true
        RawDirty = true
        DeferredTraceDetails = false

        StatusLabel
        FollowLatestCheckBox
        ReplayButton
        SummaryLabel
        MetricsTable
        ContactCycleSelector
        ContactTypeSelector
        ContactTable
        ContactDetails
        MaterialStationSelector
        MaterialFiberSelector
        MaterialTypeSelector
        MaterialTable
        MaterialDetails
        CurvatureAxes
        CurvatureLine = gobjects(0)
        CurvatureTable
        CurvatureLabel
        ExportCurvatureButton
        RawText
        ExportTraceButton
    end

    % MANUTENZIONE: proprieta, eventi e ciclo di vita sono definiti qui.
    % Ogni altro metodo e nel file omonimo di questa cartella @PointLogViewer.
    % README.md contiene la mappa per responsabilita.

    methods
        % Ciclo di vita della finestra
        function app = PointLogViewer(manifest, initialIndex, replayFcn)
            if nargin < 1 || isempty(manifest)
                manifest = struct();
            end
            if nargin < 2, initialIndex = []; end
            if nargin < 3, replayFcn = []; end
            if ~isempty(replayFcn) && ~isa(replayFcn, 'function_handle')
                error('Leveler:InvalidCallback', ...
                    'Il ricalcolo del punto richiede una funzione callback.');
            end
            app.Manifest = app.normalizeManifest(manifest);
            app.ReplayFcn = replayFcn;
            app.ReplayTraces = containers.Map('KeyType','char','ValueType','any');
            app.createComponents();

            if isempty(app.Manifest.Entries)
                app.showEmptyManifest();
            else
                if isempty(initialIndex) || ~isnumeric(initialIndex) || ...
                        ~isscalar(initialIndex) || ~isfinite(initialIndex) || ...
                        initialIndex ~= fix(initialIndex) || initialIndex < 1 || ...
                        initialIndex > numel(app.Manifest.Entries)
                    initialIndex = 1;
                end
                app.selectPoint(initialIndex);
            end
        end

        function delete(app)
            if ~isempty(app.UIFigure) && isgraphics(app.UIFigure)
                app.UIFigure.CloseRequestFcn = [];
                delete(app.UIFigure);
            end
        end

        % Ingresso dati e selezione pubblica
        updateManifest(app, manifest, isRunning)
        selectPoint(app, index)

    end

    methods (Access = private)
        % Manifest e identita delle tracce
        manifest = normalizeManifest(~, manifest)
        key = entryKey(app, entry, index)
        identity = traceIdentity(app, entry, index, key)
        trace = inMemoryTrace(app, index)
        summary = liveSummary(app,index,key)

        % Elenco punti e inseguimento del run
        refreshPointSelector(app, selectedIndex)
        selectPointFromUser(app, index)
        changeFollowLatest(app, follow)

        % Costruzione della finestra
        createComponents(app)
        createSummaryTab(app, tabs)
        createContactTab(app, tabs)
        createMaterialTab(app, tabs)
        createCurvatureTab(app, tabs)
        createRawTab(app, tabs)
        tableHandle = makeEventTable(~, parent, tag)
        tableHandle = makeIndexedTable(~, parent, tag)

        % Lettura e completamento delle tracce
        showEmptyManifest(app)
        [trace, warningText] = readTrace(app, entry, index, identity)
        trace = emptyTrace(app, entry)
        trace = completeTrace(app, trace, entry)

        % Coordinamento del disegno
        renderPoint(app, entry)
        clearHiddenEventTables(app)
        renderActiveTab(app)
        label = originLabel(app)
        renderRunState(app)
        renderSummary(app, entry, originLabel)

        % Filtri, contatti e materiale
        rebuildContactFilters(app, eventList)
        rebuildMaterialFilters(app, eventList)
        setFilterItems(app, selector, values, allLabel)
        setTypeFilterItems(app, selector, eventList)
        renderContact(app)
        renderMaterial(app)
        showEventDetails(app, tableHandle, event, detailsBox)

        % Curvatura e dati grezzi
        ensureCurvatureLine(app)
        renderCurvature(app)
        lines = rawHeaderLines(app)
        renderRawHeader(app)
        renderRaw(app)

        % Ricalcolo ed esportazione
        replaySelected(app)
        exportCurvature(app)
        exportTrace(app)
        name = defaultFilename(app, prefix, extension)

        % Selezione e proiezione degli eventi
        indices = eventIndices(app, eventList, prefixes)
        values = uniqueEventNumbers(app, eventList, names)
        values = uniqueFibers(app, eventList)
        [include, projected] = projectFiber(app, event, fiber)
        ids = fiberIDs(app, event)
        value = eventNumber(app, event, names)
        value = filterNumber(~, textValue)
        eventList = normalizeEvents(~, eventList)

        % Presentazione dei valori nelle tabelle
        populateEventTable(app, tableHandle, numbers, eventList)
        yes = isDisplayScalar(~, value)
        result = scalarCell(app, value)
        result = numericCell(~, value)
        rows = flattenField(app, name, value, index)
        unit = fieldUnit(~, name)
        textIndex = arrayIndex(~, value, linearIndex)
        details = eventDetails(app, event)
        result = valueText(app, value)

        % Utilita di conversione
        value = field(~, source, name, default)
        value = asChar(~, source)
        enabled = onOff(~, condition)
        value = onOffText(~, condition)
        absolute = isAbsolutePath(~, path)

    end
end
