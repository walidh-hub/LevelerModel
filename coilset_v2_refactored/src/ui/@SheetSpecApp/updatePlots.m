function valid = updatePlots(app)
    app.updateControlState();
    try
        Sheet = app.getSheet();
        diagnostics = diagnoseInitialStress(Sheet.State.Sigma_Res, Sheet.Geo.t, Sheet.Geo.W);
        app.updateMaterialPlot(Sheet.Mat);
        app.updateCoilsetPlot(Sheet.Defects.K0_Geo);
        plot(app.Ax_SigL, Sheet.State.Sigma_Res, diagnostics.z, 'b-', 'LineWidth', 2);
        grid(app.Ax_SigL, 'on');
        xlabel(app.Ax_SigL, 'Stress [MPa]');
        ylabel(app.Ax_SigL, 'Thickness coordinate z [mm]');
        app.Lbl_Summary.Text = formatSheetSummary(Sheet);
        free = strcmp(Sheet.Initial.Reference, 'free');
        if free
            title(app.Ax_SigL, 'Initial residual stress - free sheet');
            stateLabel = 'FREE / balanced';
            app.Lbl_Validation.FontColor = [0 0.4 0.12];
            app.Btn_Save.Enable = 'on';
        else
            title(app.Ax_SigL, 'Legacy loaded stress - release required');
            stateLabel = 'LEGACY LOADED / release required before export';
            app.Lbl_Validation.FontColor = [0.7 0.3 0];
            app.Btn_Save.Enable = 'off';
        end
        app.Lbl_Validation.Text = sprintf( ...
            '%s\nRMS %.6g MPa | N %.6g N | M %.6g N mm\nMean %.3g MPa | bending component %.3g MPa', ...
            stateLabel, diagnostics.RMS, diagnostics.Force, diagnostics.Moment, ...
            diagnostics.MeanStress, diagnostics.MomentStress);
        valid = free;
    catch exception
        % Non lasciamo visibili risultati relativi a input precedenti.
        cla(app.Ax_Mat); cla(app.Ax_SigL); cla(app.Ax_Coilset);
        title(app.Ax_Mat, 'Invalid sheet');
        title(app.Ax_SigL, 'Correct the inputs to preview stress');
        title(app.Ax_Coilset, 'Preview unavailable');
        app.Lbl_Summary.Text = 'The current inputs do not define a valid free sheet.';
        app.Lbl_Validation.Text = exception.message;
        app.Lbl_Validation.FontColor = [0.75 0.1 0.1];
        app.Btn_Save.Enable = 'off';
        valid = false;
    end
    notify(app, 'SheetChanged');
end
