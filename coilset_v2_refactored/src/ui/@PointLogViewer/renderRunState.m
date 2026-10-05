function renderRunState(app)
    count = numel(app.Manifest.Entries);
    if app.IsRunning
        runLabel = sprintf('Run in corso: %d valutazioni concluse',count);
    elseif count > 0
        runLabel = sprintf('Run non in esecuzione: %d valutazioni disponibili',count);
    else
        runLabel = 'In attesa di valutazioni';
    end
    if isempty(app.Trace)
        app.StatusLabel.Text = runLabel;
    else
        app.StatusLabel.Text = sprintf('%s\nEsito selezionato: %s\n%s', ...
            runLabel,app.asChar(app.field(app.Trace,'Status','sconosciuto')), ...
            app.originLabel());
    end
    app.ReplayButton.Enable = app.onOff(~app.IsRunning && ...
        ~isempty(app.SelectedIndex) && ~isempty(app.ReplayFcn));
end
