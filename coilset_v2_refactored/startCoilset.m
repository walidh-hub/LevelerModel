function app = startCoilset()
%STARTCOILSET Avvia la distribuzione coilset_v2_refactored.
% Da una nuova sessione MATLAB, entrare in questa cartella e chiamare
% startCoilset. Per il solo uso da script chiamare invece setupCoilset.
setupCoilset();
app = LevelerSuite();
end
