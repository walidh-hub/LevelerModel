function finishCalculation(app)
%FINISHCALCULATION Ripristina i controlli e applica gli aggiornamenti Live rimasti in attesa.
    if isvalid(app) && isgraphics(app.UIFigure)
        app.IsRunning = false;
        app.setControlsEnabled(true);
        if app.LiveRefreshPending, app.refreshLiveSheet(); end
        app.publishResultViews(true);
    end
end
