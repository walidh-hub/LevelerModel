function p = sheetToParameters(Sheet, machine)
%SHEETTOPARAMETERS Unico collegamento fra file lamiera e Leveler_Kernel.
%   machine contiene N, P, R, I_in e I_out; L_before e L_after sono opzionali.
%   Tutte le lunghezze sono in mm.
%   La validazione delle condizioni macchina resta nel kernel.
Sheet = normalizeSheet(Sheet);
if ~strcmp(Sheet.Initial.Reference, 'free')
    error('Coilset:InitialStateRequiresRelease', ...
        ['La lamiera contiene uno stato legacy vincolato. Aprirla in SheetSpecApp ', ...
        'e usare Release to free sheet; verificare la nuova curvatura prima di simulare.']);
end
if ~isstruct(machine) || ~isscalar(machine)
    error('Coilset:InvalidMachine', 'La macchina deve essere una struttura scalare.');
end
machineFields = {'N', 'P', 'R', 'I_in', 'I_out'};
p = struct();
for index = 1:numel(machineFields)
    name = machineFields{index};
    if ~isfield(machine, name)
        error('Coilset:InvalidMachine', 'Manca il parametro macchina %s.', name);
    end
    p.(name) = machine.(name);
end
% Compatibilita' con gli script precedenti: se omesse, le estensioni
% coincidono con un passo. Il kernel validara' comunque i valori espliciti.
for name = {'L_before','L_after'}
    field = name{1};
    if isfield(machine,field)
        p.(field) = machine.(field);
    else
        p.(field) = machine.P;
    end
end
p.t = Sheet.Geo.t;
p.W = Sheet.Geo.W;
p.E = Sheet.Mat.E;
p.Sy = Sheet.Mat.Sy;
p.Rm = Sheet.Mat.Rm;
p.H_iso = Sheet.Mat.H_iso;
p.H_kin = Sheet.Mat.H_kin;
if strcmp(Sheet.Mat.Model, 'Hollomon')
    p.ModelType = 2;
    p.K_hol = Sheet.Mat.K_hol;
    p.n_hol = Sheet.Mat.n_hol;
else
    p.ModelType = 1;
end
p.K0 = Sheet.Defects.K0_Geo;
p.Initial_Sigma = Sheet.State.Sigma_Res;
p.Initial_Eps_Pl = Sheet.State.Eps_Pl_Final;
p.Initial_Alpha = Sheet.State.Alpha_Final;
end
