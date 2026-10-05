function updateViewButtons(app)
%UPDATEVIEWBUTTONS Aggiorna la disponibilita delle viste di risultato e del log.
    early = app.Check_Live.Value;
    hasResult = ~isempty(app.GridResults) && app.GridResults.EvaluationCount>0;
    hasFront = hasResult && ~isempty(app.GridResults.ParetoIndices);
    hasDetail = ~isempty(app.CurrentDetailData);
    app.Btn_Pareto.Enable = matlab.lang.OnOffSwitchState(early || hasFront);
    app.Btn_PointLog.Enable = matlab.lang.OnOffSwitchState(early || hasResult || hasDetail || ~isempty(app.LogManifest));
    app.Btn_ShowStress.Enable = matlab.lang.OnOffSwitchState(early || hasDetail);
    app.Btn_ShowHysteresis.Enable = matlab.lang.OnOffSwitchState(early || hasDetail);
end
