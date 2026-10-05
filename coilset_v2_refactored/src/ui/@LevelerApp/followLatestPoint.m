function followLatestPoint(app)
%FOLLOWLATESTPOINT Mostra l ultimo dettaglio disponibile quando il relativo flag e attivo.
    if app.Check_FollowLatest.Value && ~isempty(app.PendingDetailData)
        app.publishResultViews(true);
    end
end
