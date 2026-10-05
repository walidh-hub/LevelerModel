function yes = isAbsoluteLogPath(~,path)
%ISABSOLUTELOGPATH Riconosce percorsi assoluti dei log su Windows e Unix.
    path = char(string(path));
    yes = ~isempty(regexp(path,'^[A-Za-z]:[\\/]|^\\\\','once')) || ...
        startsWith(path,'/');
end
