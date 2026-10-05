function detachLiveListeners(app)
%DETACHLIVELISTENERS Rimuove gli ascoltatori degli eventi dell editor lamiera.
    for k = 1:numel(app.LiveSheetListeners)
        listener = app.LiveSheetListeners{k};
        if isvalid(listener), delete(listener); end
    end
    app.LiveSheetListeners = {};
end
