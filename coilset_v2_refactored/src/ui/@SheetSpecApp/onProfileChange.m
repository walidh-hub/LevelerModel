function onProfileChange(app)
    % Una nuova forma digitata non eredita l'etichetta di misura del
    % profilo precedente. L'utente puo' poi dichiararne la provenienza.
    if strcmp(app.ReferenceSheet.Initial.Reference, 'free')
        app.Drop_Source.Value = 'assumed';
    end
    app.updatePlots();
end
