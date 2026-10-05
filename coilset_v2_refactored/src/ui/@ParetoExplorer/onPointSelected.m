function onPointSelected(app, index)
    if index == 0
        app.clearSelection('Nessun campione selezionato. Scegliere un punto da ispezionare.');
    else
        app.selectPoint(index);
    end
end
