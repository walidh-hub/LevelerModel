function invalidateResults(app)
%INVALIDATERESULTS Azzera risultati e cache grafiche preservando le finestre di dettaglio.
    % Invalidare i dati non equivale a chiudere le viste dell'utente.
    % Le stesse finestre tornano in attesa e ricevono il run successivo.
    app.GridResults = [];
    app.CurrentDetailData = [];
    app.LogManifest = [];
    app.SelectedLogID = '';
    app.LastEvaluationData = [];
    app.PendingDetailData = [];
    app.StreamRunCounter = app.StreamRunCounter+1;
    app.StreamingRunID = sprintf('live-results-%d',app.StreamRunCounter);
    app.ManualPointID = '';
    app.StreamPointTraces = {};
    app.StreamLogEntries = [];
    app.LogSummaryCache = [];
    app.KnownLogEntryCounts = [];
    app.LastPlotRefreshClock = [];
    app.LastPlotRenderSeconds = 0;
    app.LastDetailRefreshClock = [];
    app.LastDetailRenderSeconds = 0;
    app.PlotsRedrawnSinceFlush = false;
    app.DetailRedrawnSinceFlush = false;
    app.LastRenderedDetailKey = [];
    app.DetailPlotGraphics = [];
    app.MapGraphics = {[],[]};
    app.Lbl_Result.Text = 'Run a simulation or optimize the intermeshes.';
    axesList = [app.Ax_Machine app.Ax_Curvature app.Ax_Plastic ...
        app.Ax_StressMap app.Ax_CurvMap];
    for ax = axesList, cla(ax); colorbar(ax,'off'); end
    if ~isempty(app.ParetoWindow) && isvalid(app.ParetoWindow)
        app.ParetoWindow.updateResult(app.viewResult(),true);
    end
    app.refreshPointLogWindow();
    app.refreshDetailWindows();
    app.updateViewButtons();
end
