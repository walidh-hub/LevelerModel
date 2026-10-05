function setSheet(app, Sheet)
    Sheet = normalizeSheet(Sheet);
    app.ReferenceSheet = Sheet;
    app.Edit_E.Value = Sheet.Mat.E;
    app.Edit_Sy.Value = Sheet.Mat.Sy;
    app.Edit_Rm.Value = Sheet.Mat.Rm;
    app.Drop_Model.Value = Sheet.Mat.Model;
    app.Edit_Hiso.Value = Sheet.Mat.H_iso;
    app.Edit_Hkin.Value = Sheet.Mat.H_kin;
    if isfield(Sheet.Mat, 'K_hol')
        app.Edit_K_hol.Value = Sheet.Mat.K_hol;
    else
        app.Edit_K_hol.Value = 1000;
    end
    if isfield(Sheet.Mat, 'n_hol')
        app.Edit_n_hol.Value = Sheet.Mat.n_hol;
    else
        app.Edit_n_hol.Value = 0.2;
    end
    app.Edit_t.Value = Sheet.Geo.t;
    app.Edit_W.Value = Sheet.Geo.W;
    app.setSliderValue(Sheet.Defects.K0_Geo * 1000);
    app.Drop_Profile.Value = Sheet.Initial.ProfileType;
    coefficients = Sheet.Initial.Coefficients;
    app.Edit_A2.Value = coefficients(1);
    app.Edit_A3.Value = coefficients(2);
    app.Edit_A4.Value = coefficients(3);
    app.Drop_Source.Value = Sheet.Initial.Source;
    app.Drop_Process.Value = Sheet.Initial.Process;
    app.Drop_Memory.Value = Sheet.Initial.Memory;
    app.Edit_Notes.Value = Sheet.Initial.Notes;
    app.updatePlots();
end
