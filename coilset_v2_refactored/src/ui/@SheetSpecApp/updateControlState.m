function updateControlState(app)
    hollomon = strcmp(app.Drop_Model.Value, 'Hollomon');
    app.Edit_Hiso.Enable = matlab.lang.OnOffSwitchState(~hollomon);
    app.Edit_K_hol.Enable = matlab.lang.OnOffSwitchState(hollomon);
    app.Edit_n_hol.Enable = matlab.lang.OnOffSwitchState(hollomon);
    if hollomon
        app.Lbl_MaterialNote.Text = ...
            'R = K*(eps0 + q)^n, eps0 = (Sy/K)^(1/n). H_kin adds linear kinematic hardening; H_iso is inactive.';
    else
        app.Lbl_MaterialNote.Text = ...
            'H_iso = 0: kinematic; H_kin = 0: isotropic. Use the yield stress of the supplied material.';
    end
    loaded = strcmp(app.ReferenceSheet.Initial.Reference, 'legacy-loaded');
    app.Drop_Profile.Enable = matlab.lang.OnOffSwitchState(~loaded);
    parametric = loaded || strcmp(app.Drop_Profile.Value, 'legendre');
    app.Edit_A2.Enable = matlab.lang.OnOffSwitchState(parametric);
    app.Edit_A3.Enable = matlab.lang.OnOffSwitchState(parametric);
    app.Edit_A4.Enable = matlab.lang.OnOffSwitchState(parametric);
    app.Btn_Import.Enable = 'on';
    app.Btn_Release.Enable = matlab.lang.OnOffSwitchState(loaded);
    app.Btn_Assume.Enable = matlab.lang.OnOffSwitchState(loaded);
    q = app.ReferenceSheet.State.Eps_Pl_Final;
    alpha = app.ReferenceSheet.State.Alpha_Final;
    hasMemory = any(q ~= 0) || any(alpha ~= 0);
    app.Drop_Memory.Enable = matlab.lang.OnOffSwitchState(~hasMemory);
    app.Btn_Reset.Enable = matlab.lang.OnOffSwitchState(hasMemory);
    app.Lbl_Memory.Text = sprintf('Stored memory: max q = %.5g; max |backstress| = %.5g MPa. Reset is explicit.', max(q), max(abs(alpha)));
end
