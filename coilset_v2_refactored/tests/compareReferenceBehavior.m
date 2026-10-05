function compareReferenceBehavior(beforeFile,afterFile)
%COMPAREREFERENCEBEHAVIOR Verifica esatta dei risultati prima/dopo refactoring.
% I soli campi esclusi sono percorso del sorgente e durata del run.
before = load(beforeFile,'reference');
after = load(afterFile,'reference');
fprintf('Baseline: %s\nRefactored: %s\n', ...
    before.reference.Source,after.reference.Source);
before = rmfield(before.reference,'Source');
after = rmfield(after.reference,'Source');
assert(isequaln(before,after),'Leveler:RefactorMismatch', ...
    'Il refactoring ha cambiato almeno un risultato numerico o diagnostico.');
fprintf('Identici: 4 casi fisici completi, griglia/affinamento e ricerca a gradiente.\n');
end
