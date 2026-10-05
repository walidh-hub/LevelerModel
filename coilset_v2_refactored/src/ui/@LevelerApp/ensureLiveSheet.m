function ensureLiveSheet(app)
%ENSURELIVESHEET Verifica la disponibilita degli input Live prima di un calcolo.
    if ~app.Check_Live.Value, return; end
    % Rileggere al comando intercetta anche cambi di Value fatti
    % da uno script senza invocare il callback del controllo.
    if ~app.IsRunning, app.refreshLiveSheet(); end
    assert(app.LiveSheetValid,'Leveler:LiveSheetUnavailable', ...
        'La sorgente Live non e utilizzabile: %s',app.LiveInputError);
end
