classdef SheetSpecApp < matlab.apps.AppBase
    %SHEETSPECAPP Lamiera libera: forma, tensioni residue e memoria distinte.
    %   I profili di stato caricati rimangono autorevoli. Modificare materiale,
    %   geometria o tensioni non cancella la memoria plastica: serve RESET.
    %   Le API pubbliche permettono verifiche reali con finestre nascoste.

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
        Edit_K_hol
        Edit_n_hol
        Lbl_MaterialNote
        Edit_K0_Min
        Edit_K0_Max
        Edit_K0_Val
        Sld_K0
        Drop_Profile
        Edit_A2
        Edit_A3
        Edit_A4
        Drop_Source
        Drop_Process
        Drop_Memory
        Edit_Notes
        Ax_Mat
        Ax_SigL
        Ax_Coilset
        Lbl_Summary
        Lbl_Validation
        Lbl_Memory
        Btn_Load
        Btn_Import
        Btn_Release
        Btn_Assume
        Btn_Reset
        Btn_Save
    end

    properties (Access = private)
        ReferenceSheet
    end

    events
        % Emesso anche quando i controlli sono invalidi: il ricevente deve
        % leggere getSheet() e gestire l'errore, senza usare dati precedenti.
        SheetChanged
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
            Sheet = normalizeSheet(app.readControls(true));
        end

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

        function loadSheet(app, filename)
            data = load(filename, '-mat');
            if ~isfield(data, 'Sheet')
                error('Coilset:InvalidSheet', 'The file must contain a variable named Sheet.');
            end
            app.setSheet(data.Sheet);
        end

        function saveSheet(app, filename)
            Sheet = app.getSheet();
            if ~strcmp(Sheet.Initial.Reference, 'free')
                error('Coilset:InitialStateNotFree', ...
                    'Release the legacy loaded state before exporting a free sheet.');
            end
            showConfirmation = nargin < 2;
            if showConfirmation
                [file, folder] = uiputfile('*.sheet', 'Save coilset sheet');
                if isequal(file, 0), return; end
                filename = fullfile(folder, file);
            end
            save(filename, 'Sheet', '-mat');
            if showConfirmation
                uialert(app.ControlFigure, 'Sheet saved successfully.', 'Saved', 'Icon', 'success');
            end
        end

        function importProfile(app, samples)
            % CSV con coordinate fisiche centrate: niente extrapolazione o
            % riequilibrio implicito dei dati misurati. Sostituzione atomica.
            if ischar(samples) || (isstring(samples) && isscalar(samples))
                data = readtable(samples, 'VariableNamingRule', 'preserve');
                if ~all(ismember({'z_mm', 'sigma_MPa'}, data.Properties.VariableNames))
                    error('Coilset:InvalidProfile', 'CSV headers must include z_mm and sigma_MPa.');
                end
                samples = [data.z_mm, data.sigma_MPa];
            end
            Sheet = app.readControls(false);
            sigma = importStressProfile(samples, Sheet.Geo.t, Sheet.Geo.W);
            Sheet.State.Sigma_Res = sigma;
            Sheet.Initial.ProfileType = 'sampled';
            Sheet.Initial.Coefficients = [0 0 0];
            Sheet.Initial.Source = 'measured';
            Sheet.Initial.Reference = 'free';
            app.setSheet(Sheet);
        end

        function assumeProfile(app, coefficients)
            % Alternativa esplicita allo scarico: K0 e' gia' una misura libera
            % e si sostituisce la vecchia tensione con una nuova ipotesi.
            if nargin < 2
                coefficients = [app.Edit_A2.Value app.Edit_A3.Value app.Edit_A4.Value];
            end
            Sheet = app.readControls(false);
            Sheet.State.Sigma_Res = initialStressProfile(Sheet.Geo.t, coefficients);
            Sheet.Initial.ProfileType = 'legendre';
            Sheet.Initial.Coefficients = coefficients;
            Sheet.Initial.Source = 'assumed';
            Sheet.Initial.Reference = 'free';
            app.setSheet(Sheet);
        end

        function releaseInitialState(app)
            % Scarico fisico: possono cambiare curvatura e variabili interne.
            app.setSheet(releaseSheetState(app.getSheet()));
        end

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

        function delete(app)
            if ~isempty(app.GraphFigure) && isvalid(app.GraphFigure), delete(app.GraphFigure); end
            if ~isempty(app.ControlFigure) && isvalid(app.ControlFigure), delete(app.ControlFigure); end
        end
    end

    methods (Access = private)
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

        function field = numericField(app, parent, label, value, positive)
            uilabel(parent, 'Text', label);
            field = uieditfield(parent, 'numeric', 'Value', value, 'Limits', [0 Inf], ...
                'ValueChangedFcn', @(~, ~) app.onInputChange());
            if positive, field.LowerLimitInclusive = 'off'; end
        end

        function field = signedField(app, parent, label)
            uilabel(parent, 'Text', label);
            field = uieditfield(parent, 'numeric', 'Value', 0, ...
                'ValueChangedFcn', @(~, ~) app.onProfileChange());
        end

        function createSmartSlider(app, parent)
            controls = uigridlayout(parent, [2 4]);
            controls.ColumnWidth = {50, '1x', 50, 65};
            controls.RowHeight = {20, 30};
            controls.Padding = [2 3 2 3];
            heading = uilabel(controls, 'Text', 'Free longitudinal curvature K0 [1/m]', 'FontWeight', 'bold');
            heading.Layout.Row = 1; heading.Layout.Column = [1 4];
            app.Edit_K0_Min = uieditfield(controls, 'numeric', 'Value', -5, ...
                'ValueChangedFcn', @(~, ~) app.onLimitsChange());
            app.Sld_K0 = uislider(controls, 'Limits', [-5 5], 'Value', -0.2, ...
                'MajorTicks', [-5 0 5], 'MajorTickLabels', {'','',''}, 'MinorTicks', [], ...
                'ValueChangedFcn', @(~, event) app.onSliderChange(event.Value));
            app.Edit_K0_Max = uieditfield(controls, 'numeric', 'Value', 5, ...
                'ValueChangedFcn', @(~, ~) app.onLimitsChange());
            app.Edit_K0_Val = uieditfield(controls, 'numeric', 'Value', -0.2, ...
                'ValueChangedFcn', @(source, ~) app.onSliderChange(source.Value));
        end

        function setSliderValue(app, value)
            limits = [min(app.Sld_K0.Limits(1), value), max(app.Sld_K0.Limits(2), value)];
            app.Sld_K0.Limits = limits;
            app.Sld_K0.Value = value;
            app.Sld_K0.MajorTicks = linspace(limits(1), limits(2), 3);
            app.Edit_K0_Min.Value = limits(1);
            app.Edit_K0_Max.Value = limits(2);
            app.Edit_K0_Val.Value = value;
        end

        function onSliderChange(app, value)
            if ~isfinite(value)
                app.Edit_K0_Val.Value = app.Sld_K0.Value;
                uialert(app.ControlFigure, 'Use a finite numeric value.', 'Invalid value');
                return;
            end
            app.setSliderValue(value);
            app.onInputChange();
        end

        function onLimitsChange(app)
            lower = app.Edit_K0_Min.Value; upper = app.Edit_K0_Max.Value;
            if lower >= upper || ~isfinite(lower) || ~isfinite(upper)
                app.Edit_K0_Min.Value = app.Sld_K0.Limits(1);
                app.Edit_K0_Max.Value = app.Sld_K0.Limits(2);
                uialert(app.ControlFigure, 'Use finite limits with minimum < maximum.', 'Invalid range');
                return;
            end
            value = min(max(app.Sld_K0.Value, lower), upper);
            app.Sld_K0.Limits = [lower upper];
            app.setSliderValue(value);
            app.onInputChange();
        end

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

        function onInputChange(app)
            app.updatePlots();
        end

        function onProfileChange(app)
            % Una nuova forma digitata non eredita l'etichetta di misura del
            % profilo precedente. L'utente puo' poi dichiararne la provenienza.
            if strcmp(app.ReferenceSheet.Initial.Reference, 'free')
                app.Drop_Source.Value = 'assumed';
            end
            app.updatePlots();
        end

        function onSave(app)
            try
                app.saveSheet();
            catch exception
                uialert(app.ControlFigure, exception.message, 'Save failed');
            end
        end

        function onLoad(app)
            [file, folder] = uigetfile('*.sheet', 'Load sheet');
            if isequal(file, 0), return; end
            try
                app.loadSheet(fullfile(folder, file));
            catch exception
                uialert(app.ControlFigure, exception.message, 'Load failed');
            end
        end

        function onImport(app)
            [file, folder] = uigetfile('*.csv', 'Import stress: z_mm, sigma_MPa');
            if isequal(file, 0), return; end
            try
                app.importProfile(fullfile(folder, file));
            catch exception
                uialert(app.ControlFigure, exception.message, 'Import failed');
            end
        end

        function onRelease(app)
            try
                app.releaseInitialState();
            catch exception
                uialert(app.ControlFigure, exception.message, 'Release failed');
            end
        end

        function onAssume(app)
            try
                app.assumeProfile();
            catch exception
                uialert(app.ControlFigure, exception.message, 'Replacement failed');
            end
        end

        function onReset(app)
            choice = uiconfirm(app.ControlFigure, ...
                'Set accumulated plastic strain and backstress to zero? This changes the material reference state.', ...
                'Reset material memory', 'Options', {'Reset memory', 'Cancel'}, ...
                'DefaultOption', 2, 'CancelOption', 2);
            if strcmp(choice, 'Reset memory'), app.resetMemory(); end
        end
        function updateMaterialPlot(app, material)
            % Usa lo stesso ritorno plastico e la stessa superficie di
            % snervamento del kernel, anche nel ramo Hollomon.
            p = material;
            if strcmp(p.Model, 'Hollomon')
                p.ModelType = 2;
                modelTitle = 'Shifted Hollomon (Swift) + linear kinematic hardening';
            else
                p.ModelType = 1;
                modelTitle = 'Linear isotropic + kinematic hardening';
            end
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
                    strain(index)-previousStrain, sigma, alpha, plasticStrain, p);
                stress(index) = sigma;
                center(index) = alpha;
                radius(index) = hardeningRadius(plasticStrain, p);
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
            title(app.Ax_Mat, modelTitle);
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
