function Sheet = readControls(app, generateProfile)
    % Si parte dallo stato caricato, conservando SEMPRE q e alpha.
    Sheet = app.ReferenceSheet;
    model = app.Drop_Model.Value;
    linearIsotropic = app.Edit_Hiso.Value;
    if strcmp(model, 'Hollomon')
        % H_iso belongs to the linear branch only. In the Hollomon
        % branch isotropic hardening comes from K_hol and n_hol.
        linearIsotropic = 0;
    end
    Sheet.Mat = struct('E', app.Edit_E.Value, 'Sy', app.Edit_Sy.Value, ...
        'Rm', app.Edit_Rm.Value, 'Model', model, ...
        'H_iso', linearIsotropic, 'H_kin', app.Edit_Hkin.Value);
    if strcmp(model, 'Hollomon')
        Sheet.Mat.K_hol = app.Edit_K_hol.Value;
        Sheet.Mat.n_hol = app.Edit_n_hol.Value;
    end
    Sheet.Geo = struct('t', app.Edit_t.Value, 'W', app.Edit_W.Value);
    if app.Edit_K0_Val.Value ~= Sheet.Defects.K0_Geo * 1000
        Sheet.Defects.K0_Geo = app.Edit_K0_Val.Value / 1000;
    end
    Sheet.Initial.ProfileType = app.Drop_Profile.Value;
    Sheet.Initial.Coefficients = [app.Edit_A2.Value app.Edit_A3.Value app.Edit_A4.Value];
    Sheet.Initial.Source = app.Drop_Source.Value;
    Sheet.Initial.Process = app.Drop_Process.Value;
    Sheet.Initial.Memory = app.Drop_Memory.Value;
    Sheet.Initial.Notes = app.Edit_Notes.Value;
    if strcmp(Sheet.Initial.Reference, 'legacy-loaded')
        % I coefficienti a video preparano una sostituzione volontaria;
        % finche' non viene premuto il pulsante resta visibile il legacy.
        Sheet.Initial.ProfileType = app.ReferenceSheet.Initial.ProfileType;
        Sheet.Initial.Coefficients = app.ReferenceSheet.Initial.Coefficients;
    end
    if generateProfile && strcmp(Sheet.Initial.ProfileType, 'sampled') && ...
            Sheet.Geo.t ~= app.ReferenceSheet.Geo.t
        error('Coilset:SampledThicknessChanged', ...
            ['Stored samples have fixed physical thickness coordinates. ', ...
            'Reimport a CSV for the new thickness or choose a parametric assumption.']);
    end
    changed = ~strcmp(Sheet.Initial.ProfileType, app.ReferenceSheet.Initial.ProfileType) || ...
        ~isequal(Sheet.Initial.Coefficients, app.ReferenceSheet.Initial.Coefficients);
    if generateProfile && changed
        if ~strcmp(Sheet.Initial.Reference, 'free')
            error('Coilset:InitialStateNotFree', 'Release the legacy state before changing its stress profile.');
        end
        switch Sheet.Initial.ProfileType
            case 'zero'
                Sheet.State.Sigma_Res = zeros(51, 1);
            case 'legendre'
                Sheet.State.Sigma_Res = initialStressProfile(Sheet.Geo.t, Sheet.Initial.Coefficients);
            case 'sampled'
                error('Coilset:InvalidProfile', 'Use IMPORT CSV to assign an imported profile.');
        end
    end
end
