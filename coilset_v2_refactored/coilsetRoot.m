function folder = coilsetRoot()
%COILSETROOT Cartella di questa distribuzione, indipendente dal file chiamante.
% Usare questo punto unico per risorse e output relativi al progetto.
folder = fileparts(mfilename('fullpath'));
end
