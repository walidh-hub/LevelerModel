function onLiveSheetChanged(app)
%ONLIVESHEETCHANGED Gestisce un cambiamento della lamiera, rinviandolo durante un run.
    if ~isvalid(app) || ~isgraphics(app.UIFigure), return; end
    if app.IsRunning
        % Il run conserva lo snapshot iniziale. I nuovi dati vengono
        % applicati alla fine, senza mescolare materiali nella griglia.
        app.LiveRefreshPending = true;
        app.setLiveIndicator(false, ...
            'Sheet edited during the run: new inputs will be applied when it ends.');
        return;
    end
    app.refreshLiveSheet();
end
