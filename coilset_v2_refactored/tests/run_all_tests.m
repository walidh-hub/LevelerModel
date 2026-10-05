function results = run_all_tests()
%RUN_ALL_TESTS Eseguire da una sessione MATLAB senza le app originali aperte.
folder = fileparts(fileparts(mfilename('fullpath')));
cd(folder);
addpath(folder);
setupCoilset();
results = runtests(fullfile(folder,'tests'), 'IncludeSubfolders',false);
disp(results);
assert(all([results.Passed]), 'Leveler:TestsFailed','Almeno una verifica non e riuscita.');
end
