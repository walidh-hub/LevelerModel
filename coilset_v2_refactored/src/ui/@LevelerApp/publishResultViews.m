function publishResultViews(app,force)
%PUBLISHRESULTVIEWS Aggiorna mappe e dettagli con ritmi separati durante il calcolo.
    % I dati arrivano ad ogni evaluation. Mappe e Pareto hanno un
    % ritmo rapido; macchina, viste per rullo e log uno indipendente.
    if nargin < 2, force = false; end
    plotsElapsed = Inf; detailElapsed = Inf;
    if ~isempty(app.LastPlotRefreshClock), plotsElapsed = toc(app.LastPlotRefreshClock); end
    if ~isempty(app.LastDetailRefreshClock), detailElapsed = toc(app.LastDetailRefreshClock); end
    [plotsDue,detailDue] = viewRefreshDue(force,plotsElapsed,detailElapsed, ...
        app.LastPlotRenderSeconds,app.LastDetailRenderSeconds);
    % Un nuovo dettaglio richiede anche marker e Pareto aggiornati.
    plotsDue = plotsDue || detailDue;
    if ~plotsDue && ~detailDue, return; end
    result = app.viewResult();
    plotsSeconds = 0;
    if plotsDue
        plotClock = tic;
        if ~isempty(app.ParetoWindow) && isvalid(app.ParetoWindow)
            app.ParetoWindow.updateResult(result);
        end
        plotsSeconds = toc(plotClock);
    end
    if detailDue
        detailClock = tic;
        if app.Check_FollowLatest.Value && ~isempty(app.PendingDetailData)
            pending = app.PendingDetailData;
            if isempty(app.CurrentDetailData) || ...
                    ~isequaln(app.CurrentDetailData.p,pending.p) || ...
                    ~isequaln(app.CurrentDetailData.Metrics,pending.Metrics)
                app.CurrentDetailData = pending;
            end
        end
        if ~isempty(app.CurrentDetailData)
            app.displayPoint(app.CurrentDetailData,false);
        end
        % Anche i fallimenti e un dettaglio fissato hanno nuovi log.
        app.refreshPointLogWindow();
        app.updateViewButtons();
        app.LastDetailRenderSeconds = toc(detailClock);
        app.LastDetailRefreshClock = tic;
        app.DetailRedrawnSinceFlush = true;
    end
    if plotsDue
        plotClock = tic;
        selected = [];
        if ~isempty(app.CurrentDetailData)
            selected = [app.CurrentDetailData.p.I_in app.CurrentDetailData.p.I_out];
        end
        if result.EvaluationCount>0, app.drawObjectiveMaps(selected); end
        app.updateResultLabel(result);
        app.LastPlotRenderSeconds = plotsSeconds+toc(plotClock);
        app.LastPlotRefreshClock = tic;
        app.PlotsRedrawnSinceFlush = true;
    end
end
