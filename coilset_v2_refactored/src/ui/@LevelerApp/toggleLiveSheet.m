function toggleLiveSheet(app)
%TOGGLELIVESHEET Gestisce la spunta Live e ripristina lo stato se il collegamento fallisce.
    if app.Check_Live.Value
        try
            app.ConnectLiveSheet();
        catch exception
            % La checkbox cambia prima del callback. Se la sorgente
            % non si apre, ripristinare la modalita' snapshot completa.
            app.disconnectLiveSheet();
            rethrow(exception);
        end
    else
        app.disconnectLiveSheet();
    end
end
