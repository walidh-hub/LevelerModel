function setLiveIndicator(app,valid,message)
%SETLIVEINDICATOR Aggiorna il colore e la descrizione dell indicatore Live.
    if valid
        app.Lamp_Live.Color = [0 0.65 0.15];
    else
        app.Lamp_Live.Color = [0.75 0.1 0.1];
    end
    app.Lamp_Live.Tooltip = message;
    app.Check_Live.Tooltip = message;
end
