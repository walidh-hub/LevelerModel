classdef LevelerApp < matlab.apps.AppBase
    %LEVELERAPP Interfaccia del modello longitudinale e dell'ottimizzazione.
    % Il calcolo vive in Leveler_Kernel / optimizeIntermesh. Questa classe
    % raccoglie gli input e disegna i risultati, senza leggi di materiale.

    % Le implementazioni sono nei file omonimi di questa cartella @LevelerApp.
    % README.md indica il file da modificare per ogni comportamento dell'app.
    properties (Access = public)
        UIFigure
        GridLayoutMain
        LeftSidebar
        DashboardGrid
        Edit_N, Edit_P, Edit_Diameter, Edit_L_before, Edit_L_after
        Edit_I_in, Edit_I_out
        Drop_AxisX, Edit_MinX, Edit_MaxX
        Drop_AxisY, Edit_MinY, Edit_MaxY
        Btn_Run, Btn_Simulate, Btn_LoadSheet, Btn_Pareto, Btn_PointLog
        Check_Live, Lamp_Live
        Check_ShowParetoMarkers
        Check_FollowLatest
        Btn_ShowStress, Btn_ShowHysteresis
        Lbl_SheetInfo, Lbl_Result
        Ax_Machine, Ax_Curvature, Ax_Plastic, Ax_StressMap, Ax_CurvMap
        CurrentSheetData = []
        GridResults = []
        CurrentDetailData = []
        ParetoWindow = []
        LoggingOptions = []
        LogManifest = []
        PointLogWindow = []
    end

    properties (SetAccess = private)
        LiveSheetApp = []
        LiveSheetValid = false
    end

    properties (Access = private)
        IsRunning = false
        DetailWindows = gobjects(0)
        StressWindow = gobjects(0)
        StressLayout = gobjects(0)
        StressAxes = gobjects(0)
        HysteresisWindow = gobjects(0)
        HysteresisAxes = gobjects(0)
        HysteresisLabel = gobjects(0)
        HysteresisSlider = gobjects(0)
        SessionMenu
        ActiveLogger = []
        SelectedLogID = ''
        LiveSheetProvider = []
        LiveSheetListeners = {}
        LastSheetEditor = []
        LiveRefreshPending = false
        LiveInputError = ''
        LastEvaluationData = []
        PendingDetailData = []
        StreamPointTraces = {}
        StreamRunCounter = 0
        StreamingRunID = ''
        ManualPointCounter = 0
        ManualPointID = ''
        LastPlotRefreshClock = []
        LastPlotRenderSeconds = 0
        LastDetailRefreshClock = []
        LastDetailRenderSeconds = 0
        PlotsRedrawnSinceFlush = false
        DetailRedrawnSinceFlush = false
        LastRenderedDetailKey = []
        DetailPlotGraphics = []
        HysteresisGraphics = []
        MapGraphics = {[],[]}
        StreamLogEntries = []
        LogSummaryCache = []
        KnownLogEntryCounts = []
    end

    % Costruzione e rilascio: la classe possiede le finestre e i listener.
    methods (Access = public)
        function app = LevelerApp(visibility, liveSheetProvider)
            % visibility='off' serve per le verifiche automatiche dell'UI.
            if nargin < 1, visibility = 'on'; end
            if nargin < 2, liveSheetProvider = []; end
            assert(isempty(liveSheetProvider) || isa(liveSheetProvider,'function_handle'), ...
                'Leveler:InvalidLiveProvider','La sorgente Live deve essere una callback.');
            app.LiveSheetProvider = liveSheetProvider;
            app.LoggingOptions = normalizeLoggingOptions();
            app.createComponents(visibility);
        end

        function delete(app)
            app.detachLiveListeners();
            app.closePareto();
            if ~isempty(app.PointLogWindow) && isvalid(app.PointLogWindow)
                delete(app.PointLogWindow);
            end
            delete(app.DetailWindows(isgraphics(app.DetailWindows)));
            if isgraphics(app.UIFigure), delete(app.UIFigure); end
        end
    end

    % API pubblica: lamiera e collegamento Live
    methods (Access = public)
        ConnectLiveSheet(app, sheetApp)
        disconnectLiveSheet(app)
        setSheet(app, sheet)
    end

    % API pubblica: calcoli, Pareto e sessioni
    methods (Access = public)
        result = runOptimization(app, options)
        selectIntermesh(app, inlet, outlet, source)
        openPareto(app)
        saveSession(app, filename)
        sheet = exportExitSheet(app, filename)
        loadSession(app, filename)
    end

    % Input della macchina, caricamento e collegamento Live
    methods (Access = private)
        p = readParameters(app)
        loadSheet(app)
        sheet = reviewLegacySheet(app, sheet)
        requireFreeSheet(app, sheet)
        applySheetSnapshot(app,sheet)
        toggleLiveSheet(app)
        detachLiveListeners(app)
        onLiveSheetChanged(app)
        onLiveSheetClosed(app)
        refreshLiveSheet(app)
        ensureLiveSheet(app)
        markLiveUnavailable(app,message)
        setLiveIndicator(app,valid,message)
    end

    % Costruzione UI, avvio e chiusura dei calcoli
    methods (Access = private)
        createComponents(app, visibility)
        prepareAnalysis(app)
        runSafely(app, action)
        setControlsEnabled(app, enabled)
        updateViewButtons(app)
        finishCalculation(app)
        closeProgress(app, progress)
        requestClose(app)
    end

    % Pubblicazione progressiva dei risultati e selezione
    methods (Access = private)
        result = viewResult(app)
        publishResultViews(app,force)
        displayPoint(app,data,drawMaps)
        followLatestPoint(app)
        updateResultLabel(app,result)
        invalidateResults(app)
        closePareto(app)
    end

    % Mappe, geometria, tensioni per rullo e isteresi
    methods (Access = private)
        drawObjectiveMaps(app, selected)
        toggleParetoMarkers(app)
        onMapClick(app, event)
        drawDetailPlots(app)
        openStressWindow(app)
        refreshDetailWindows(app)
        refreshStressWindow(app)
        openHysteresisWindow(app)
        refreshHysteresisWindow(app)
        drawHysteresisFiber(app)
    end

    % Log, ricalcolo dei punti e persistenza delle sessioni
    methods (Access = private)
        openLoggingSettings(app)
        mergeLogManifest(app,manifest)
        portable = portableLogManifest(app,sessionFile)
        yes = isAbsoluteLogPath(app,path)
        file = resolveLogFile(app,entry)
        manifest = pointLogManifest(app)
        openPointLog(app)
        refreshPointLogWindow(app)
        trace = replayPoint(app,entry)
        message = compareReplay(app,entry,metrics)
        validateSavedResults(app, r, bounds)
    end
end
