function resetMemory(app)
    % Il solo comando che azzera volontariamente le variabili interne.
    % Se sigma non e' ammissibile con il nuovo Sy, la UI resta invalida
    % finche' l'utente corregge gli input; non si corregge sigma da sola.
    app.ReferenceSheet.State.Eps_Pl_Final(:) = 0;
    app.ReferenceSheet.State.Alpha_Final(:) = 0;
    app.ReferenceSheet.Initial.Memory = 'as-received';
    app.Drop_Memory.Value = 'as-received';
    app.updatePlots();
end
