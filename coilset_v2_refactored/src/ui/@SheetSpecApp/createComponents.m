function createComponents(app)
    app.ControlFigure = uifigure('Name', 'Sheet Spec - CONTROLS (Coilset)', ...
        'Position', [40 60 960 900], 'Visible', 'off', ...
        'CloseRequestFcn', @(~, ~) delete(app));
    app.GridControls = uigridlayout(app.ControlFigure, [2 2]);
    app.GridControls.RowHeight = {390, '1x'};
    app.GridControls.ColumnWidth = {'1x', '1x'};
    app.GridControls.Padding = [12 12 12 12];
    app.GridControls.RowSpacing = 12;
    app.GridControls.ColumnSpacing = 12;

    app.Pnl_Mat = uipanel(app.GridControls, 'Title', '1. Material & Metallurgy');
    app.Pnl_Mat.Layout.Row = 1; app.Pnl_Mat.Layout.Column = 1;
    material = uigridlayout(app.Pnl_Mat, [11 2]);
    material.ColumnWidth = {'1x', '1x'};
    material.RowHeight = [repmat({25}, 1, 10), {'1x'}];
    material.RowSpacing = 7;
    app.Edit_E = app.numericField(material, 'E [MPa]', 210000, true);
    app.Edit_Sy = app.numericField(material, 'Yield Sy [MPa]', 300, true);
    app.Edit_Rm = app.numericField(material, 'UTS Rm [MPa]', 450, true);
    app.Edit_t = app.numericField(material, 'Thickness [mm]', 6, true);
    app.Edit_W = app.numericField(material, 'Width [mm]', 1500, true);
    uilabel(material, 'Text', 'Hardening model');
    app.Drop_Model = uidropdown(material, ...
        'Items', {'Linear', 'Hollomon (shifted / Swift)'}, ...
        'ItemsData', {'Linear', 'Hollomon'}, ...
        'ValueChangedFcn', @(~, ~) app.onInputChange());
    app.Edit_Hiso = app.numericField(material, 'H_iso [MPa]', 1000, false);
    app.Edit_Hkin = app.numericField(material, 'H_kin [MPa]', 2000, false);
    app.Edit_K_hol = app.numericField(material, 'Hollomon K [MPa]', 1000, true);
    app.Edit_n_hol = app.numericField(material, 'Hollomon n [-]', 0.2, true);
    app.Edit_n_hol.Limits = [0 1];
    app.Edit_n_hol.LowerLimitInclusive = 'off';
    app.Lbl_MaterialNote = uilabel(material, 'Text', '', 'WordWrap', 'on');
    app.Lbl_MaterialNote.Layout.Row = 11; app.Lbl_MaterialNote.Layout.Column = [1 2];

    summary = uipanel(app.GridControls, 'Title', '2. Sheet data and equilibrium');
    summary.Layout.Row = 1; summary.Layout.Column = 2;
    summaryGrid = uigridlayout(summary, [3 1]);
    summaryGrid.RowHeight = {32, '1x', 88};
    app.Btn_Load = uibutton(summaryGrid, 'Text', 'LOAD .SHEET FILE', ...
        'ButtonPushedFcn', @(~, ~) app.onLoad());
    app.Lbl_Summary = uilabel(summaryGrid, 'Text', '', 'VerticalAlignment', 'top', 'WordWrap', 'on');
    app.Lbl_Validation = uilabel(summaryGrid, 'Text', '', 'WordWrap', 'on', 'VerticalAlignment', 'top');

    app.Pnl_Long = uipanel(app.GridControls, 'Title', '3. Free coilset and initial stress');
    app.Pnl_Long.Layout.Row = 2; app.Pnl_Long.Layout.Column = 1;
    profileGrid = uigridlayout(app.Pnl_Long, [8 1]);
    profileGrid.RowHeight = {64, 28, 88, 28, 34, 28, 28, 48};
    profileGrid.RowSpacing = 7;
    app.createSmartSlider(profileGrid);
    app.Drop_Profile = uidropdown(profileGrid, ...
        'Items', {'Zero residual stress (assumption)', 'Parametric P2 + P3 + P4', 'Imported / stored samples'}, ...
        'ItemsData', {'zero', 'legendre', 'sampled'}, ...
        'ValueChangedFcn', @(~, ~) app.onProfileChange());
    amplitudes = uigridlayout(profileGrid, [3 2]);
    amplitudes.Padding = [0 0 0 0];
    amplitudes.RowHeight = {26, 26, 26};
    amplitudes.RowSpacing = 5;
    amplitudes.ColumnWidth = {'1x', 115};
    app.Edit_A2 = app.signedField(amplitudes, 'A2 [MPa] - symmetric');
    app.Edit_A3 = app.signedField(amplitudes, 'A3 [MPa] - asymmetric / Z');
    app.Edit_A4 = app.signedField(amplitudes, 'A4 [MPa] - symmetric W');
    app.Btn_Import = uibutton(profileGrid, 'Text', 'IMPORT STRESS CSV', ...
        'ButtonPushedFcn', @(~, ~) app.onImport());
    uilabel(profileGrid, 'Text', 'CSV: z_mm, sigma_MPa from -t/2 to +t/2. Import replaces stress at the current K0; no automatic balancing.', 'WordWrap', 'on');
    app.Btn_Release = uibutton(profileGrid, 'Text', 'RELEASE TO FREE STATE', ...
        'ButtonPushedFcn', @(~, ~) app.onRelease());
    app.Btn_Assume = uibutton(profileGrid, 'Text', 'REPLACE LEGACY STRESS WITH ASSUMPTION', ...
        'ButtonPushedFcn', @(~, ~) app.onAssume());
    uilabel(profileGrid, 'Text', ['Release updates K0 and state. Replacement applies A2/A3/A4 while retaining current K0 and memory. ', ...
        'These shapes are assumptions, not hot/cold rolling presets.'], 'WordWrap', 'on');

    provenance = uipanel(app.GridControls, 'Title', '4. Provenance and material memory');
    provenance.Layout.Row = 2; provenance.Layout.Column = 2;
    provenanceGrid = uigridlayout(provenance, [8 2]);
    provenanceGrid.RowHeight = {28, 28, 28, 48, 58, 32, 66, 40};
    provenanceGrid.RowSpacing = 8;
    provenanceGrid.ColumnWidth = {100, '1x'};
    uilabel(provenanceGrid, 'Text', 'Source');
    app.Drop_Source = uidropdown(provenanceGrid, ...
        'Items', {'Assumption', 'Measurement', 'Simulation', 'Legacy file'}, ...
        'ItemsData', {'assumed', 'measured', 'simulated', 'legacy'}, ...
        'ValueChangedFcn', @(~, ~) app.onInputChange());
    uilabel(provenanceGrid, 'Text', 'Process');
    app.Drop_Process = uidropdown(provenanceGrid, ...
        'Items', {'Unspecified', 'Hot rolled', 'Cold rolled'}, ...
        'ItemsData', {'unspecified', 'hot-rolled', 'cold-rolled'}, ...
        'ValueChangedFcn', @(~, ~) app.onInputChange());
    uilabel(provenanceGrid, 'Text', 'Memory');
    app.Drop_Memory = uidropdown(provenanceGrid, ...
        'Items', {'As-received reference', 'Preserved internal state'}, ...
        'ItemsData', {'as-received', 'preserved'}, ...
        'ValueChangedFcn', @(~, ~) app.onInputChange());
    uilabel(provenanceGrid, 'Text', 'Notes');
    app.Edit_Notes = uieditfield(provenanceGrid, 'text', ...
        'ValueChangedFcn', @(~, ~) app.onInputChange());
    app.Lbl_Memory = uilabel(provenanceGrid, 'Text', '', 'WordWrap', 'on');
    app.Lbl_Memory.Layout.Row = 5; app.Lbl_Memory.Layout.Column = [1 2];
    app.Btn_Reset = uibutton(provenanceGrid, 'Text', 'RESET MATERIAL MEMORY', ...
        'ButtonPushedFcn', @(~, ~) app.onReset());
    app.Btn_Reset.Layout.Row = 6; app.Btn_Reset.Layout.Column = [1 2];
    note = uilabel(provenanceGrid, 'Text', ...
        'Edits retain q and backstress. As-received means q = 0 and backstress = 0 relative to the supplied material, not an assertion about its manufacturing history.', 'WordWrap', 'on');
    note.Layout.Row = 7; note.Layout.Column = [1 2];
    app.Btn_Save = uibutton(provenanceGrid, 'Text', 'EXPORT .SHEET FILE', ...
        'BackgroundColor', [0 0.45 0.74], 'FontColor', 'w', 'FontWeight', 'bold', ...
        'ButtonPushedFcn', @(~, ~) app.onSave());
    app.Btn_Save.Layout.Row = 8; app.Btn_Save.Layout.Column = [1 2];

    app.GraphFigure = uifigure('Name', 'Sheet Spec - VISUALIZATION (Coilset)', ...
        'Position', [1020 100 850 700], 'Color', 'w', 'Visible', 'off', ...
        'CloseRequestFcn', @(~, ~) delete(app));
    app.GridGraphs = uigridlayout(app.GraphFigure, [2 2]);
    app.GridGraphs.RowHeight = {'1x', '1.2x'};
    app.GridGraphs.ColumnSpacing = 20; app.GridGraphs.RowSpacing = 20;
    app.Ax_Mat = uiaxes(app.GridGraphs);
    app.Ax_Mat.Layout.Row = 1; app.Ax_Mat.Layout.Column = 1;
    app.Ax_SigL = uiaxes(app.GridGraphs);
    app.Ax_SigL.Layout.Row = 1; app.Ax_SigL.Layout.Column = 2;
    app.Ax_Coilset = uiaxes(app.GridGraphs);
    app.Ax_Coilset.Layout.Row = 2; app.Ax_Coilset.Layout.Column = [1 2];
end
