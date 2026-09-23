classdef SheetSpecApp < matlab.apps.AppBase
    %SHEETSPECAPP Generatore di lamiere coilset con incrudimento lineare.
    %   app = SheetSpecApp() apre comandi e grafici come nella prima versione.
    %   app = SheetSpecApp(Sheet, 'off') prepara finestre nascoste per verifiche.
    %   getSheet, setSheet e saveSheet(filename) sono utilizzabili da script.

    properties (Access = public)
        ControlFigure
        GraphFigure
        GridControls
        GridGraphs
        Pnl_Mat
        Pnl_Long
        Edit_E
        Edit_Sy
        Edit_Rm
        Edit_t
        Edit_W
        Drop_Model
        Edit_Hiso
        Edit_Hkin
        Edit_K0_Min
        Edit_K0_Max
        Edit_K0_Val
        Sld_K0
        Edit_SigL_Min
        Edit_SigL_Max
        Edit_SigL_Val
        Sld_SigL
        Ax_Mat
        Ax_SigL
        Ax_Coilset
        Lbl_Summary
        Btn_Save
    end

    properties (Access = private)
        % Lo stato caricato rimane intatto finche' gli input non cambiano.
        ReferenceSheet
    end

    methods (Access = public)
        function app = SheetSpecApp(Sheet, visibility)
            if nargin < 1, Sheet = normalizeSheet(); end
            if nargin < 2, visibility = 'on'; end
            Sheet = normalizeSheet(Sheet);
            app.createComponents();
            app.setSheet(Sheet);
            app.ControlFigure.Visible = visibility;
            app.GraphFigure.Visible = visibility;
        end

        function Sheet = getSheet(app)
            % Una modifica definisce una nuova lamiera iniziale; senza modifiche
            % si conserva esattamente lo stato anche dopo un passaggio macchina.
            Sheet.Mat = struct('E', app.Edit_E.Value, 'Sy', app.Edit_Sy.Value, ...
                'Rm', app.Edit_Rm.Value, 'Model', 'Linear', ...
                'H_iso', app.Edit_Hiso.Value, 'H_kin', app.Edit_Hkin.Value);
            Sheet.Geo = struct('t', app.Edit_t.Value, 'W', app.Edit_W.Value);
            Sheet.Defects = struct('K0_Geo', app.Edit_K0_Val.Value / 1000, ...
                'Sig_Long', app.Edit_SigL_Val.Value);
            reference = app.ReferenceSheet;
            if ~isempty(reference) && ...
                    app.Edit_K0_Val.Value == reference.Defects.K0_Geo * 1000
                % Evita che l'andata/ritorno 1/mm -> 1/m azzeri la memoria
                % per una sola differenza di arrotondamento floating point.
                Sheet.Defects.K0_Geo = reference.Defects.K0_Geo;
            end
            if ~isempty(reference) && isequaln(Sheet.Mat, reference.Mat) && ...
                    isequaln(Sheet.Geo, reference.Geo) && ...
                    isequaln(Sheet.Defects, reference.Defects)
                Sheet.State = reference.State;
            end
            Sheet = normalizeSheet(Sheet);
        end

        function setSheet(app, Sheet)
            Sheet = normalizeSheet(Sheet);
            app.ReferenceSheet = Sheet;
            app.Edit_E.Value = Sheet.Mat.E;
            app.Edit_Sy.Value = Sheet.Mat.Sy;
            app.Edit_Rm.Value = Sheet.Mat.Rm;
            app.Edit_Hiso.Value = Sheet.Mat.H_iso;
            app.Edit_Hkin.Value = Sheet.Mat.H_kin;
            app.Edit_t.Value = Sheet.Geo.t;
            app.Edit_W.Value = Sheet.Geo.W;
            app.setSliderValue('K0', Sheet.Defects.K0_Geo * 1000);
            app.setSliderValue('SigL', Sheet.Defects.Sig_Long);
            app.updatePlots();
        end

        function saveSheet(app, filename)
            Sheet = app.getSheet();
            showConfirmation = nargin < 2;
            if showConfirmation
                [file, folder] = uiputfile('*.sheet', 'Save coilset sheet');
                if isequal(file, 0), return; end
                filename = fullfile(folder, file);
            end
            % L'estensione .sheet contiene un normale file MAT con variabile Sheet.
            save(filename, 'Sheet', '-mat');
            if showConfirmation
                uialert(app.ControlFigure, 'Sheet saved successfully.', 'Saved', ...
                    'Icon', 'success');
            end
        end

        function updatePlots(app)
            Sheet = app.getSheet();
            app.updateMaterialPlot(Sheet.Mat);
            app.updateCoilsetPlot(Sheet.Defects.K0_Geo);
            z = linspace(-Sheet.Geo.t / 2, Sheet.Geo.t / 2, 51)';
            plot(app.Ax_SigL, Sheet.State.Sigma_Res, z, 'b-', 'LineWidth', 2);
            grid(app.Ax_SigL, 'on');
            title(app.Ax_SigL, 'Initial longitudinal stress');
            xlabel(app.Ax_SigL, 'Stress [MPa]');
            ylabel(app.Ax_SigL, 'Thickness coordinate z [mm]');
            app.Lbl_Summary.Text = formatSheetSummary(Sheet);
        end

        function delete(app)
            if ~isempty(app.GraphFigure) && isvalid(app.GraphFigure)
                delete(app.GraphFigure);
            end
            if ~isempty(app.ControlFigure) && isvalid(app.ControlFigure)
                delete(app.ControlFigure);
            end
        end
    end

    methods (Access = private)
        function createComponents(app)
            app.ControlFigure = uifigure('Name', 'Sheet Spec - CONTROLS (Coilset)', ...
                'Position', [50 100 850 670], 'Visible', 'off', ...
                'CloseRequestFcn', @(~, ~) delete(app));
            app.GridControls = uigridlayout(app.ControlFigure, [2 2]);
            app.GridControls.RowHeight = {'1x', '1x'};
            app.GridControls.ColumnWidth = {'1x', '1x'};
            app.GridControls.Padding = [15 15 15 15];
            app.GridControls.RowSpacing = 15;
            app.GridControls.ColumnSpacing = 15;

            app.Pnl_Mat = uipanel(app.GridControls, 'Title', '1. Material & Metallurgy');
            app.Pnl_Mat.Layout.Row = 1;
            app.Pnl_Mat.Layout.Column = 1;
            gridMaterial = uigridlayout(app.Pnl_Mat, [8 2]);
            gridMaterial.ColumnWidth = {'1x', '1x'};
            gridMaterial.RowHeight = repmat({25}, 1, 8);
            gridMaterial.RowSpacing = 7;
            app.Edit_E = app.numericField(gridMaterial, 'E [MPa]', 210000, true);
            app.Edit_Sy = app.numericField(gridMaterial, 'Yield Sy [MPa]', 300, true);
            app.Edit_Rm = app.numericField(gridMaterial, 'UTS Rm [MPa]', 450, true);
            app.Edit_t = app.numericField(gridMaterial, 'Thickness [mm]', 6, true);
            app.Edit_W = app.numericField(gridMaterial, 'Width [mm]', 1500, true);
            uilabel(gridMaterial, 'Text', 'Hardening model');
            app.Drop_Model = uidropdown(gridMaterial, 'Items', {'Linear'}, 'Enable', 'off');
            app.Edit_Hiso = app.numericField(gridMaterial, 'H_iso [MPa]', 1000, false);
            app.Edit_Hkin = app.numericField(gridMaterial, 'H_kin [MPa]', 2000, false);

            panelSummary = uipanel(app.GridControls, 'Title', '2. Sheet data');
            panelSummary.Layout.Row = 1;
            panelSummary.Layout.Column = 2;
            gridSummary = uigridlayout(panelSummary, [2 1]);
            gridSummary.RowHeight = {'1x', 68};
            app.Lbl_Summary = uilabel(gridSummary, 'Text', '', ...
                'VerticalAlignment', 'top', 'WordWrap', 'on');
            uilabel(gridSummary, 'Text', ...
                'H_iso = 0: pure kinematic. H_kin = 0: pure isotropic. Both positive: mixed linear hardening.', ...
                'WordWrap', 'on', 'FontColor', [0.3 0.3 0.3]);

            app.Pnl_Long = uipanel(app.GridControls, 'Title', '3. Longitudinal Defects (Coil Set)');
            app.Pnl_Long.Layout.Row = 2;
            app.Pnl_Long.Layout.Column = 1;
            gridLong = uigridlayout(app.Pnl_Long, [5 1]);
            gridLong.RowHeight = {'1x', 68, 20, 68, '1x'};
            gridLong.RowSpacing = 0;
            app.createSmartSlider(gridLong, 2, 'Longitudinal curvature K0 [1/m]', -5, 5, -0.2, 'K0');
            app.createSmartSlider(gridLong, 4, 'Initial upper-surface stress [MPa]', -300, 300, -100, 'SigL');

            gridSave = uigridlayout(app.GridControls, [4 1]);
            gridSave.Layout.Row = 2;
            gridSave.Layout.Column = 2;
            gridSave.RowHeight = {'1x', 70, 80, '1x'};
            app.Btn_Save = uibutton(gridSave, 'Text', 'EXPORT .SHEET FILE', ...
                'BackgroundColor', [0 0.45 0.74], 'FontColor', 'w', ...
                'FontWeight', 'bold', 'FontSize', 18, ...
                'ButtonPushedFcn', @(~, ~) app.onSave());
            app.Btn_Save.Layout.Row = 2;
            note = uilabel(gridSave, 'Text', ...
                'Changing an input creates a new initial sheet and resets plastic memory. Unchanged loaded data retain their complete state.', ...
                'WordWrap', 'on', 'FontColor', [0.3 0.3 0.3]);
            note.Layout.Row = 3;

            app.GraphFigure = uifigure('Name', 'Sheet Spec - VISUALIZATION (Coilset)', ...
                'Position', [920 100 950 700], 'Color', 'w', 'Visible', 'off', ...
                'CloseRequestFcn', @(~, ~) delete(app));
            app.GridGraphs = uigridlayout(app.GraphFigure, [2 2]);
            app.GridGraphs.RowHeight = {'1x', '1.2x'};
            app.GridGraphs.ColumnSpacing = 20;
            app.GridGraphs.RowSpacing = 20;
            app.Ax_Mat = uiaxes(app.GridGraphs);
            app.Ax_Mat.Layout.Row = 1;
            app.Ax_Mat.Layout.Column = 1;
            app.Ax_SigL = uiaxes(app.GridGraphs);
            app.Ax_SigL.Layout.Row = 1;
            app.Ax_SigL.Layout.Column = 2;
            app.Ax_Coilset = uiaxes(app.GridGraphs);
            app.Ax_Coilset.Layout.Row = 2;
            app.Ax_Coilset.Layout.Column = [1 2];
        end

        function field = numericField(app, parent, label, value, positive)
            uilabel(parent, 'Text', label);
            field = uieditfield(parent, 'numeric', 'Value', value, ...
                'Limits', [0 Inf], 'ValueChangedFcn', @(~, ~) app.onInputChange());
            if positive, field.LowerLimitInclusive = 'off'; end
        end

        function createSmartSlider(app, parent, row, label, lower, upper, value, tag)
            controls = uigridlayout(parent, [2 4]);
            controls.Layout.Row = row;
            controls.ColumnWidth = {50, '1x', 50, 65};
            controls.RowHeight = {18, 28};
            controls.Padding = [2 3 2 3];
            controls.RowSpacing = 6;
            heading = uilabel(controls, 'Text', label, 'FontWeight', 'bold');
            heading.Layout.Row = 1;
            heading.Layout.Column = [1 4];
            minimum = uieditfield(controls, 'numeric', 'Value', lower, ...
                'ValueChangedFcn', @(~, ~) app.onLimitsChange(tag));
            minimum.Layout.Row = 2; minimum.Layout.Column = 1;
            slider = uislider(controls, 'Limits', [lower upper], 'Value', value, ...
                'MajorTicks', linspace(lower, upper, 3), ...
                'MajorTickLabels', {'','',''}, 'MinorTicks', [], ...
                'ValueChangedFcn', @(~, event) app.onSliderChange(tag, event.Value));
            slider.Layout.Row = 2; slider.Layout.Column = 2;
            maximum = uieditfield(controls, 'numeric', 'Value', upper, ...
                'ValueChangedFcn', @(~, ~) app.onLimitsChange(tag));
            maximum.Layout.Row = 2; maximum.Layout.Column = 3;
            current = uieditfield(controls, 'numeric', 'Value', value, ...
                'ValueChangedFcn', @(source, ~) app.onSliderChange(tag, source.Value));
            current.Layout.Row = 2; current.Layout.Column = 4;
            app.(['Edit_' tag '_Min']) = minimum;
            app.(['Edit_' tag '_Max']) = maximum;
            app.(['Edit_' tag '_Val']) = current;
            app.(['Sld_' tag]) = slider;
        end

        function setSliderValue(app, tag, value)
            slider = app.(['Sld_' tag]);
            % Allarghiamo l'intervallo se si importa o si digita un valore esterno.
            limits = [min(slider.Limits(1), value), max(slider.Limits(2), value)];
            slider.Limits = limits;
            slider.Value = value;
            slider.MajorTicks = linspace(limits(1), limits(2), 3);
            app.(['Edit_' tag '_Min']).Value = limits(1);
            app.(['Edit_' tag '_Max']).Value = limits(2);
            app.(['Edit_' tag '_Val']).Value = value;
        end

        function onSliderChange(app, tag, value)
            if ~isfinite(value)
                slider = app.(['Sld_' tag]);
                app.(['Edit_' tag '_Val']).Value = slider.Value;
                uialert(app.ControlFigure, 'Use a finite numeric value.', 'Invalid value');
                return;
            end
            app.setSliderValue(tag, value);
            app.onInputChange();
        end

        function onLimitsChange(app, tag)
            slider = app.(['Sld_' tag]);
            lower = app.(['Edit_' tag '_Min']).Value;
            upper = app.(['Edit_' tag '_Max']).Value;
            if lower >= upper || ~isfinite(lower) || ~isfinite(upper)
                app.(['Edit_' tag '_Min']).Value = slider.Limits(1);
                app.(['Edit_' tag '_Max']).Value = slider.Limits(2);
                uialert(app.ControlFigure, 'Use finite limits with minimum < maximum.', 'Invalid range');
                return;
            end
            value = min(max(slider.Value, lower), upper);
            % Cambiare Limits prima di Value lascia a MATLAB la gestione del clamp.
            slider.Limits = [lower upper];
            app.setSliderValue(tag, value);
            app.onInputChange();
        end

        function onInputChange(app)
            try
                app.updatePlots();
            catch exception
                uialert(app.ControlFigure, exception.message, 'Invalid sheet');
            end
        end

        function onSave(app)
            try
                app.saveSheet();
            catch exception
                uialert(app.ControlFigure, exception.message, 'Save failed');
            end
        end

        function updateMaterialPlot(app, material)
            % Identico ritorno plastico lineare in trazione e inversione.
            strain = [linspace(0, 0.015, 100), linspace(0.015, -0.015, 200)];
            stress = zeros(size(strain));
            center = zeros(size(strain));
            radius = zeros(size(strain));
            plasticStrain = 0;
            alpha = 0;
            sigma = 0;
            previousStrain = 0;
            for index = 1:numel(strain)
                % Stessa legge del kernel, senza una seconda implementazione.
                [sigma, alpha, plasticStrain] = linearMaterialStep( ...
                    strain(index)-previousStrain, sigma, alpha, plasticStrain, material);
                stress(index) = sigma;
                center(index) = alpha;
                radius(index) = material.Sy + material.H_iso * plasticStrain;
                previousStrain = strain(index);
            end
            cla(app.Ax_Mat);
            hold(app.Ax_Mat, 'on');
            plot(app.Ax_Mat, strain * 100, center + radius, 'g:', ...
                'DisplayName', 'Yield limits');
            plot(app.Ax_Mat, strain * 100, center - radius, 'g:', ...
                'HandleVisibility', 'off');
            plot(app.Ax_Mat, strain * 100, center, 'r--', 'LineWidth', 1.3, ...
                'DisplayName', 'Backstress');
            plot(app.Ax_Mat, strain * 100, stress, 'b-', 'LineWidth', 2, ...
                'DisplayName', 'Stress');
            hold(app.Ax_Mat, 'off');
            grid(app.Ax_Mat, 'on');
            title(app.Ax_Mat, 'Linear isotropic + kinematic hardening');
            xlabel(app.Ax_Mat, 'Strain [%]');
            ylabel(app.Ax_Mat, 'Stress [MPa]');
            legend(app.Ax_Mat, 'Location', 'best');
        end

        function updateCoilsetPlot(app, curvature)
            % Anteprima 2D a curvatura costante. Si limita l'arco visualizzato
            % a 90 gradi per mantenere leggibile il profilo anche con K0 elevato.
            lengthShown = min(2000, pi / (2 * max(abs(curvature), eps)));
            arc = linspace(0, lengthShown, 201);
            if abs(curvature) < 1e-12
                x = arc;
                height = zeros(size(arc));
            else
                x = sin(curvature * arc) / curvature;
                height = 2 * sin(curvature * arc / 2).^2 / curvature;
            end
            plot(app.Ax_Coilset, x, height, 'b-', 'LineWidth', 2);
            axis(app.Ax_Coilset, 'equal');
            grid(app.Ax_Coilset, 'on');
            title(app.Ax_Coilset, sprintf('Longitudinal coilset preview - K0 = %.4g 1/m', curvature * 1000));
            xlabel(app.Ax_Coilset, 'Longitudinal position [mm]');
            ylabel(app.Ax_Coilset, 'Height [mm]');
        end
    end
end
