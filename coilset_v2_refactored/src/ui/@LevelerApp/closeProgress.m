function closeProgress(~, progress)
%CLOSEPROGRESS Chiude la finestra di avanzamento quando esiste ancora.
    if ~isempty(progress) && isvalid(progress), delete(progress); end
end
