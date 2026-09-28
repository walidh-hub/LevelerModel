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

    methods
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

        function updateManifest(app, manifest, isRunning)
            % Aggiorna il run nella stessa finestra. Gli ID restano stabili
            % anche se le voci vengono riordinate o aggiunte al manifest.
            if isempty(app.UIFigure) || ~isgraphics(app.UIFigure), return; end
            previousKey = '';
            if ~isempty(app.SelectedIndex) && ...
                    app.SelectedIndex <= numel(app.Manifest.Entries)
                previousKey = app.entryKey( ...
                    app.Manifest.Entries(app.SelectedIndex), app.SelectedIndex);
            end
            app.Manifest = app.normalizeManifest(manifest);
            if nargin >= 3
                validateattributes(isRunning, {'logical','numeric'}, {'scalar'});
                app.IsRunning = logical(isRunning);
            end
            app.FollowLatestCheckBox.Value = logical(app.FollowLatest);
            count = numel(app.Manifest.Entries);
            if count == 0
                % Il reset del run libera anche le tracce memorizzate: una
                % finestra persistente non deve accumulare tutti i run passati.
                app.ReplayTraces = containers.Map('KeyType','char','ValueType','any');
                app.refreshPointSelector(0);
                app.showEmptyManifest();
                return;
            end
            index = count;
            if ~app.FollowLatest
                index = 1;
                for k = 1:count
                    if strcmp(app.entryKey(app.Manifest.Entries(k),k), previousKey)
                        index = k;
                        break;
                    end
                end
            end
            app.refreshPointSelector(index);
            app.selectPoint(index);
        end

        function selectPoint(app, index)
            % L'indice e' quello del manifest, non l'ID numerico del solver.
            if isempty(app.UIFigure) || ~isgraphics(app.UIFigure), return; end
            validateattributes(index, {'numeric'}, ...
                {'scalar', 'integer', '>=', 1, '<=', numel(app.Manifest.Entries)});
            app.SelectedIndex = index;
            app.PointSelector.Value = index;
            entry = app.Manifest.Entries(index);
            key = app.entryKey(entry,index);
            identity = app.traceIdentity(entry,index,key);
            if strcmp(key,app.RenderedEntryKey) && ...
                    isequaln(entry,app.RenderedEntry) && ...
                    isequaln(identity,app.RenderedTraceIdentity)
                % Appendere un punto non deve azzerare filtri, selezione
                % della fibra, grafici e righe di dettaglio gia' consultate.
                app.renderRunState();
                return;
            end
            if isKey(app.ReplayTraces,key)
                cached = app.ReplayTraces(key);
                app.Trace = cached.Trace;
                app.LoadWarning = '';
                app.DeferredTraceDetails = false;
            else
                [app.Trace, app.LoadWarning] = app.readTrace(entry,index,identity);
            end
            app.RenderedEntryKey = key;
            app.RenderedEntry = entry;
            app.RenderedTraceIdentity = identity;
            app.renderPoint(entry);
        end

        function delete(app)
            if ~isempty(app.UIFigure) && isgraphics(app.UIFigure)
                app.UIFigure.CloseRequestFcn = [];
                delete(app.UIFigure);
            end
        end
    end

    methods (Access = private)
        function manifest = normalizeManifest(~, manifest)
            if ~isstruct(manifest) || ~isscalar(manifest)
                error('Leveler:InvalidLogManifest', ...
                    'Il manifest del log deve essere una struttura scalare.');
            end
            if ~isfield(manifest,'Entries') || isempty(manifest.Entries)
                manifest.Entries = struct('ID', {}, 'EvaluationID', {}, ...
                    'Input', {}, 'Status', {}, 'Source', {}, 'File', {}, ...
                    'Provenance', {}, 'Message', {});
            end
            if ~isstruct(manifest.Entries)
                error('Leveler:InvalidLogManifest', ...
                    'Le voci del manifest devono essere strutture.');
            end
            if ~isfield(manifest,'Folder'), manifest.Folder = ''; end
            if ~isfield(manifest,'RunID'), manifest.RunID = ''; end
            if isfield(manifest,'InMemoryTraces') && ...
                    ~iscell(manifest.InMemoryTraces)
                error('Leveler:InvalidLogManifest', ...
                    'InMemoryTraces deve essere una cella per ciascuna valutazione.');
            end
            if isfield(manifest,'LiveSummaries') && ~iscell(manifest.LiveSummaries)
                error('Leveler:InvalidLogManifest', ...
                    'LiveSummaries deve essere una cella per ciascuna valutazione.');
            end
        end

        function key = entryKey(app, entry, index)
            key = app.asChar(app.field(entry,'ID',''));
            if isempty(key)
                runID = app.asChar(app.field(entry,'RunID',app.Manifest.RunID));
                evalID = app.field(entry,'EvaluationID',index);
                if ~isnumeric(evalID) || ~isscalar(evalID), evalID = index; end
                key = sprintf('%s:%g',runID,evalID);
            end
        end

        function refreshPointSelector(app, selectedIndex)
            entries = app.Manifest.Entries;
            if isempty(entries)
                items = {'In attesa di valutazioni'};
                ids = 0;
                selectedIndex = 0;
            else
                ids = 1:numel(entries);
                previousCount = numel(app.SelectorEntries);
                if previousCount > 0 && numel(entries) >= previousCount && ...
                        isequaln(entries(1:previousCount),app.SelectorEntries)
                    items = app.SelectorItems;
                    firstNew = previousCount+1;
                else
                    items = cell(1,numel(entries));
                    firstNew = 1;
                end
                for k = firstNew:numel(entries)
                    point = app.field(entries(k),'Input',[NaN NaN]);
                    if ~isnumeric(point) || numel(point) < 2, point = [NaN NaN]; end
                    evalID = app.field(entries(k),'EvaluationID',k);
                    if ~isnumeric(evalID) || ~isscalar(evalID), evalID = k; end
                    items{k} = sprintf('#%g | IN %.6g, OUT %.6g mm | %s', ...
                        evalID,point(1),point(2), ...
                        app.asChar(app.field(entries(k),'Status','sconosciuto')));
                end
            end
            app.SelectorEntries = entries;
            app.SelectorItems = items;
            if ~isequal(app.PointSelector.Items,items) || ...
                    ~isequal(app.PointSelector.ItemsData,ids)
                % Rimuovere prima gli indici evita valori non piu' validi
                % quando si passa da un manifest vuoto a uno popolato.
                app.PointSelector.ItemsData = [];
                app.PointSelector.Items = items;
                app.PointSelector.ItemsData = ids;
            end
            app.PointSelector.Value = selectedIndex;
            app.PointSelector.Enable = app.onOff(~isempty(entries));
        end

        function selectPointFromUser(app, index)
            app.FollowLatest = false;
            app.FollowLatestCheckBox.Value = false;
            app.selectPoint(index);
        end

        function changeFollowLatest(app, follow)
            app.FollowLatest = logical(follow);
            if follow && ~isempty(app.Manifest.Entries)
                app.selectPoint(numel(app.Manifest.Entries));
            end
        end

        function identity = traceIdentity(app, entry, index, key)
            if isKey(app.ReplayTraces,key)
                cached = app.ReplayTraces(key);
                identity = struct('Source','replay','Version',cached.Version);
                return;
            end
            % Il riepilogo usa gli stessi risultati fisici appena conclusi.
            % Evita leggere gli eventi MAT mentre il run segue nuovi punti.
            % Una traccia gia' letta resta invece disponibile senza perdere
            % filtri e dettagli quando l'utente torna alla tab Riepilogo.
            alreadyLoaded = strcmp(key,app.RenderedEntryKey) && ...
                strcmpi(app.asChar(app.field(app.Trace,'Provenance','')),'original');
            summary = app.liveSummary(index,key);
            if app.IsRunning && ~alreadyLoaded && ~isempty(summary) && ...
                    strcmp(app.Tabs.SelectedTab.Tag,'LogSummaryTab')
                identity = struct('Source','live-summary','Trace',summary);
                return;
            end
            path = app.asChar(app.field(entry,'File',''));
            if ~isempty(path) && ~app.isAbsolutePath(path)
                path = fullfile(app.asChar(app.Manifest.Folder),path);
            end
            if ~isempty(path) && isfile(path)
                info = dir(path);
                identity = struct('Source','file','Path',path, ...
                    'Bytes',info.bytes,'Modified',info.datenum);
            else
                memory = app.inMemoryTrace(index);
                identity = struct('Source','memory','Path',path,'Trace',memory);
            end
        end

        function trace = inMemoryTrace(app, index)
            trace = [];
            memory = app.field(app.Manifest,'InMemoryTraces',{});
            if iscell(memory) && numel(memory) >= index && ...
                    isstruct(memory{index}) && isscalar(memory{index})
                trace = memory{index};
            end
        end

        function summary = liveSummary(app,index,key)
            summary = [];
            summaries = app.field(app.Manifest,'LiveSummaries',{});
            if iscell(summaries) && numel(summaries) >= index && ...
                    isstruct(summaries{index}) && isscalar(summaries{index}) && ...
                    strcmp(app.asChar(app.field(summaries{index},'ID','')),key)
                summary = summaries{index};
            end
        end

        function createComponents(app)
            app.UIFigure = uifigure('Name', 'Log del punto - Leveler', ...
                'Position', [110 70 1320 850], 'Tag', 'PointLogViewer', ...
                'CloseRequestFcn', @(~,~) delete(app));
            outer = uigridlayout(app.UIFigure, [3 1]);
            outer.RowHeight = {116, '1x', 32};
            outer.Padding = [14 12 14 12];
            outer.RowSpacing = 9;

            header = uigridlayout(outer, [3 3]);
            header.Layout.Row = 1;
            header.ColumnWidth = {'1x', 270, 265};
            header.RowHeight = {28, 40, 24};
            header.ColumnSpacing = 12;
            header.Padding = [0 0 0 0];
            label = uilabel(header, 'Text', 'Punto valutato', ...
                'FontWeight', 'bold');
            label.Layout.Row = 1;
            label.Layout.Column = 1;
            entries = app.Manifest.Entries;
            if isempty(entries)
                items = {'In attesa di valutazioni'};
                itemIDs = 0;
            else
                items = cell(1, numel(entries));
                itemIDs = 1:numel(entries);
                for k = 1:numel(entries)
                    entry = entries(k);
                    point = app.field(entry, 'Input', [NaN NaN]);
                    if ~isnumeric(point) || numel(point) < 2
                        point = [NaN NaN];
                    end
                    evalID = app.field(entry, 'EvaluationID', k);
                    if ~isnumeric(evalID) || ~isscalar(evalID)
                        evalID = k;
                    end
                    items{k} = sprintf('#%g | IN %.6g, OUT %.6g mm | %s', ...
                        evalID, point(1), point(2), ...
                        app.asChar(app.field(entry, 'Status', 'sconosciuto')));
                end
            end
            app.PointSelector = uidropdown(header, 'Items', items, ...
                'ItemsData', itemIDs, 'Value', itemIDs(1), ...
                'Tag', 'LogPointSelector', ...
                'ValueChangedFcn', @(src,~) app.selectPointFromUser(src.Value));
            app.SelectorEntries = entries;
            app.SelectorItems = items;
            app.PointSelector.Layout.Row = 2;
            app.PointSelector.Layout.Column = 1;
            app.StatusLabel = uilabel(header, 'Text', '', ...
                'WordWrap', 'on', 'VerticalAlignment', 'center', ...
                'Tag', 'LogPointStatus');
            app.StatusLabel.Layout.Row = [1 3];
            app.StatusLabel.Layout.Column = 2;
            app.ReplayButton = uibutton(header, 'Text', ...
                'Ricalcola e acquisisci dettaglio', 'Enable', 'off', ...
                'Tag', 'ReplayPointTrace', ...
                'ButtonPushedFcn', @(~,~) app.replaySelected());
            app.ReplayButton.Layout.Row = 2;
            app.ReplayButton.Layout.Column = 3;
            hint = uilabel(header, 'Text', ...
                'Ricalcolo esplicito: risultato distinto dal run originale', ...
                'FontColor', [0.4 0.4 0.4], 'WordWrap', 'on');
            hint.Layout.Row = 1;
            hint.Layout.Column = 3;
            app.FollowLatestCheckBox = uicheckbox(header, ...
                'Text','Segui ultimo punto','Value',app.FollowLatest, ...
                'Tag','LogFollowLatest', ...
                'ValueChangedFcn',@(src,~) app.changeFollowLatest(src.Value));
            app.FollowLatestCheckBox.Layout.Row = 3;
            app.FollowLatestCheckBox.Layout.Column = 1;

            tabs = uitabgroup(outer, 'Tag', 'PointLogTabs', ...
                'SelectionChangedFcn',@(~,~) app.renderActiveTab());
            app.Tabs = tabs;
            tabs.Layout.Row = 2;
            app.createSummaryTab(tabs);
            app.createContactTab(tabs);
            app.createMaterialTab(tabs);
            app.createCurvatureTab(tabs);
            app.createRawTab(tabs);

            footer = uilabel(outer, ...
                'Text', ['La finestra si aggiorna durante il run. ' ...
                    'Il ricalcolo delle tracce non salvate e disponibile a run fermo.'], ...
                'FontColor', [0.35 0.35 0.35], 'WordWrap', 'on');
            footer.Layout.Row = 3;

            if isempty(entries)
                app.PointSelector.Enable = 'off';
            end
        end

        function createSummaryTab(app, tabs)
            tab = uitab(tabs, 'Title', 'Riepilogo','Tag','LogSummaryTab');
            layout = uigridlayout(tab, [2 1]);
            layout.RowHeight = {150, '1x'};
            layout.Padding = [12 12 12 12];
            app.SummaryLabel = uilabel(layout, 'Text', '', ...
                'WordWrap', 'on', 'VerticalAlignment', 'top', ...
                'Tag', 'LogPointSummary');
            app.SummaryLabel.Layout.Row = 1;
            app.MetricsTable = uitable(layout, 'Data', cell(0, 2), ...
                'ColumnName', {'Grandezza', 'Valore'}, ...
                'ColumnWidth', {290, 'auto'}, 'RowName', {}, ...
                'Tag', 'LogPointMetrics');
            app.MetricsTable.Layout.Row = 2;
        end

        function createContactTab(app, tabs)
            tab = uitab(tabs, 'Title', 'Contatto','Tag','LogContactTab');
            app.ContactTab = tab;
            layout = uigridlayout(tab, [3 1]);
            layout.RowHeight = {38, '1x', 220};
            layout.Padding = [12 12 12 12];
            controls = uigridlayout(layout, [1 5]);
            controls.ColumnWidth = {105, 120, 70, 245, '1x'};
            controls.Padding = [0 0 0 0];
            controls.Layout.Row = 1;
            label = uilabel(controls, 'Text', 'Ciclo di contatto:');
            label.Layout.Column = 1;
            app.ContactCycleSelector = uidropdown(controls, ...
                'Items', {'Tutti'}, 'Value', 'Tutti', ...
                'Tag', 'LogContactCycle', ...
                'ValueChangedFcn', @(~,~) app.renderContact());
            app.ContactCycleSelector.Layout.Column = 2;
            label = uilabel(controls, 'Text', 'Evento:');
            label.Layout.Column = 3;
            app.ContactTypeSelector = uidropdown(controls, ...
                'Items', {'Tutti'}, 'Value', 'Tutti', ...
                'Tag', 'LogContactType', ...
                'ValueChangedFcn', @(~,~) app.renderContact());
            app.ContactTypeSelector.Layout.Column = 4;
            hint = uilabel(controls, 'Text', ...
                'Traiettoria libera, QP e contatti finali', ...
                'FontColor', [0.4 0.4 0.4]);
            hint.Layout.Column = 5;
            app.ContactTable = app.makeEventTable(layout, 'LogContactEvents');
            app.ContactTable.Layout.Row = 2;
            app.ContactTable.CellSelectionCallback = ...
                @(src,event) app.showEventDetails(src,event,app.ContactDetails);
            app.ContactDetails = app.makeIndexedTable(layout, 'LogContactDetails');
            app.ContactDetails.Layout.Row = 3;
        end

        function createMaterialTab(app, tabs)
            tab = uitab(tabs, 'Title', 'Materiale e scarico','Tag','LogMaterialTab');
            app.MaterialTab = tab;
            layout = uigridlayout(tab, [3 1]);
            layout.RowHeight = {38, '1x', 220};
            layout.Padding = [12 12 12 12];
            controls = uigridlayout(layout, [1 7]);
            controls.ColumnWidth = {75, 108, 55, 92, 62, 245, '1x'};
            controls.Padding = [0 0 0 0];
            controls.Layout.Row = 1;
            label = uilabel(controls, 'Text', 'Stazione:');
            label.Layout.Column = 1;
            app.MaterialStationSelector = uidropdown(controls, ...
                'Items', {'Tutte'}, 'Value', 'Tutte', ...
                'Tag', 'LogMaterialStation', ...
                'ValueChangedFcn', @(~,~) app.renderMaterial());
            app.MaterialStationSelector.Layout.Column = 2;
            label = uilabel(controls, 'Text', 'Fibra:');
            label.Layout.Column = 3;
            app.MaterialFiberSelector = uidropdown(controls, ...
                'Items', {'Tutte'}, 'Value', 'Tutte', ...
                'Tag', 'LogMaterialFiber', ...
                'ValueChangedFcn', @(~,~) app.renderMaterial());
            app.MaterialFiberSelector.Layout.Column = 4;
            label = uilabel(controls, 'Text', 'Evento:');
            label.Layout.Column = 5;
            app.MaterialTypeSelector = uidropdown(controls, ...
                'Items', {'Tutti'}, 'Value', 'Tutti', ...
                'Tag', 'LogMaterialType', ...
                'ValueChangedFcn', @(~,~) app.renderMaterial());
            app.MaterialTypeSelector.Layout.Column = 6;
            hint = uilabel(controls, 'Text', ...
                'Seleziona una fibra per il ritorno plastico', ...
                'FontColor', [0.4 0.4 0.4]);
            hint.Layout.Column = 7;
            app.MaterialTable = app.makeEventTable(layout, 'LogMaterialEvents');
            app.MaterialTable.Layout.Row = 2;
            app.MaterialTable.CellSelectionCallback = ...
                @(src,event) app.showEventDetails(src,event,app.MaterialDetails);
            app.MaterialDetails = app.makeIndexedTable(layout, 'LogMaterialDetails');
            app.MaterialDetails.Layout.Row = 3;
        end

        function createCurvatureTab(app, tabs)
            tab = uitab(tabs, 'Title', 'Curvatura strip','Tag','LogCurvatureTab');
            layout = uigridlayout(tab, [2 2]);
            layout.ColumnWidth = {'1x', 440};
            layout.RowHeight = {'1x', 46};
            layout.Padding = [12 12 12 12];
            layout.ColumnSpacing = 12;
            app.CurvatureAxes = uiaxes(layout, 'Tag', 'LogCurvatureAxes');
            app.CurvatureAxes.Layout.Row = 1;
            app.CurvatureAxes.Layout.Column = 1;
            app.ensureCurvatureLine();
            xlabel(app.CurvatureAxes,'Posizione x [mm]');
            ylabel(app.CurvatureAxes,'Curvatura [1/m]');
            title(app.CurvatureAxes,'Curvatura lungo la strip');
            grid(app.CurvatureAxes,'on');
            app.CurvatureTable = uitable(layout, 'Data', zeros(0, 3), ...
                'ColumnName', {'x [mm]', 'kappa [1/mm]', 'kappa [1/m]'}, ...
                'ColumnWidth', {110, 130, 130}, 'RowName', {}, ...
                'Tag', 'LogCurvatureArray');
            app.CurvatureTable.Layout.Row = 1;
            app.CurvatureTable.Layout.Column = 2;
            app.CurvatureLabel = uilabel(layout, 'Text', '', ...
                'WordWrap', 'on', 'FontColor', [0.35 0.35 0.35]);
            app.CurvatureLabel.Layout.Row = 2;
            app.CurvatureLabel.Layout.Column = 1;
            app.ExportCurvatureButton = uibutton(layout, ...
                'Text', 'Esporta array x-curvatura (CSV)', 'Enable', 'off', ...
                'Tag', 'ExportPointCurvature', ...
                'ButtonPushedFcn', @(~,~) app.exportCurvature());
            app.ExportCurvatureButton.Layout.Row = 2;
            app.ExportCurvatureButton.Layout.Column = 2;
        end

        function createRawTab(app, tabs)
            tab = uitab(tabs, 'Title', 'Dati grezzi','Tag','LogRawTab');
            app.RawTab = tab;
            layout = uigridlayout(tab, [2 1]);
            layout.RowHeight = {'1x', 46};
            layout.Padding = [12 12 12 12];
            app.RawText = uitextarea(layout, 'Editable', 'off', ...
                'Value', {'Nessuna traccia selezionata.'}, ...
                'Tag', 'LogRawPreview');
            app.RawText.Layout.Row = 1;
            app.ExportTraceButton = uibutton(layout, ...
                'Text', 'Esporta traccia completa (MAT)', 'Enable', 'off', ...
                'Tag', 'ExportPointTrace', ...
                'ButtonPushedFcn', @(~,~) app.exportTrace());
            app.ExportTraceButton.Layout.Row = 2;
        end

        function tableHandle = makeEventTable(~, parent, tag)
            tableHandle = uitable(parent, 'Data', cell(0, 6), ...
                'ColumnName', {'#', 'Evento', 'Ciclo', 'Iterazione', ...
                    'Stazione', 'Fibra'}, ...
                'ColumnWidth', {52, 185, 76, 88, 82, 70}, ...
                'RowName', {}, 'Tag', tag);
        end

        function tableHandle = makeIndexedTable(~, parent, tag)
            tableHandle = uitable(parent, 'Data', cell(0, 4), ...
                'ColumnName', {'Campo', 'Indice', 'Valore', 'Unita'}, ...
                'ColumnWidth', {280, 110, 'auto', 85}, ...
                'RowName', {}, 'Tag', tag);
        end

        function showEmptyManifest(app)
            app.SelectedIndex = [];
            app.Trace = [];
            app.LoadWarning = '';
            app.RenderedEntryKey = '';
            app.RenderedEntry = [];
            app.RenderedTraceIdentity = [];
            app.DeferredTraceDetails = false;
            app.SummaryLabel.Text = ...
                'In attesa di valutazioni. I punti compariranno appena conclusi.';
            app.MetricsTable.Data = cell(0, 2);
            app.populateEventTable(app.ContactTable,[],{});
            app.populateEventTable(app.MaterialTable,[],{});
            app.ContactDetails.Data = cell(0, 4);
            app.MaterialDetails.Data = cell(0, 4);
            app.rebuildContactFilters({});
            app.rebuildMaterialFilters({});
            app.ContactDirty = true;
            app.MaterialDirty = true;
            app.RawDirty = true;
            app.ensureCurvatureLine();
            app.CurvatureLine.XData = [];
            app.CurvatureLine.YData = [];
            app.CurvatureTable.Data = zeros(0, 3);
            app.CurvatureLabel.Text = 'Nessun array di curvatura disponibile.';
            app.RawText.Value = {'Nessun dato disponibile.'};
            app.ReplayButton.Enable = 'off';
            app.ExportCurvatureButton.Enable = 'off';
            app.ExportTraceButton.Enable = 'off';
            app.renderRunState();
        end

        function [trace, warningText] = readTrace(app, entry, index, identity)
            warningText = '';
            trace = app.emptyTrace(entry);
            app.DeferredTraceDetails = false;
            if strcmp(identity.Source,'live-summary')
                trace = app.completeTrace(identity.Trace,entry);
                trace.Provenance = 'original/live-summary';
                trace.Events = cell(0,1);
                app.DeferredTraceDetails = true;
                return;
            end
            path = app.asChar(app.field(entry, 'File', ''));
            if ~isempty(path) && ~app.isAbsolutePath(path)
                path = fullfile(app.asChar(app.Manifest.Folder), path);
            end
            if ~isempty(path) && isfile(path)
                try
                    % La traccia corrente e' gia' conservata da app.Trace.
                    % Le altre restano nei MAT: seguire un run lungo non deve
                    % trattenere in RAM tutti gli array di tutte le valutazioni.
                    stored = load(path,'PointTrace');
                    if ~isfield(stored,'PointTrace') || ...
                            ~isstruct(stored.PointTrace) || ~isscalar(stored.PointTrace)
                        error('Leveler:InvalidPointTrace', ...
                            'Il file MAT non contiene un PointTrace valido.');
                    end
                    trace = app.completeTrace(stored.PointTrace,entry);
                    return;
                catch ex
                    warningText = sprintf('Impossibile leggere la traccia: %s', ex.message);
                end
            elseif ~isempty(path)
                warningText = sprintf('File della traccia non trovato: %s',path);
            else
                warningText = 'Traccia dettagliata non salvata per questo punto.';
            end
            memory = app.inMemoryTrace(index);
            if ~isempty(memory)
                trace = app.completeTrace(memory,entry);
                % Sono risultati reali, ma non una registrazione dei passi
                % interni: non presentarli mai come traccia originale.
                trace.Provenance = 'unrecorded/live-results';
                trace.Events = cell(0,1);
                warningText = 'Risultati disponibili in memoria; iterazioni non registrate.';
            end
        end

        function trace = emptyTrace(app, entry)
            trace = struct('ID', app.field(entry, 'ID', ''), ...
                'RunID', app.field(entry, 'RunID', ...
                    app.field(app.Manifest, 'RunID', '')), ...
                'EvaluationID', app.field(entry, 'EvaluationID', NaN), ...
                'Input', app.field(entry, 'Input', [NaN NaN]), ...
                'Status', app.field(entry, 'Status', ''), ...
                'Source', app.field(entry, 'Source', ''), ...
                'Provenance', 'manifest', 'Metrics', struct(), ...
                'X', [], 'Kappa', [], 'Events', {{}}, ...
                'Message', app.field(entry, 'Message', ''));
        end

        function trace = completeTrace(app, trace, entry)
            if ~isfield(trace, 'Provenance') || isempty(trace.Provenance)
                trace.Provenance = app.field(entry, 'Provenance', 'original');
            end
            defaults = app.emptyTrace(entry);
            names = fieldnames(defaults);
            for k = 1:numel(names)
                name = names{k};
                if ~isfield(trace, name)
                    trace.(name) = defaults.(name);
                end
            end
            trace.Events = app.normalizeEvents(trace.Events);
        end

        function renderPoint(app, entry)
            trace = app.Trace;
            originLabel = app.originLabel();
            app.renderRunState();
            if isempty(trace.Events)
                app.ReplayButton.Text = 'Ricalcola e acquisisci dettaglio';
            else
                app.ReplayButton.Text = 'Ricalcola nuovamente';
            end
            app.renderSummary(entry, originLabel);
            % Le tabelle degli eventi possono avere migliaia di righe. La
            % tab nascosta non richiede filtri, conversioni e payload UI.
            app.ContactDirty = true;
            app.MaterialDirty = true;
            app.RawDirty = true;
            app.clearHiddenEventTables();
            app.renderCurvature();
            if ~isequal(app.Tabs.SelectedTab,app.RawTab)
                app.renderRawHeader();
            end
            app.renderActiveTab();
        end

        function clearHiddenEventTables(app)
            % Una tabella gia' consultata puo' avere un grande payload.
            % Il nuovo punto libera quello nascosto e lo ricrea su richiesta.
            if ~isequal(app.Tabs.SelectedTab,app.ContactTab) && ...
                    ~isempty(app.ContactTable.Data)
                app.ContactTable.Data = cell(0,numel(app.ContactTable.ColumnName));
                app.ContactDetails.Data = cell(0,4);
            end
            if ~isequal(app.Tabs.SelectedTab,app.MaterialTab) && ...
                    ~isempty(app.MaterialTable.Data)
                app.MaterialTable.Data = cell(0,numel(app.MaterialTable.ColumnName));
                app.MaterialDetails.Data = cell(0,4);
            end
        end

        function renderActiveTab(app)
            if isempty(app.Trace) || isempty(app.Tabs) || ...
                    ~isgraphics(app.Tabs) || isempty(app.Tabs.SelectedTab)
                return;
            end
            selected = app.Tabs.SelectedTab;
            if app.DeferredTraceDetails && (isequal(selected,app.ContactTab) || ...
                    isequal(selected,app.MaterialTab) || isequal(selected,app.RawTab))
                % La selezione di una tab di dettaglio legge una sola traccia
                % originale. Non lancia il kernel e non ricrea la finestra.
                app.selectPoint(app.SelectedIndex);
                return;
            end
            if isequal(selected,app.ContactTab) && app.ContactDirty
                app.rebuildContactFilters(app.Trace.Events);
                app.renderContact();
                app.ContactDirty = false;
            elseif isequal(selected,app.MaterialTab) && app.MaterialDirty
                app.rebuildMaterialFilters(app.Trace.Events);
                app.renderMaterial();
                app.MaterialDirty = false;
            elseif isequal(selected,app.RawTab) && app.RawDirty
                app.renderRaw();
                app.RawDirty = false;
            end
        end

        function label = originLabel(app)
            provenance = app.asChar(app.field(app.Trace,'Provenance','manifest'));
            if strcmpi(provenance,'original')
                label = 'Traccia originale del run';
            elseif strcmpi(provenance,'original/live-summary')
                label = 'Riepilogo originale del punto; dettagli disponibili nel file';
            elseif strcmpi(provenance,'replay')
                label = 'Ricalcolo successivo al run';
            elseif strcmpi(provenance,'unrecorded/live-results')
                label = 'Risultati in memoria; iterazioni non registrate';
            else
                label = 'Solo manifest; dettaglio assente';
            end
        end

        function renderRunState(app)
            count = numel(app.Manifest.Entries);
            if app.IsRunning
                runLabel = sprintf('Run in corso: %d valutazioni concluse',count);
            elseif count > 0
                runLabel = sprintf('Run non in esecuzione: %d valutazioni disponibili',count);
            else
                runLabel = 'In attesa di valutazioni';
            end
            if isempty(app.Trace)
                app.StatusLabel.Text = runLabel;
            else
                app.StatusLabel.Text = sprintf('%s\nEsito selezionato: %s\n%s', ...
                    runLabel,app.asChar(app.field(app.Trace,'Status','sconosciuto')), ...
                    app.originLabel());
            end
            app.ReplayButton.Enable = app.onOff(~app.IsRunning && ...
                ~isempty(app.SelectedIndex) && ~isempty(app.ReplayFcn));
        end

        function renderSummary(app, entry, originLabel)
            trace = app.Trace;
            point = app.field(trace, 'Input', [NaN NaN]);
            if ~isnumeric(point) || numel(point) < 2
                point = [NaN NaN];
            end
            note = app.asChar(app.field(trace, 'Message', ''));
            if isempty(note)
                note = app.asChar(app.field(entry, 'Message', ''));
            end
            if ~isempty(app.LoadWarning)
                if ~isempty(note), note = [note newline]; end
                note = [note app.LoadWarning];
            end
            if app.DeferredTraceDetails
                eventLabel = 'Disponibili nel file originale; non ancora caricati';
            else
                eventLabel = sprintf('%d',numel(app.Trace.Events));
            end
            app.SummaryLabel.Text = sprintf([ ...
                'Run: %s   Valutazione: %g   Origine: %s\n' ...
                'Intermesh IN: %.8g mm   OUT: %.8g mm\n' ...
                'Fonte: %s   Stato: %s\n' ...
                'Eventi dettagliati: %s\n%s'], ...
                app.asChar(app.field(trace, 'RunID', '')), ...
                app.field(trace, 'EvaluationID', NaN), originLabel, ...
                point(1), point(2), ...
                app.asChar(app.field(trace, 'Source', '')), ...
                app.asChar(app.field(trace, 'Status', '')), ...
                eventLabel, note);
            metrics = app.field(trace, 'Metrics', struct());
            if ~isstruct(metrics) || ~isscalar(metrics)
                metrics = struct();
            end
            names = fieldnames(metrics);
            rows = cell(numel(names), 2);
            for k = 1:numel(names)
                rows{k, 1} = names{k};
                if strcmp(names{k},'Plastic_Work_Per_Length')
                    rows{k,1} = [names{k} ' [J/m]'];
                elseif strcmp(names{k},'Plastic_Work_Density')
                    rows{k,1} = [names{k} ' [MJ/m^3]'];
                end
                rows{k, 2} = app.valueText(metrics.(names{k}));
            end
            app.MetricsTable.Data = rows;
        end

        function rebuildContactFilters(app, events)
            contact = app.eventIndices(events, {'contact_', 'kernel_contact_cycle'});
            app.ContactEventIndices = contact;
            app.setFilterItems(app.ContactCycleSelector, ...
                app.uniqueEventNumbers(events(contact), {'Cycle', 'ContactCycle'}), 'Tutti');
            app.setTypeFilterItems(app.ContactTypeSelector, events(contact));
        end

        function rebuildMaterialFilters(app, events)
            material = app.eventIndices(events, {'material_', 'unload_'});
            app.MaterialEventIndices = material;
            app.setFilterItems(app.MaterialStationSelector, ...
                app.uniqueEventNumbers(events(material), {'Station', 'StationIndex'}), 'Tutte');
            app.setFilterItems(app.MaterialFiberSelector, ...
                app.uniqueFibers(events(material)), 'Tutte');
            app.setTypeFilterItems(app.MaterialTypeSelector, events(material));
        end

        function setFilterItems(app, selector, values, allLabel)
            items = {allLabel};
            for k = 1:numel(values)
                items{end+1} = sprintf('%g', values(k)); %#ok<AGROW>
            end
            selector.Value = allLabel;
            selector.Items = items;
            selector.Enable = app.onOff(~isempty(values));
        end

        function setTypeFilterItems(app, selector, events)
            kinds = cell(numel(events), 1);
            for k = 1:numel(events)
                kinds{k} = app.asChar(app.field(events{k}, 'Type', ''));
            end
            kinds = unique(kinds(~cellfun(@isempty, kinds)), 'stable');
            selector.Value = 'Tutti';
            selector.Items = [{'Tutti'}; kinds];
            selector.Enable = app.onOff(~isempty(kinds));
        end

        function renderContact(app)
            if isempty(app.Trace), return; end
            events = app.Trace.Events;
            indices = app.ContactEventIndices;
            chosenCycle = app.filterNumber(app.ContactCycleSelector.Value);
            chosenType = app.ContactTypeSelector.Value;
            selected = cell(0, 1);
            numbers = zeros(0, 1);
            for k = indices
                event = events{k};
                if isfinite(chosenCycle) && ...
                        app.eventNumber(event, {'Cycle', 'ContactCycle'}) ~= chosenCycle
                    continue;
                end
                if ~strcmp(chosenType, 'Tutti') && ...
                        ~strcmp(app.asChar(app.field(event, 'Type', '')), chosenType)
                    continue;
                end
                selected{end+1, 1} = event; %#ok<AGROW>
                numbers(end+1, 1) = k; %#ok<AGROW>
            end
            app.populateEventTable(app.ContactTable, numbers, selected);
            app.ContactDetails.Data = cell(0, 4);
        end

        function renderMaterial(app)
            if isempty(app.Trace), return; end
            events = app.Trace.Events;
            indices = app.MaterialEventIndices;
            station = app.filterNumber(app.MaterialStationSelector.Value);
            fiber = app.filterNumber(app.MaterialFiberSelector.Value);
            chosenType = app.MaterialTypeSelector.Value;
            selected = cell(0, 1);
            numbers = zeros(0, 1);
            for k = indices
                event = events{k};
                if isfinite(station) && ...
                        app.eventNumber(event, {'Station', 'StationIndex'}) ~= station
                    continue;
                end
                if ~strcmp(chosenType, 'Tutti') && ...
                        ~strcmp(app.asChar(app.field(event, 'Type', '')), chosenType)
                    continue;
                end
                [include, event] = app.projectFiber(event, fiber);
                if ~include
                    continue;
                end
                selected{end+1, 1} = event; %#ok<AGROW>
                numbers(end+1, 1) = k; %#ok<AGROW>
            end
            app.populateEventTable(app.MaterialTable, numbers, selected);
            app.MaterialDetails.Data = cell(0, 4);
        end

        function showEventDetails(app, tableHandle, event, detailsBox)
            if isempty(event.Indices) || isempty(tableHandle.Data), return; end
            row = event.Indices(1,1);
            if row < 1 || row > size(tableHandle.Data,1), return; end
            number = tableHandle.Data{row,1};
            if ~isnumeric(number) || number < 1 || ...
                    number > numel(app.Trace.Events)
                return;
            end
            original = app.Trace.Events{number};
            fiber = app.filterNumber(app.MaterialFiberSelector.Value);
            if isequal(tableHandle, app.MaterialTable) && isfinite(fiber)
                [~, original] = app.projectFiber(original, fiber);
            end
            names = fieldnames(original);
            rows = cell(0, 4);
            for k = 1:numel(names)
                rows = [rows; app.flattenField(names{k}, ...
                    original.(names{k}), '')]; %#ok<AGROW>
            end
            detailsBox.Data = rows;
        end

        function ensureCurvatureLine(app)
            % plot(ax,[],[]) puo' restituire un array di handle vuoto. Il
            % costruttore della linea crea invece un oggetto anche in attesa.
            if isempty(app.CurvatureLine) || ~isgraphics(app.CurvatureLine)
                app.CurvatureLine = line('Parent',app.CurvatureAxes, ...
                    'XData',[],'YData',[],'Color',[0 0 1], ...
                    'LineWidth',1.4,'Tag','LogCurvatureLine');
            end
        end

        function renderCurvature(app)
            app.ensureCurvatureLine();
            x = app.field(app.Trace, 'X', []);
            kappa = app.field(app.Trace, 'Kappa', []);
            valid = isnumeric(x) && isnumeric(kappa) && isvector(x) && ...
                isvector(kappa) && ~isempty(x) && numel(x) == numel(kappa);
            if valid
                x = x(:);
                kappa = kappa(:);
                curveData = [x kappa 1000*kappa];
                if ~isequaln(app.CurvatureTable.Data,curveData)
                    app.CurvatureLine.XData = x;
                    app.CurvatureLine.YData = curveData(:,3);
                    app.CurvatureTable.Data = curveData;
                end
                app.CurvatureLabel.Text = sprintf( ...
                    '%d campioni; x in mm, kappa originale in 1/mm.', numel(x));
            else
                app.CurvatureLine.XData = [];
                app.CurvatureLine.YData = [];
                app.CurvatureTable.Data = zeros(0, 3);
                app.CurvatureLabel.Text = ...
                    'Array x-curvatura non salvato per questo punto.';
            end
            app.ExportCurvatureButton.Enable = app.onOff(valid);
        end

        function lines = rawHeaderLines(app)
            trace = app.Trace;
            lines = {sprintf('ID: %s',app.asChar(trace.ID)), ...
                sprintf('Run: %s',app.asChar(trace.RunID)), ...
                sprintf('Provenienza: %s',app.asChar(trace.Provenance)), ...
                sprintf('Eventi: %d',numel(trace.Events)), ' '};
        end

        function renderRawHeader(app)
            % L'intestazione resta pronta anche con la tab nascosta, ma il
            % testo di tutti gli eventi si prepara solo quando viene aperta.
            lines = app.rawHeaderLines();
            if app.DeferredTraceDetails
                lines{4} = 'Eventi: disponibili nel file originale, non ancora caricati';
                lines{end+1} = 'Apri Contatto, Materiale o Dati grezzi per leggere il dettaglio originale.';
            elseif isempty(app.Trace.Events)
                lines{end+1} = 'Nessun evento dettagliato salvato.';
            else
                lines{end+1} = 'Apri Dati grezzi per leggere gli eventi della traccia.';
            end
            app.RawText.Value = lines;
            app.ExportTraceButton.Enable = app.onOff(~strcmp( ...
                app.asChar(app.Trace.Provenance),'manifest'));
        end

        function renderRaw(app)
            trace = app.Trace;
            events = trace.Events;
            previewLimit = 1000;
            shown = min(numel(events), previewLimit);
            lines = app.rawHeaderLines();
            for k = 1:shown
                lines{end+1} = sprintf('%d  %s  %s', k, ...
                    app.asChar(app.field(events{k}, 'Type', 'evento')), ...
                    app.eventDetails(events{k})); %#ok<AGROW>
            end
            if shown < numel(events)
                lines{end+1} = sprintf( ...
                    'Anteprima limitata a %d eventi. Esportare il MAT per il resto.', ...
                    previewLimit);
            elseif isempty(events)
                lines{end+1} = 'Nessun evento dettagliato salvato.';
            end
            app.RawText.Value = lines;
            app.ExportTraceButton.Enable = app.onOff(~strcmp( ...
                app.asChar(trace.Provenance), 'manifest'));
        end

        function replaySelected(app)
            if app.IsRunning || isempty(app.SelectedIndex) || ...
                    isempty(app.ReplayFcn), return; end
            index = app.SelectedIndex;
            entry = app.Manifest.Entries(index);
            app.ReplayButton.Enable = 'off';
            drawnow;
            try
                trace = app.ReplayFcn(entry);
                if ~isstruct(trace) || ~isscalar(trace)
                    error('Leveler:InvalidPointTrace', ...
                        'La funzione di ricalcolo non ha restituito una traccia valida.');
                end
                trace = app.completeTrace(trace, entry);
                trace.Provenance = 'replay';
                key = app.entryKey(entry,index);
                app.NextReplayVersion = app.NextReplayVersion+1;
                app.ReplayTraces(key) = struct('Trace',trace, ...
                    'Version',app.NextReplayVersion);
                app.Trace = trace;
                app.LoadWarning = '';
                app.RenderedEntryKey = key;
                app.RenderedEntry = entry;
                app.RenderedTraceIdentity = app.traceIdentity(entry,index,key);
                app.renderPoint(entry);
            catch ex
                uialert(app.UIFigure, ex.message, 'Ricalcolo del punto non riuscito');
                if isgraphics(app.ReplayButton)
                    app.renderRunState();
                end
            end
        end

        function exportCurvature(app)
            data = app.CurvatureTable.Data;
            if isempty(data), return; end
            filename = app.defaultFilename('curvatura', '.csv');
            [file, folder] = uiputfile('*.csv', ...
                'Esporta array x-curvatura', filename);
            if isequal(file, 0), return; end
            try
                curve = array2table(data, 'VariableNames', ...
                    {'X_mm', 'Kappa_inv_mm', 'Kappa_inv_m'});
                writetable(curve, fullfile(folder, file));
            catch ex
                uialert(app.UIFigure, ex.message, 'Esportazione non riuscita');
            end
        end

        function exportTrace(app)
            if isempty(app.Trace), return; end
            filename = app.defaultFilename('traccia', '.mat');
            [file, folder] = uiputfile('*.mat', ...
                'Esporta traccia completa del punto', filename);
            if isequal(file, 0), return; end
            try
                PointTrace = app.Trace;
                save(fullfile(folder, file), 'PointTrace', '-v7.3');
            catch ex
                uialert(app.UIFigure, ex.message, 'Esportazione non riuscita');
            end
        end

        function name = defaultFilename(app, prefix, extension)
            identifier = app.asChar(app.field(app.Trace, 'ID', 'punto'));
            identifier = regexprep(identifier, '[^A-Za-z0-9_-]', '_');
            if isempty(identifier), identifier = 'punto'; end
            name = [prefix '_' identifier extension];
        end

        function indices = eventIndices(app, events, prefixes)
            indices = [];
            for k = 1:numel(events)
                kind = lower(app.asChar(app.field(events{k}, 'Type', '')));
                for p = 1:numel(prefixes)
                    if startsWith(kind, prefixes{p})
                        indices(end+1) = k; %#ok<AGROW>
                        break;
                    end
                end
            end
        end

        function values = uniqueEventNumbers(app, events, names)
            values = zeros(0, 1);
            for k = 1:numel(events)
                value = app.eventNumber(events{k}, names);
                if isfinite(value)
                    values(end+1, 1) = value; %#ok<AGROW>
                end
            end
            values = unique(values);
        end

        function values = uniqueFibers(app, events)
            values = zeros(0, 1);
            for k = 1:numel(events)
                ids = app.fiberIDs(events{k});
                values = [values; ids(:)]; %#ok<AGROW>
            end
            values = unique(values(isfinite(values)));
        end

        function [include, projected] = projectFiber(app, event, fiber)
            projected = event;
            include = true;
            if ~isfinite(fiber), return; end
            ids = app.fiberIDs(event);
            if isempty(ids)
                % Eventi globali dello scarico restano utili per capire
                % il passo di Newton anche quando si seleziona una fibra.
                return;
            end
            position = find(ids == fiber, 1);
            if isempty(position)
                include = false;
                return;
            end
            names = fieldnames(event);
            for k = 1:numel(names)
                value = event.(names{k});
                if isvector(value) && numel(value) == numel(ids) && ...
                        (isnumeric(value) || islogical(value) || ...
                        isstring(value) || iscell(value))
                    if iscell(value)
                        projected.(names{k}) = value{position};
                    else
                        projected.(names{k}) = value(position);
                    end
                end
            end
            projected.Fiber = fiber;
            z = app.field(event, 'Z', []);
            if isnumeric(z) && isvector(z) && fiber <= numel(z)
                projected.Z_mm = z(fiber);
            end
        end

        function ids = fiberIDs(app, event)
            ids = app.field(event, 'FiberIndex', []);
            if isnumeric(ids) && isvector(ids) && ~isempty(ids)
                ids = ids(:);
                return;
            end
            candidates = {'DeltaStrain', 'SigmaNew_MPa', 'Sigma_MPa'};
            for k = 1:numel(candidates)
                values = app.field(event, candidates{k}, []);
                if isnumeric(values) && isvector(values) && numel(values) > 1
                    ids = (1:numel(values))';
                    return;
                end
            end
            ids = zeros(0, 1);
        end

        function populateEventTable(app, tableHandle, numbers, events)
            % Gli eventi non condividono tutti lo stesso schema. Mostriamo
            % l'unione dei campi scalari delle righe filtrate; ogni campo
            % conserva il proprio nome. La tabella scorre orizzontalmente.
            baseNames = {'#', 'Evento', 'Ciclo', 'Iterazione', 'Stazione', 'Fibra'};
            baseWidths = {52, 185, 76, 88, 82, 70};
            represented = {'Type', 'Cycle', 'ContactCycle', 'Iteration', ...
                'Iter', 'Station', 'StationIndex', 'Fiber', 'FiberIndex'};
            scalarNames = cell(0, 1);
            for k = 1:numel(events)
                names = fieldnames(events{k});
                for h = 1:numel(names)
                    name = names{h};
                    if any(strcmp(name, represented)) || ...
                            any(strcmp(name, scalarNames))
                        continue;
                    end
                    if app.isDisplayScalar(events{k}.(name))
                        scalarNames{end+1,1} = name; %#ok<AGROW>
                    end
                end
            end
            headers = [baseNames, scalarNames'];
            widths = baseWidths;
            for h = 1:numel(scalarNames)
                widths{end+1} = min(240, max(120, ...
                    9*numel(scalarNames{h}))); %#ok<AGROW>
            end
            rows = cell(numel(events), numel(headers));
            if ~isempty(rows), rows(:) = {''}; end
            for k = 1:numel(events)
                event = events{k};
                rows{k,1} = numbers(k);
                rows{k,2} = app.asChar(app.field(event, 'Type', ''));
                rows{k,3} = app.numericCell(app.eventNumber(event, ...
                    {'Cycle', 'ContactCycle'}));
                rows{k,4} = app.numericCell(app.eventNumber(event, ...
                    {'Iteration', 'Iter'}));
                rows{k,5} = app.numericCell(app.eventNumber(event, ...
                    {'Station', 'StationIndex'}));
                rows{k,6} = app.numericCell(app.eventNumber(event, ...
                    {'Fiber', 'FiberIndex'}));
                for h = 1:numel(scalarNames)
                    name = scalarNames{h};
                    value = app.field(event, name, []);
                    if app.isDisplayScalar(value)
                        rows{k,6+h} = app.scalarCell(value);
                    end
                end
            end
            if ~isequal(tableHandle.ColumnName(:),headers(:)) || ...
                    ~isequal(tableHandle.ColumnWidth(:),widths(:))
                tableHandle.Data = cell(0,numel(headers));
                tableHandle.ColumnName = headers;
                tableHandle.ColumnWidth = widths;
            end
            tableHandle.Data = rows;
        end

        function yes = isDisplayScalar(~, value)
            yes = ((isnumeric(value) || islogical(value)) && ...
                isscalar(value)) || ...
                (ischar(value) && size(value,1) <= 1) || ...
                (isstring(value) && isscalar(value));
        end

        function result = scalarCell(app, value)
            if ischar(value) || isstring(value)
                result = app.asChar(value);
            elseif islogical(value)
                result = app.onOffText(value);
            elseif isnumeric(value) && isreal(value)
                % UITable arrotonda i numeri nelle celle miste a quattro
                % decimali: i residui di Newton diventerebbero "0.0000".
                % La traccia MAT conserva comunque il valore numerico.
                result = sprintf('%.12g', value);
            elseif isnumeric(value)
                result = mat2str(value, 12);
            else
                result = value;
            end
        end

        function result = numericCell(~, value)
            if isfinite(value), result = value; else, result = ''; end
        end

        function rows = flattenField(app, name, value, index)
            % Un elemento per riga: nessun array viene compresso in testo.
            rows = cell(0, 4);
            unit = app.fieldUnit(name);
            if isstruct(value)
                if isempty(value)
                    rows = {name, '[]', '', unit};
                    return;
                end
                for j = 1:numel(value)
                    childIndex = index;
                    if numel(value) > 1
                        childIndex = [index app.arrayIndex(value,j)];
                    end
                    names = fieldnames(value(j));
                    if isempty(names)
                        rows(end+1,:) = {name, childIndex, '[struct vuota]', unit}; %#ok<AGROW>
                    end
                    for h = 1:numel(names)
                        childName = [name '.' names{h}];
                        rows = [rows; app.flattenField(childName, ...
                            value(j).(names{h}), childIndex)]; %#ok<AGROW>
                    end
                end
                return;
            end
            if iscell(value)
                if isempty(value)
                    rows = {name, '[]', '', unit};
                    return;
                end
                for j = 1:numel(value)
                    childIndex = [index app.arrayIndex(value,j)];
                    rows = [rows; app.flattenField(name, value{j}, ...
                        childIndex)]; %#ok<AGROW>
                end
                return;
            end
            if isnumeric(value) || islogical(value) || isstring(value)
                if isempty(value)
                    rows = {name, '[]', '', unit};
                elseif isscalar(value)
                    if isempty(index), index = '-'; end
                    rows = {name, index, app.scalarCell(value), unit};
                else
                    rows = cell(numel(value), 4);
                    for j = 1:numel(value)
                        rows(j,:) = {name, [index app.arrayIndex(value,j)], ...
                            app.scalarCell(value(j)), unit};
                    end
                end
                return;
            end
            if ischar(value) && size(value,1) > 1
                rows = cell(size(value,1), 4);
                for j = 1:size(value,1)
                    rows(j,:) = {name, sprintf('%s[%d]',index,j), ...
                        strtrim(value(j,:)), unit};
                end
            else
                if isempty(index), index = '-'; end
                rows = {name, index, app.valueText(value), unit};
            end
        end

        function unit = fieldUnit(~, name)
            % Solo unita' esplicite nel nome o inequivocabili (X/Z).
            lowerName = lower(name);
            if endsWith(lowerName,'_j_per_m')
                unit = 'J/m';
            elseif endsWith(lowerName,'_mj_per_m3')
                unit = 'MJ/m^3';
            elseif endsWith(lowerName, '_mpa') || endsWith(lowerName, 'mpa')
                unit = 'MPa';
            elseif contains(lowerName, 'kappa') || ...
                    contains(lowerName, 'curvature') || ...
                    endsWith(lowerName, '_per_mm')
                unit = '1/mm';
            elseif endsWith(lowerName, '_mm') || endsWith(lowerName, 'mm') || ...
                    any(strcmp(lowerName, {'x', 'z', 'context.x', 'context.z'}))
                unit = 'mm';
            else
                unit = '';
            end
        end

        function textIndex = arrayIndex(~, value, linearIndex)
            if isvector(value)
                textIndex = sprintf('[%d]', linearIndex);
                return;
            end
            dims = size(value);
            subscripts = cell(1, numel(dims));
            [subscripts{:}] = ind2sub(dims, linearIndex);
            pieces = cellfun(@num2str, subscripts, 'UniformOutput', false);
            textIndex = ['[' strjoin(pieces, ',') ']'];
        end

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

        function value = eventNumber(app, event, names)
            value = NaN;
            for k = 1:numel(names)
                candidate = app.field(event, names{k}, []);
                if isnumeric(candidate) && isscalar(candidate) && isreal(candidate)
                    value = double(candidate);
                    return;
                end
            end
        end

        function value = filterNumber(~, textValue)
            value = str2double(textValue);
        end

        function result = valueText(app, value)
            if isnumeric(value)
                if isempty(value)
                    result = '[]';
                elseif isscalar(value)
                    result = sprintf('%.9g', value);
                elseif numel(value) <= 8
                    result = mat2str(value, 6);
                else
                    result = sprintf('[%s; %d valori]', ...
                        strjoin(string(size(value)), 'x'), numel(value));
                end
            elseif islogical(value)
                if isscalar(value)
                    result = app.onOffText(value);
                else
                    result = sprintf('[logical; %d valori]', numel(value));
                end
            elseif ischar(value) || (isstring(value) && isscalar(value))
                result = app.asChar(value);
            elseif isstruct(value)
                result = sprintf('[struct; %d campi]', numel(fieldnames(value)));
            elseif iscell(value)
                result = sprintf('[cell; %d elementi]', numel(value));
            else
                result = sprintf('[%s]', class(value));
            end
        end

        function events = normalizeEvents(~, events)
            if isempty(events)
                events = cell(0, 1);
            elseif isstruct(events)
                events = num2cell(events(:));
            elseif iscell(events)
                events = events(:);
                valid = cellfun(@(item) isstruct(item) && isscalar(item), events);
                events = events(valid);
            else
                events = cell(0, 1);
            end
        end

        function value = field(~, source, name, default)
            value = default;
            if isstruct(source) && isscalar(source) && isfield(source, name)
                value = source.(name);
            end
        end

        function value = asChar(~, source)
            if ischar(source)
                value = source;
            elseif isstring(source) && isscalar(source)
                value = char(source);
            else
                value = '';
            end
        end

        function enabled = onOff(~, condition)
            if condition, enabled = 'on'; else, enabled = 'off'; end
        end

        function value = onOffText(~, condition)
            if condition, value = 'true'; else, value = 'false'; end
        end

        function absolute = isAbsolutePath(~, path)
            absolute = startsWith(path, '\\') || ...
                ~isempty(regexp(path, '^[A-Za-z]:[\\/]', 'once')) || ...
                startsWith(path, '/');
        end
    end
end
