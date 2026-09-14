classdef LevelerApp < matlab.apps.AppBase

    % Properties (Componenti Interfaccia)
    properties (Access = public)
        UIFigure             matlab.ui.Figure
        GridLayoutMain       matlab.ui.container.GridLayout
        LeftSidebar          matlab.ui.container.Panel
        DashboardGrid        matlab.ui.container.GridLayout

        % Inputs
        Edit_N, Edit_P, Edit_R
        Edit_I_in, Edit_I_out
        Edit_CoilRad        matlab.ui.control.NumericEditField

        % --- ANALISI ---
        Drop_AxisX, Edit_MinX, Edit_MaxX
        Drop_AxisY, Edit_MinY, Edit_MaxY
        Drop_OptMode

        % Buttons
        Btn_Run, Btn_ShowStress, Btn_ShowHysteresis
        Btn_LoadSheet

        % Axes
        Ax_Machine, Ax_Curvature, Ax_Plastic, Ax_StressMap, Ax_CurvMap

        % Dati
        GridResults, VarMap, CurrentDetailData
        CurrentSheetData % <--- NUOVO: Contiene tutta la struttura caricata dal .sheet
        Lbl_SheetInfo    % <--- NUOVO: Mostra info riassuntive del file caricato

        % Export

    end

    methods (Access = private)

        % --- CALCOLO ---

        function prepareAnalysis(app)
            % Controllo preliminare
            if isempty(app.CurrentSheetData)
                uialert(app.UIFigure, 'Devi caricare un file Lamiera (.sheet) prima di calcolare!', 'Dati Mancanti');
                return;
            end

            % Crea una piccola finestra di dialogo modale
            d = uifigure('Name', 'Impostazioni Simulazione', 'Position', [500 400 390 280]);
            gl = uigridlayout(d, [5, 2]);

            uilabel(gl, 'Text', 'Metodo:');
            methodDrop = uidropdown(gl, 'Items', {'Griglia + fitter', 'Gradiente da (0,0)'}, ...
                'Tag', 'AnalysisMethod');

            uilabel(gl, 'Text', 'Punti Griglia (Contour):');
            gridEdit = uieditfield(gl, 'numeric', 'Value', 10, 'Tag', 'GridPoints');

            uilabel(gl, 'Text', 'Iterazioni Fitter:');
            fitEdit = uieditfield(gl, 'numeric', 'Value', 10, 'Tag', 'FitterIterations');

            uilabel(gl, 'Text', 'Max chiamate gradiente:');
            gradientEdit = uieditfield(gl, 'numeric', 'Value', 100, 'Enable', 'off', ...
                'Tag', 'GradientMaxCalls');
            methodDrop.ValueChangedFcn = @(s,e) updateMode();

            btnStart = uibutton(gl, 'Text', 'AVVIA CALCOLO', 'Tag', 'StartAnalysis', ...
                'ButtonPushedFcn', @(s,e) start(app, d, methodDrop.Value, ...
                    gridEdit.Value, fitEdit.Value, gradientEdit.Value));

            % Posizionamento nella griglia
            btnStart.Layout.Row = 5;
            btnStart.Layout.Column = [1 2];

            function updateMode()
                isGradient = strcmp(methodDrop.Value, 'Gradiente da (0,0)');
                if isGradient
                    fitEdit.Enable = 'off';
                    gradientEdit.Enable = 'on';
                else
                    fitEdit.Enable = 'on';
                    gradientEdit.Enable = 'off';
                end
            end

            function start(app, diag, method, nGrid, nFit, maxGradientCalls)
                if nGrid < 2 || nGrid ~= floor(nGrid)
                    uialert(diag, 'Usa almeno 2 punti griglia interi per il contour.', 'Parametri non validi');
                    return;
                end
                if strcmp(method, 'Griglia + fitter')
                    if nFit < 0 || nFit ~= floor(nFit)
                        uialert(diag, 'Usa un numero intero non negativo di iterazioni.', 'Parametri non validi');
                        return;
                    end
                else
                    if maxGradientCalls < 3 || maxGradientCalls ~= floor(maxGradientCalls)
                        uialert(diag, 'Il gradiente richiede almeno 3 chiamate intere al kernel.', 'Parametri non validi');
                        return;
                    end
                    if ~strcmp(app.Drop_AxisX.Value, 'Intermesh IN [mm]') || ...
                            ~strcmp(app.Drop_AxisY.Value, 'Intermesh OUT [mm]') || ...
                            app.Edit_MinX.Value ~= 0 || app.Edit_MinY.Value ~= 0 || ...
                            app.Edit_MaxX.Value <= 0 || app.Edit_MaxY.Value <= 0
                        uialert(diag, ...
                            'Il gradiente richiede X = I_in, Y = I_out, minimi 0 e massimi positivi.', ...
                            'Assi o intervalli non validi');
                        return;
                    end
                end
                delete(diag);
                app.runAnalysis(nGrid, nFit, method, maxGradientCalls);
            end
        end

        function runAnalysis(app, nGrid, nFit, method, maxGradientCalls)
            % 1. Input Base
            base.N = app.Edit_N.Value; base.P = app.Edit_P.Value; base.R = app.Edit_R.Value;
            base.I_in = app.Edit_I_in.Value; base.I_out = app.Edit_I_out.Value;

            % 2. Recupera Dati Lamiera (da Struttura Caricata)
            S = app.CurrentSheetData;
            base.t = S.Geo.t;
            base.W = S.Geo.W;
            base.E = S.Mat.E;
            base.Sy = S.Mat.Sy;
            base.sig0 = base.Sy;
            base.H_kin = S.Mat.H_kin;
            base.K0 = S.Defects.K0_Geo;
            base.Initial_Eps_Pl = S.State.Eps_Pl_Final;
            base.Initial_Sigma = S.State.Sigma_Res;
            % Compatibilita' con i .sheet creati prima che il generatore
            % salvasse il profilo dello stress longitudinale nello stato.
            isVirginState = all(S.State.Eps_Pl_Final(:) == 0);
            if isfield(S.State, 'Alpha_Final')
                isVirginState = isVirginState && all(S.State.Alpha_Final(:) == 0);
            end
            if isVirginState && all(base.Initial_Sigma(:) == 0) && ...
                    isfield(S.Defects, 'Sig_Long') && S.Defects.Sig_Long ~= 0
                base.Initial_Sigma = linspace(-1, 1, 51)' * S.Defects.Sig_Long;
            end

            % Rm check (Se non presente, stima safe)
            if isfield(S.Mat, 'Rm'), base.Rm = S.Mat.Rm; else, base.Rm = base.Sy * 1.5; end

            % Gestione Memoria Plastica (Multi-Pass)
            if isfield(S, 'State') && isfield(S.State, 'Alpha_Final')
                base.Initial_Alpha = S.State.Alpha_Final;
                disp('Simulazione Multi-Pass: Caricata memoria plastica (Backstress).');
            end

            % Gestione Modello Materiale
            modMap = containers.Map({'Linear','Ludwik','Voce'}, {1, 2, 3});
            if isKey(modMap, S.Mat.Model)
                base.ModelType = modMap(S.Mat.Model);
            else
                base.ModelType = 1; % Fallback
            end

            % Parametri specifici (Mapping generico P1/P2)
            if base.ModelType == 1, base.H_iso = S.Mat.P1;
            elseif base.ModelType == 2, base.K_hol = S.Mat.P1; base.n_hol = S.Mat.P2;
            elseif base.ModelType == 3, base.S_sat = S.Mat.P1; base.b_voce = S.Mat.P2;
            end

            % 2. Setup Griglia
            field_x = app.VarMap{strcmp(app.VarMap(:,1), app.Drop_AxisX.Value), 2};
            field_y = app.VarMap{strcmp(app.VarMap(:,1), app.Drop_AxisY.Value), 2};
            if strcmp(method, 'Gradiente da (0,0)')
                app.runGradientAnalysis(base, field_x, field_y, maxGradientCalls, nGrid);
                return;
            end
            range_x = linspace(app.Edit_MinX.Value, app.Edit_MaxX.Value, nGrid);
            range_y = linspace(app.Edit_MinY.Value, app.Edit_MaxY.Value, nGrid);

            [GRID_X, GRID_Y] = meshgrid(range_x, range_y);
            app.GridResults = struct();
            RES_STRESS = zeros(size(GRID_X)); RES_CURV = zeros(size(GRID_X));
            FAIL_MASK = false(size(GRID_X));


            d = uiprogressdlg(app.UIFigure, 'Title', 'Simulazione...', 'Message', 'Calcolo Mappa...');

            try
                total = numel(GRID_X);
                d.Indeterminate = 'off';

                for k = 1:total
                    d.Value = k / (total + max(nFit, 1) * 4);

                    % Aggiorna parametri macchina per questo punto della griglia
                    p_curr = base;
                    p_curr = app.updatePStruct(p_curr, field_x, GRID_X(k));
                    p_curr = app.updatePStruct(p_curr, field_y, GRID_Y(k));
                    
                    [M, ~] = Leveler_Kernel_CIM(p_curr);
                    RES_STRESS(k) = M.Residual_Stress_Surface;
                    RES_CURV(k) = M.Curvature;
                    FAIL_MASK(k) = M.Max_Total_Stress > base.Rm;
                end

                app.GridResults.X = GRID_X; app.GridResults.Y = GRID_Y;
                app.GridResults.S = RES_STRESS; app.GridResults.C = RES_CURV;
                app.GridResults.Fail = FAIL_MASK;
                app.GridResults.Base = base; app.GridResults.FieldX = field_x; app.GridResults.FieldY = field_y;

                % Il fitter lavora sugli stessi due risultati della singola striscia.
                target_mode = app.Drop_OptMode.Value;
                if strcmp(target_mode, 'RES STRESS')
                    TARGET_MAP = RES_STRESS;
                else
                    TARGET_MAP = abs(RES_CURV);
                end
                [current_min, idx] = min(TARGET_MAP(:));
                best_x = GRID_X(idx); best_y = GRID_Y(idx);

                d.Message = ['Ottimizzazione (' target_mode ')...'];
                FIT_X = zeros(4*nFit+1, 1); FIT_Y = zeros(4*nFit+1, 1);
                pathLength = 1;
                FIT_X(1) = best_x; FIT_Y(1) = best_y;
                step_x = (max(range_x)-min(range_x))/10;
                step_y = (max(range_y)-min(range_y))/10;

                for iter = 1:nFit
                    found_better = false;
                    nb = [best_x+step_x, best_y; best_x-step_x, best_y; ...
                          best_x, best_y+step_y; best_x, best_y-step_y];
                    for n = 1:4
                        cx = nb(n,1); cy = nb(n,2);
                        if cx<min(range_x)||cx>max(range_x)||cy<min(range_y)||cy>max(range_y), continue; end
                        p = base;
                        p = app.updatePStruct(p, field_x, cx);
                        p = app.updatePStruct(p, field_y, cy);
                        [M, ~] = Leveler_Kernel_CIM(p);
                        if strcmp(target_mode, 'RES STRESS')
                            val = M.Residual_Stress_Surface;
                        else
                            val = abs(M.Curvature);
                        end
                        if M.Max_Total_Stress > base.Rm, continue; end
                        if val < current_min
                            current_min = val; best_x = cx; best_y = cy; found_better = true;
                            pathLength = pathLength + 1;
                            FIT_X(pathLength) = best_x; FIT_Y(pathLength) = best_y;
                        end
                    end
                    if ~found_better
                        step_x = step_x / 2;
                        step_y = step_y / 2;
                    end
                    if iter > 2 && step_x < 1e-4, break; end
                end
                app.GridResults.FitPathX = FIT_X(1:pathLength);
                app.GridResults.FitPathY = FIT_Y(1:pathLength);
                app.GridResults.PathX = app.GridResults.FitPathX;
                app.GridResults.PathY = app.GridResults.FitPathY;
            catch ME
                close(d); uialert(app.UIFigure, ME.message, 'Errore'); return;
            end
            close(d);

            app.updateDetailPlots(best_x, best_y, true);
            app.Btn_ShowStress.Enable = 'on';
            app.Btn_ShowHysteresis.Enable = 'on';
        end

        function runGradientAnalysis(app, base, field_x, field_y, maxCalls, nGrid)
            if ~strcmp(field_x, 'I_in') || ~strcmp(field_y, 'I_out')
                uialert(app.UIFigure, ...
                    'Il gradiente da (0,0) usa I_in sull''asse X e I_out sull''asse Y.', ...
                    'Assi non validi');
                return;
            end
            if app.Edit_MinX.Value ~= 0 || app.Edit_MinY.Value ~= 0 || ...
                    app.Edit_MaxX.Value <= 0 || app.Edit_MaxY.Value <= 0
                uialert(app.UIFigure, ...
                    'Per il gradiente imposta minimo 0 su entrambi gli assi e massimi positivi.', ...
                    'Intervallo non valido');
                return;
            end

            bounds = [0 app.Edit_MaxX.Value; 0 app.Edit_MaxY.Value];
            targetMode = app.Drop_OptMode.Value;
            targetCurvature = strcmp(targetMode, 'Curvature');
            progress = uiprogressdlg(app.UIFigure, 'Title', 'Gradiente numerico', ...
                'Message', 'Calcolo dalla configurazione (0,0)...');
            progress.Indeterminate = 'off';
            calls = 0;

            try
                best = [0 0];
                [bestValue, bestStress, bestCurv, failed] = evaluatePoint(best);
                if failed, error('Il punto iniziale (0,0) supera Rm.'); end
                reference = max(bestValue, 1e-12);
                traceCalls = NaN(1, maxCalls);
                traceStress = NaN(1, maxCalls);
                traceCurv = NaN(1, maxCalls);
                traceX = NaN(1, maxCalls);
                traceY = NaN(1, maxCalls);
                traceLength = 1;
                traceCalls(1) = calls;
                traceStress(1) = bestStress;
                traceCurv(1) = bestCurv;
                traceX(1) = 0; traceY(1) = 0;
                step = 0.1; % 10% dell'intervallo, come nel benchmark
                h = 0.01;   % Differenze finite all'1% dell'intervallo

                while calls < maxCalls && step >= 1e-4
                    gradient = zeros(1, 2);
                    for dimension = 1:2
                        plus = best; minus = best;
                        plus(dimension) = min(1, best(dimension) + h);
                        minus(dimension) = max(0, best(dimension) - h);
                        plusValue = bestValue; minusValue = bestValue;
                        plusFailed = false; minusFailed = false;
                        if plus(dimension) > best(dimension) && calls < maxCalls
                            [plusValue, ~, ~, plusFailed] = evaluatePoint(plus);
                        end
                        if minus(dimension) < best(dimension) && calls < maxCalls
                            [minusValue, ~, ~, minusFailed] = evaluatePoint(minus);
                        end
                        if plusFailed && minusFailed
                            gradient(dimension) = 0;
                        elseif plusFailed || plus(dimension) == best(dimension)
                            gradient(dimension) = (score(bestValue) - score(minusValue)) ...
                                / (best(dimension) - minus(dimension));
                        elseif minusFailed || minus(dimension) == best(dimension)
                            gradient(dimension) = (score(plusValue) - score(bestValue)) ...
                                / (plus(dimension) - best(dimension));
                        else
                            gradient(dimension) = (score(plusValue) - score(minusValue)) ...
                                / (plus(dimension) - minus(dimension));
                        end
                    end

                    direction = -gradient;
                    direction(best <= 0 & direction < 0) = 0;
                    direction(best >= 1 & direction > 0) = 0;
                    magnitude = norm(direction);
                    if magnitude < 1e-12 || calls >= maxCalls, break; end
                    direction = direction / magnitude;

                    improved = false;
                    for trial = 1:6
                        if calls >= maxCalls, break; end
                        candidate = min(1, max(0, best + step * direction));
                        if all(candidate == best), break; end
                        [value, stress, curv, candidateFailed] = evaluatePoint(candidate);
                        if ~candidateFailed && value < bestValue
                            best = candidate;
                            bestValue = value;
                            improved = true;
                            physical = toPhysical(best);
                            traceLength = traceLength + 1;
                            traceCalls(traceLength) = calls;
                            traceStress(traceLength) = stress;
                            traceCurv(traceLength) = curv;
                            traceX(traceLength) = physical(1);
                            traceY(traceLength) = physical(2);
                            break;
                        end
                        step = step / 2;
                    end
                    if improved, step = min(1.2 * step, 0.25); end
                end

                physical = toPhysical(best);
                traceCalls = traceCalls(1:traceLength);
                traceStress = traceStress(1:traceLength);
                traceCurv = traceCurv(1:traceLength);
                traceX = traceX(1:traceLength);
                traceY = traceY(1:traceLength);

                % La griglia serve solo a disegnare i contour: il gradiente
                % continua a cercare il minimo partendo da (0,0).
                [GRID_X, GRID_Y] = meshgrid(linspace(bounds(1,1), bounds(1,2), nGrid), ...
                    linspace(bounds(2,1), bounds(2,2), nGrid));
                RES_STRESS = zeros(size(GRID_X));
                RES_CURV = zeros(size(GRID_X));
                FAIL_MASK = false(size(GRID_X));
                progress.Value = 0;
                progress.Message = 'Calcolo contour...';
                for k = 1:numel(GRID_X)
                    p = app.updatePStruct(base, field_x, GRID_X(k));
                    p = app.updatePStruct(p, field_y, GRID_Y(k));
                    [M, ~] = Leveler_Kernel_CIM(p);
                    RES_STRESS(k) = M.Residual_Stress_Surface;
                    RES_CURV(k) = M.Curvature;
                    FAIL_MASK(k) = M.Max_Total_Stress > base.Rm;
                    progress.Value = k / numel(GRID_X);
                end
                app.GridResults = struct('Mode', 'Gradient', 'Base', base, ...
                    'FieldX', field_x, 'FieldY', field_y, ...
                    'X', GRID_X, 'Y', GRID_Y, 'S', RES_STRESS, ...
                    'C', RES_CURV, 'Fail', FAIL_MASK, ...
                    'TraceCalls', traceCalls, 'TraceStress', traceStress, ...
                    'TraceCurv', traceCurv, 'TraceX', traceX, 'TraceY', traceY, ...
                    'PathX', traceX, 'PathY', traceY, ...
                    'GradientCalls', calls, 'ContourCalls', numel(GRID_X));
                close(progress);
                app.updateDetailPlots(physical(1), physical(2), true);
                app.Btn_ShowStress.Enable = 'on';
                app.Btn_ShowHysteresis.Enable = 'on';
                uialert(app.UIFigure, sprintf([ ...
                    'I_in = %.4f mm | I_out = %.4f mm\n' ...
                    'RMS residuo = %.4f MPa\nCurvatura = %.6g 1/m\n' ...
                    'Chiamate gradiente: %d | contour: %d'], ...
                    physical(1), physical(2), traceStress(end), traceCurv(end), ...
                    calls, numel(GRID_X)), ...
                    'Risultato gradiente');
            catch ME
                if isvalid(progress), close(progress); end
                uialert(app.UIFigure, ME.message, 'Errore gradiente');
            end

            function physical = toPhysical(u)
                physical = bounds(:, 1)' + u .* (bounds(:, 2) - bounds(:, 1))';
            end

            function transformed = score(value)
                transformed = value / reference;
                if targetCurvature, transformed = transformed^2; end
            end

            function [value, stress, curv, isFailed] = evaluatePoint(u)
                physicalPoint = toPhysical(u);
                p = app.updatePStruct(base, field_x, physicalPoint(1));
                p = app.updatePStruct(p, field_y, physicalPoint(2));
                [M, ~] = Leveler_Kernel_CIM(p);
                calls = calls + 1;
                stress = M.Residual_Stress_Surface;
                curv = abs(M.Curvature) * 1000;
                isFailed = M.Max_Total_Stress > base.Rm;
                if targetCurvature, value = curv; else, value = stress; end
                progress.Value = min(calls / maxCalls, 1);
                progress.Message = sprintf('%d / %d chiamate al kernel', calls, maxCalls);
            end
        end

        function p = updatePStruct(~, p, field, val)
            p.(field) = val;
            if strcmp(field, 'N'), p.N = round(val); end
        end

        % --- DASHBOARD ---
        function updateDetailPlots(app, sel_x, sel_y, isOptimized)
            if nargin < 4, isOptimized = false; end
            if isempty(app.GridResults), return; end
            res = app.GridResults;

            % 1. Recupera la struttura base PRIMA di tutto
            p = res.Base;

            % Funzione annidata per i contour plot
            function safe_contour(ax, Z, title_s)
                cla(ax);
                min_z = min(Z(:)); max_z = max(Z(:));
                delta = max_z - min_z;

                hold(ax, 'on');
                if delta < 1e-9
                    [~, h] = contourf(ax, res.X, res.Y, Z, [min_z-0.01, min_z+0.01]);
                else
                    [~, h] = contourf(ax, res.X, res.Y, Z, 100, 'LineStyle', 'none');
                end

                row = dataTipTextRow('Valore:', Z); % Crea la riga con i dati di Z
                h.DataTipTemplate.DataTipRows(end+1) = row; % La aggiunge all'etichetta

                colormap(ax, 'jet'); colorbar(ax);

                % Grid Points
                plot(ax, res.X(:), res.Y(:), 'k.', 'MarkerSize', 4, 'HitTest','off');

                % Percorso dei punti accettati dall'ottimizzatore
                if isfield(res, 'PathX') && ~isempty(res.PathX)
                    plot(ax, res.PathX, res.PathY, 'k-', 'LineWidth', 3.5, 'HitTest', 'off');
                    plot(ax, res.PathX, res.PathY, 'w-o', 'LineWidth', 1.8, ...
                        'MarkerSize', 5, 'MarkerFaceColor', 'w', 'MarkerEdgeColor', 'k', ...
                        'HitTest', 'off', 'Tag', 'OptimizationPath');
                    plot(ax, res.PathX(1), res.PathY(1), 'wo', 'MarkerSize', 10, ...
                        'LineWidth', 1.5, 'MarkerFaceColor', 'b', 'HitTest', 'off', ...
                        'Tag', 'OptimizationStart');
                end

                % Punti Rottura
                if isfield(res, 'Fail') && any(res.Fail(:))
                    plot(ax, res.X(res.Fail), res.Y(res.Fail), 'kx', 'MarkerSize', 10, 'LineWidth', 2, 'HitTest', 'off');
                end

                % Punto Selezionato
                color = 'r'; if isOptimized, color = 'g'; end
                plot(ax, sel_x, sel_y, 'wp', 'MarkerSize', 14, ...
                    'MarkerFaceColor', color, 'Tag', 'OptimizationSelection');

                hold(ax, 'off'); ax.Title.String = title_s;
            end

            safe_contour(app.Ax_StressMap, res.S, 'Residual stress RMS [MPa]');
            safe_contour(app.Ax_CurvMap, abs(res.C)*1000, 'Curvature [1/m]');

            % 2. Aggiorna p con i valori del punto selezionato (X, Y)
            p = app.updatePStruct(p, res.FieldX, sel_x);
            p = app.updatePStruct(p, res.FieldY, sel_y);

            % 3. Calcola Dettagli per il punto selezionato
            [M, D] = Leveler_Kernel_CIM(p);
            D.Curvature = M.Curvature;
            D.p = p;

            % --- ADAPTER: Compatibilità CIM -> App ---
            % 1. Alias per la curvatura (App usa Kappa_Geo, CIM usa Kappa)
            if ~isfield(D, 'Kappa_Geo'), D.Kappa_Geo = D.Kappa; end

            % 2. Trasponi la Storia degli Stress (CIM: Time x Layers, App: Layers x Time)
            if isfield(D, 'Stress_History') && size(D.Stress_History, 1) > size(D.Stress_History, 2)
                D.Sigma_History = D.Stress_History'; % Crea il campo Sigma_History trasposto
            else
                D.Sigma_History = zeros(length(D.z), length(D.x)); % Fallback
            end

            % 3. Ricostruisci gli indici dei Picchi (Sotto i rulli)
            % Il CIM non li calcola nativamente, li troviamo geometricamente ora
            if ~isfield(D, 'Idx_Peak')
                D.Idx_Peak = zeros(length(D.Machine.Xc), 1);
                for i = 1:length(D.Machine.Xc)
                    [~, D.Idx_Peak(i)] = min(abs(D.x - D.Machine.Xc(i)));
                end
            end

            % 4. Estrai Stress ai Picchi (Serve per i punti rossi nel grafico isteresi)
            if ~isfield(D, 'Stress_At_Peaks')
                D.Stress_At_Peaks = D.Sigma_History(:, D.Idx_Peak);
            end

            % 5. Campi Dummy per evitare errori su grafici non supportati dal CIM
            if ~isfield(D, 'Plastic_Profile'), D.Plastic_Profile = zeros(size(D.x)); end
            if ~isfield(D, 'Yield_Rolls'), D.Yield_Rolls = zeros(length(D.z), length(D.Machine.Xc)); end

            % Salva dati adattati
            app.CurrentDetailData = D;
            x_lims = [-p.P, (p.N+1)*p.P];


            % --- Grafico 1: Macchina & Linea Elastica (Metodo Ricostruzione Robusta) ---
            ax = app.Ax_Machine;
            cla(ax); grid(ax, 'on'); hold(ax, 'on'); box(ax, 'on'); axis(ax, 'equal');

            % 1. Ricostruzione Linea Elastica Diretta da Kappa
            % Questo metodo funziona SEMPRE, sia per FDM che per CIM
            if isfield(D, 'Kappa') && isfield(D, 'x')
                x_plot = D.x;

                % Doppia integrazione numerica della curvatura
                % Theta(x) = int(Kappa) dx
                theta_plot = cumtrapz(x_plot, D.Kappa);
                % y(x) = int(Theta) dx
                y_plot = cumtrapz(x_plot, theta_plot);

                % (Opzionale) Ruota per allineare l'ultimo rullo se necessario
                % Ma per ora il shift verticale è sufficiente per vedere la forma.
            else
                x_plot = []; y_plot = [];
            end

            % Disegno Lamiera (Blu solido con spessore)
            thk = p.t;
            if ~isempty(x_plot)
                X_poly = [x_plot; flipud(x_plot)];
                Y_poly = [y_plot + thk/2; flipud(y_plot - thk/2)];
                fill(ax, X_poly, Y_poly, [0.4 0.7 1.0], 'EdgeColor', 'b', 'FaceAlpha', 0.8);
            end

            % 2. Disegno Rulli
            Mchn = D.Machine;
            theta = linspace(0, 2*pi, 60);

            for i = 1:length(Mchn.Xc)
                cx = Mchn.Xc(i);
                cy = Mchn.Yc(i);

                % Corpo Rullo (Grigio)
                fill(ax, cx + Mchn.R*cos(theta), cy + Mchn.R*sin(theta), ...
                    [0.85 0.85 0.85], 'EdgeColor', 'k');

                % Centro Rullo (+)
                plot(ax, cx, cy, 'k+', 'MarkerSize', 6);

                % --- NUOVO: PUNTO DI CONTATTO E ANGOLO (Solo se i dati CIM esistono) ---
                if isfield(D, 'Segments') && length(D.Segments) >= i
                    % Nota: Il segmento 'i' termina esattamente sul rullo 'i' (Nodo i+1)
                    % per via del tavolo di ingresso virtuale aggiunto nel Kernel v2.

                    x_cnt = D.Segments(i).x_global(end);
                    y_cnt = D.Segments(i).Deflection(end);
                    angle_rad = D.Segments(i).Slope(end);

                    % A. Punto Rosso (Contatto sulla lamiera)
                    plot(ax, x_cnt, y_cnt, 'ro', 'MarkerFaceColor', 'r', 'MarkerSize', 4);

                    % B. Testo Angolo (Radianti)
                    % Lo posizioniamo sopra o sotto in base al tipo di rullo per leggibilità
                    offset_txt = p.R * 0.5; % Distanza dal centro
                    if mod(i,2) ~= 0
                        % Rullo Dispari (Inferiore) -> Scrivi sopra la lamiera
                        txt_y = y_cnt + offset_txt;
                        va = 'bottom';
                    else
                        % Rullo Pari (Superiore) -> Scrivi sotto la lamiera
                        txt_y = y_cnt - offset_txt;
                        va = 'top';
                    end

                    text(ax, x_cnt, txt_y, sprintf('%.4f rad', angle_rad), ...
                        'HorizontalAlignment', 'center', 'Color', 'r', ...
                        'FontSize', 8, 'VerticalAlignment', va, 'FontWeight', 'bold');
                end
            end

            % Limiti assi: allarga un po' per vedere entrata/uscita
            if ~isempty(x_plot)
                xlim(ax, [min(x_plot)-p.P, max(x_plot)+p.P]);
                % Auto-scale Y per vedere bene la deformazione (centrata sullo spessore)
                ylim(ax, [-p.R*1.5, p.R*1.5]); % Zoom sui rulli
            end

            ax.Title.String = 'Machine geometry and Elastic line';
            xlabel(ax, 'Length [mm]'); ylabel(ax, 'Hight [mm]');


            % --- Grafico 2: Curvatura (Nuova Versione CIM) ---
            ax = app.Ax_Curvature;
            cla(ax); grid(ax, 'on'); hold(ax, 'on'); box(ax, 'on');

            % Recupera Curvatura Globale
            k_plot = []; x_k_plot = [];

            if isfield(D, 'Kappa') && length(D.Kappa) > length(D.Machine.Xc)
                % Se il kernel ha restituito la storia completa (array lungo)
                k_plot = D.Kappa;
                x_k_plot = D.x;
            elseif isfield(D, 'Segments')
                % --- OTTIMIZZAZIONE PREALLOCAZIONE ---
                num_seg = length(D.Segments);
                if num_seg > 0
                    % Calcoliamo i punti totali:
                    % Il primo segmento ha N punti, i successivi (N-1) perché togliamo la sovrapposizione
                    pts_per_seg = length(D.Segments(1).x_global);
                    total_pts = pts_per_seg + (num_seg - 1) * (pts_per_seg - 1);

                    % 1. Preallocazione (molto più veloce)
                    x_k_plot = zeros(total_pts, 1);
                    k_plot   = zeros(total_pts, 1);

                    % 2. Riempimento indicizzato
                    curr_idx = 1;
                    for k = 1:num_seg
                        xk = D.Segments(k).x_global;
                        kk = D.Segments(k).Curvature;

                        if k > 1
                            xk(1) = []; kk(1) = []; % Rimuovi punto sovrapposto
                        end

                        n = length(xk);
                        x_k_plot(curr_idx : curr_idx + n - 1) = xk;
                        k_plot(curr_idx : curr_idx + n - 1)   = kk;

                        curr_idx = curr_idx + n;
                    end
                else
                    x_k_plot = []; k_plot = [];
                end
            end

            if ~isempty(k_plot)
                % Disegna Area Curvatura
                area(ax, x_k_plot, k_plot * 1000, 'FaceColor', 'c', 'FaceAlpha', 0.2);
                plot(ax, x_k_plot, k_plot * 1000, 'b-', 'LineWidth', 1.5);


                % Linea Zero
                yline(ax, 0, 'k-', 'Alpha', 0.5);

                % Mostra Curvatura Residua Finale (Linea Rossa + Testo)
                if isfield(D, 'Curvature')
                    k_res = D.Curvature * 1000; % Conversione in [1/m]

                    % 1. Linea orizzontale tratteggiata
                    yline(ax, k_res, 'r--', 'LineWidth', 1.5);

                    % 2. Testo con il valore numerico
                    txt = sprintf('Res: %.3f 1/m', k_res);

                    % Posizionamento testo: Estremità destra del grafico, sopra la linea
                    x_txt = max(x_k_plot);
                    text(ax, x_txt, k_res, txt, ...
                        'VerticalAlignment', 'bottom', ...
                        'HorizontalAlignment', 'right', ...
                        'Color', 'r', 'FontSize', 9, 'FontWeight', 'bold', ...
                        'BackgroundColor', [1 1 1 0.7]); % Sfondo semitrasparente per leggibilità
                end
                % --- AGGIUNTA: Croci Rottura su Curvatura ---
                % Controlla se lo stress totale massimo ha superato Rm
                if isfield(D, 'Max_Total_Stress') && isfield(p, 'Rm') && D.Max_Total_Stress > p.Rm
                    % Trova il punto dove avviene la rottura (max curvature point o ultimo punto)
                    [~, idx_fail] = max(abs(k_plot));
                    plot(ax, x_k_plot(idx_fail), k_plot(idx_fail)*1000, 'kx', 'MarkerSize', 12, 'LineWidth', 2);
                    text(ax, x_k_plot(idx_fail), k_plot(idx_fail)*1000, ' BREAK!', 'Color', 'r', 'FontWeight', 'bold');
                end
            end

            ax.Title.String = 'Curvature Trend [1/m]';
            ylabel(ax, 'Curvatura \kappa');
            if ~isempty(x_plot), xlim(ax, [min(x_plot), max(x_plot)]); end


            % --- Grafico 3: Tasso di Plasticizzazione ---

            ax = app.Ax_Plastic;
            cla(ax); grid(ax, 'on'); hold(ax, 'on'); box(ax, 'on');

            % 1. Recupera i dati (con supporto per CIM e FDM)
            x_plast = []; y_plast = [];

            if isfield(D, 'Plastic_Profile')
                % Nuovo Kernel CIM v2.0
                x_plast = D.x;
                y_plast = D.Plastic_Profile;
            elseif isfield(D, 'Segments')
                % Fallback (se il kernel non è stato aggiornato bene)
                x_plast = D.x;
                y_plast = zeros(size(D.x));
            end

            % 2. Disegno Area Arancione
            if ~isempty(x_plast)
                area(ax, x_plast, y_plast, 'FaceColor', [1 0.5 0.2], 'FaceAlpha', 0.4, 'EdgeColor', 'none');
                plot(ax, x_plast, y_plast, 'r-', 'LineWidth', 1.5);

                % Target Line (Solitamente si punta all'80% sui primi rulli)
                yline(ax, 80, 'g--', 'LineWidth', 1.5, 'Label', 'Target 80%');

                % Limiti assi
                ax.YLim = [0, 100];
                if ~isempty(x_plot), xlim(ax, [min(x_plot), max(x_plot)]); end
            end

            ax.Title.String = '3. Tasso di Plasticizzazione (Penetrazione %)';
            ax.XLabel.String = 'Posizione [mm]';
            ax.YLabel.String = '% Sezione Snervata';


        end

        function openStressWindow(app)
            if isempty(app.CurrentDetailData), return; end
            D = app.CurrentDetailData;
            N = length(D.Machine.Xc);

            f = uifigure('Name', 'Analisi Stress per Rullo', 'Position', [100 100 1100 600]);
            t = tiledlayout(f, 'flow', 'Padding', 'compact', 'TileSpacing', 'compact');
            max_res = max(abs([D.Roll_Residuals(:); D.Sigma_Res(:)]));
            max_load = 0;
            if isfield(D, 'Stress_At_Peaks')
                max_load = max(abs(D.Stress_At_Peaks(:)));
            end
            limit_x = 1.1 * max(max_res, max_load);
            if limit_x == 0, limit_x = 10; end

            % % --- INIZIO AGGIUNTA: Riquadro 0 (Ingresso/Decoiling) ---
            %
            % % 1. Calcolo Stress Iniziale (basato su R_coil dell'input)
            % % Nota: D.p contiene i parametri della lamiera (E, Sy, ecc)
            % if isfield(app.UIFigure.Children, 'Edit_CoilRad') % Controllo sicurezza
            %     R_c = app.Edit_CoilRad.Value;
            % else
            %     R_c = 800; % Fallback se non definito
            % end
            %
            % % Calcolo profilo: Sigma = E * (y / R) tappato a Sy
            % sig_in = (D.z ./ R_c) * D.p.E;
            % sig_in = max(min(sig_in, D.p.Sy), -D.p.Sy); % Taglio plastico
            %
            % % 2. Creazione Plot
            % ax0 = nexttile(t);
            % hold(ax0, 'on'); grid(ax0, 'on'); box(ax0, 'on');
            %
            % % Disegno linee limite elastico (Sfondo o riferimento)
            % xline(ax0, D.p.Sy, 'r--', 'Alpha', 0.5);
            % xline(ax0, -D.p.Sy, 'r--', 'Alpha', 0.5);
            % xline(ax0, 0, 'k-', 'Alpha', 0.3);
            %
            % % Plot Stress
            % plot(ax0, sig_in, D.z, 'r-', 'LineWidth', 2);
            %
            % % Estetica
            % ax0.Title.String = sprintf('Ingresso\n(R_{coil}=%.0f)', R_c);
            % ax0.XLabel.String = 'MPa';
            %
            % % Imposta scala asse X coerente con gli altri grafici (o fissa su Sy)
            % max_s = max(D.p.Sy * 1.2, max(abs(sig_in)));
            % xlim(ax0, [-max_s, max_s]);

            for i = 1:N
                ax = nexttile(t); hold(ax, 'on'); grid(ax, 'on'); box(ax, 'on');
                z_vals = D.z;

                % 1. DISEGNO ZONA ROSSA (Sfondo)
                is_plast = D.Yield_Rolls(:, i) > 0.5;
                if any(is_plast)
                    for j = 1:length(z_vals)
                        if is_plast(j)
                            dz = z_vals(2)-z_vals(1);
                            fill(ax, [-1e9 1e9 1e9 -1e9], ...
                                [z_vals(j)-dz/2, z_vals(j)-dz/2, z_vals(j)+dz/2, z_vals(j)+dz/2], ...
                                [1 0.85 0.85], 'EdgeColor', 'none');
                        end
                    end
                end

                % 2. STRESS SOTTO CARICO (Grigio Tratteggiato)
                if isfield(D, 'Stress_At_Peaks')
                    plot(ax, D.Stress_At_Peaks(:, i), D.z, ...
                        'Color', [0.4 0.4 0.4], 'LineStyle', '--', 'LineWidth', 1.5);
                end

                % 3. STRESS RESIDUO (Blu Continuo)
                plot(ax, D.Roll_Residuals(:, i), D.z, 'b.-', 'LineWidth', 1.5);

                xline(ax, 0, 'k'); % Asse zero

                ax.Title.String = sprintf('Rullo %d', i);

                ax.XLim = [-limit_x, limit_x];
            end

            % Stato residuo finale dopo l'uscita dalla macchina.
            ax = nexttile(t); hold(ax, 'on'); grid(ax, 'on'); box(ax, 'on');
            ax.Tag = 'ExitResidualStress';
            plot(ax, D.Sigma_Res, D.z, 'b.-', 'LineWidth', 1.5, ...
                'Tag', 'ExitResidualStressProfile');
            xline(ax, 0, 'k');
            ax.XLim = [-limit_x, limit_x];
            ax.Title.String = 'Uscita - Stress residuo';
            ax.XLabel.String = 'Stress [MPa]';
            ax.YLabel.String = 'Spessore [mm]';
        end

        function openMaterialWindow(app)
            if isempty(app.CurrentDetailData), return; end
            p = app.CurrentDetailData.p;
            f = uifigure('Name','Materiale','Position',[300 300 500 400]);
            ax = uiaxes(f,'Position',[50 50 400 300]); grid(ax,'on');
            ep = linspace(0,0.05,100); sig=zeros(size(ep));
            for i=1:length(ep), v=ep(i);
                if p.ModelType==1, R=p.Sy+p.H_iso*v;
                elseif p.ModelType==2, R=p.Sy+p.K_hol*(v^p.n_hol);
                elseif p.ModelType==3, R=p.S_sat-(p.S_sat-p.Sy)*exp(-p.b_voce*v); end
                sig(i)=R;
            end
            plot(ax,ep*100,sig,'k-','LineWidth',2); xlabel(ax,'%'); ylabel(ax,'Stress');
        end

        function onMapClick(app, src, event)
            if isempty(app.GridResults), return; end
            if isfield(app.GridResults, 'Mode') && strcmp(app.GridResults.Mode, 'Gradient'), return; end
            pt = event.IntersectionPoint; app.updateDetailPlots(pt(1), pt(2), false);
        end

        function onModelChange(app, ~)
            val = app.Drop_Model.Value;
            if strcmp(val, 'Lineare'), app.Label_Spec1.Text='H_iso'; app.Edit_Spec1.Value=500; app.Label_Spec2.Visible='off'; app.Edit_Spec2.Visible='off';
            elseif strcmp(val, 'Ludwik'), app.Label_Spec1.Text='K'; app.Edit_Spec1.Value=500; app.Label_Spec2.Visible='on'; app.Label_Spec2.Text='n'; app.Edit_Spec2.Value=0.25;
            elseif strcmp(val, 'Voce'), app.Label_Spec1.Text='S_sat'; app.Edit_Spec1.Value=450; app.Label_Spec2.Visible='on'; app.Label_Spec2.Text='b'; app.Edit_Spec2.Value=8;
            end
        end

        % --- POPUP: CICLO ISTERESI INTERATTIVO CON SLIDER ---
        function openHysteresisWindow(app)
            if isempty(app.CurrentDetailData), return; end
            D = app.CurrentDetailData;
            p = D.p;

            % Check compatibilità Kernel
            if ~isfield(D, 'Sigma_History')
                uialert(app.UIFigure, 'Ricompila il Kernel per supportare la storia completa (Sigma_History)!', 'Dati Mancanti');
                return;
            end

            % Layout Finestra
            f = uifigure('Name', 'Ciclo Isteresi Interattivo', 'Position', [150 150 800 600]);
            gl = uigridlayout(f, [2, 1]);
            gl.RowHeight = {'1x', 80}; % Grafico sopra, Controlli sotto

            % Grafico
            ax = uiaxes(gl);
            grid(ax, 'on'); hold(ax, 'on'); box(ax, 'on');
            xlabel(ax, 'Strain Totale \epsilon'); ylabel(ax, 'Stress \sigma [MPa]');

            % Pannello Controlli
            pnl = uipanel(gl, 'Title', 'Posizione Fibra (Spessore z)');

            % Slider
            sld = uislider(pnl, 'Position', [50 40 600 3], ...
                'Limits', [-p.t/2, p.t/2], ...
                'Value', p.t/2, ... % Default: Top
                'ValueChangedFcn', @(src,e) updatePlot(src.Value));

            % Label Valore
            lbl = uilabel(pnl, 'Position', [680 30 100 30], 'Text', sprintf('z = %.2f', p.t/2), 'FontSize', 14, 'FontWeight', 'bold');

            % --- Funzione Aggiornamento ---
            function updatePlot(z_req)
                cla(ax); hold(ax, 'on'); grid(ax, 'on');

                % 1. Trova indice layer più vicino
                [~, idx_z] = min(abs(D.z - z_req));
                z_act = D.z(idx_z);
                lbl.Text = sprintf('z = %.2f', z_act);
                title(ax, sprintf('Ciclo Isteresi Fibra z = %.2f mm', z_act));

                % 2. Recupera Storie per questa fibra
                Sig_Hist = D.Sigma_History(idx_z, :);
                % Strain Totale = -z * (K_geo - K0)
                Eps_Hist = -z_act * (D.Kappa_Geo - p.K0);

                % Plot Linea Blu (Percorso)
                plot(ax, Eps_Hist, Sig_Hist, 'b-', 'LineWidth', 1.5);

                % 3. Loop Rulli (Punti Rossi + Springback)
                for i = 1:length(D.Machine.Xc)
                    idx_pk = D.Idx_Peak(i);

                    % A. Punto Sotto Carico (Load)
                    eps_load = Eps_Hist(idx_pk);
                    sig_load = Sig_Hist(idx_pk);

                    plot(ax, eps_load, sig_load, 'ro', 'MarkerFaceColor', 'r', 'MarkerSize', 6);
                    text(ax, eps_load, sig_load, sprintf(' R%d', i), 'VerticalAlignment', 'bottom');

                    % B. Punto Residuo (Simulato)
                    % Prende lo stress residuo specifico di QUESTA fibra (riga idx_z)
                    sig_res = D.Roll_Residuals(idx_z, i);

                    % Calcolo strain residuo (scarico elastico)
                    eps_res = eps_load - (sig_load - sig_res) / p.E;

                    plot(ax, eps_res, sig_res, 'rx', 'MarkerSize', 8, 'LineWidth', 2);

                    % C. Linea Springback Tratteggiata
                    plot(ax, [eps_load, eps_res], [sig_load, sig_res], 'r:', 'LineWidth', 1.2);
                end
            end

            % Primo plot
            updatePlot(p.t/2);
        end

        function saveSession(app)
            if isempty(app.GridResults), return; end
            [file, path] = uiputfile('Sessione.mat');
            if isequal(file,0), return; end
            ResultsToSave = app.GridResults;
            save(fullfile(path, file), 'ResultsToSave');
        end

        function loadSheet(app)
            [file, path] = uigetfile('*.sheet', 'Seleziona File Lamiera');
            if isequal(file,0), return; end

            try
                data = load(fullfile(path, file), '-mat');
                S = data.Sheet;
                app.CurrentSheetData = S;

                infoStr = sprintf("Sheet Loaded \nThickness: %.1f mm | Width: %.0f mm\nSy: %.0f MPa | E: %.0f MPa", ...
                    S.Geo.t, S.Geo.W, S.Mat.Sy, S.Mat.E);


                app.Lbl_SheetInfo.Text = infoStr;
                app.Lbl_SheetInfo.FontColor = [0 0.4 0]; % Verde scuro

                app.Btn_Run.Enable = 'on';

            catch
                uialert(app.UIFigure, 'File non valido o corrotto.', 'Errore');
            end
        end

        function loadSession(app)
            [file, path] = uigetfile('*.mat', 'Apri Sessione');
            if isequal(file,0), return; end
            data = load(fullfile(path, file));
            app.GridResults = data.ResultsToSave;
            % Ripristina solo input Macchina
            b = app.GridResults.Base;
            app.Edit_N.Value = b.N; app.Edit_P.Value = b.P; app.Edit_R.Value = b.R;
            app.Edit_I_in.Value = b.I_in; app.Edit_I_out.Value = b.I_out;

            % Ricostruisce CurrentSheetData dai dati salvati se necessario
            % (Per semplicità, qui ricarichiamo i grafici)
            [~, idx] = min(app.GridResults.S(:));
            app.updateDetailPlots(app.GridResults.X(idx), app.GridResults.Y(idx));
        end

    end

    methods (Access = public)
        function app = LevelerApp
            % 1. Setup Finestra Principale
            app.UIFigure = uifigure('Name', 'Leveler Pro v2.0 - Console', 'Position', [50 50 1400 800]);
            app.GridLayoutMain = uigridlayout(app.UIFigure, [1, 2]);
            app.GridLayoutMain.ColumnWidth = {280, '1x'};

            % 2. Sidebar (Pannello Sinistro)
            app.LeftSidebar = uipanel(app.GridLayoutMain, 'Title', 'Console Comandi');

            % --- DEFINIZIONE GRIGLIA SIDEBAR ---
            sl = uigridlayout(app.LeftSidebar, [22, 4]); % Aumentato a 22 righe per sicurezza
            sl.ColumnWidth = {'1x', '1x', '0.5x', '0.5x'}; % Colonne 3 e 4 più strette per i numeri min/max
            % Imposta altezza 'fit' per adattarsi al contenuto, o fissa pixel per righe critiche
            sl.RowHeight = repmat({'fit'}, 1, 22);
            sl.Padding = [10 10 10 10];
            sl.RowSpacing = 5;

            % Mappatura Parametri per Analisi Sensibilità (X/Y Assi)
            % Colonna 1: Etichetta Dropdown | Colonna 2: Nome Variabile Struct
           % Mappatura Parametri per Analisi Sensibilità (X/Y Assi)
            % Colonna 1: Etichetta Dropdown | Colonna 2: Nome Variabile Struct
            app.VarMap = { ...
                'Intermesh IN [mm]',        'I_in'; ...
                'Intermesh OUT [mm]',       'I_out'; ...
                'Spessore (t) [mm]',        't'; ...
                'Snervamento (Sy) [MPa]',   'Sy'; ...
                'Modulo Young (E) [MPa]',   'E'; ...
                'Curvatura Init (K0) [1/m]','K0'; ...
                'Passo (P) [mm]',           'P'; ...
                'Raggio (R) [mm]',          'R'; ...
                'N. Rulli',                 'N'; ...
                % --- PARAMETRI MATERIALE AGGIUNTI ---
                'Hardening Kin. (H) [MPa]',    'H_kin'; ...
                'Linear Hard. (H_iso) [MPa]',  'H_iso'; ...   % Per Modello Lineare
                'Ludwik Strength (K) [MPa]',   'K_hol'; ...   % Per Modello Ludwik
                'Ludwik Exponent (n)',         'n_hol'; ...   % Per Modello Ludwik
                'Voce Saturation (S) [MPa]',   'S_sat'; ...   % Per Modello Voce
                'Voce Rate (b)',               'b_voce' ...   % Per Modello Voce
                };

            % --- SEZIONE 1: MACCHINA ---
            l1 = uilabel(sl, 'Text', 'MACCHINA', 'FontWeight', 'bold');
            l1.Layout.Row = 1; l1.Layout.Column = [1 4];

            l2 = uilabel(sl, 'Text', 'N Rulli:', 'HorizontalAlignment', 'right');
            l2.Layout.Row = 2; l2.Layout.Column = 1;
            app.Edit_N = uieditfield(sl, 'numeric', 'Value', 11);
            app.Edit_N.Layout.Row = 2; app.Edit_N.Layout.Column = 2;

            l3 = uilabel(sl, 'Text', 'Passo P:', 'HorizontalAlignment', 'right');
            l3.Layout.Row = 3; l3.Layout.Column = 1;
            app.Edit_P = uieditfield(sl, 'numeric', 'Value', 90);
            app.Edit_P.Layout.Row = 3; app.Edit_P.Layout.Column = 2;

            l4 = uilabel(sl, 'Text', 'Raggio R:', 'HorizontalAlignment', 'right');
            l4.Layout.Row = 4; l4.Layout.Column = 1;
            app.Edit_R = uieditfield(sl, 'numeric', 'Value', 80);
            app.Edit_R.Layout.Row = 4; app.Edit_R.Layout.Column = 2;

            % --- SEZIONE 2: PROCESSO ---
            l5 = uilabel(sl, 'Text', 'PROCESSO', 'FontWeight', 'bold');
            l5.Layout.Row = 6; l5.Layout.Column = [1 2];

            l6 = uilabel(sl, 'Text', 'I_in [mm]:', 'HorizontalAlignment', 'right');
            l6.Layout.Row = 7; l6.Layout.Column = 1;
            app.Edit_I_in = uieditfield(sl, 'numeric', 'Value', 4);
            app.Edit_I_in.Layout.Row = 7; app.Edit_I_in.Layout.Column = 2;

            l7 = uilabel(sl, 'Text', 'I_out [mm]:', 'HorizontalAlignment', 'right');
            l7.Layout.Row = 8; l7.Layout.Column = 1;
            app.Edit_I_out = uieditfield(sl, 'numeric', 'Value', 0.5);
            app.Edit_I_out.Layout.Row = 8; app.Edit_I_out.Layout.Column = 2;

            l_cr = uilabel(sl, 'Text', 'Raggio Coil [mm]:', 'HorizontalAlignment', 'right');
            l_cr.Layout.Row = 11; l_cr.Layout.Column = 1;
            app.Edit_CoilRad = uieditfield(sl, 'numeric', 'Value', 800); % Default 800mm
            app.Edit_CoilRad.Layout.Row = 11; app.Edit_CoilRad.Layout.Column = 2;

            % --- SEZIONE 3: LAMIERA (CARICAMENTO) ---
            l10 = uilabel(sl, 'Text', 'INPUT Sheet', 'FontWeight', 'bold');
            l10.Layout.Row = 12; l10.Layout.Column = [1 2];

            % Tasto Giallo per caricare
            app.Btn_LoadSheet = uibutton(sl, 'Text', 'Load Sheet', ...
                'BackgroundColor', [1 0.8 0.4], 'FontWeight', 'bold', ...
                'ButtonPushedFcn', @(s,e) app.loadSheet());
            app.Btn_LoadSheet.Layout.Row = 13;
            app.Btn_LoadSheet.Layout.Column = [1 2];

            % Label Export Lamiera
            % Label Informativa (Verde)
            app.Lbl_SheetInfo = uilabel(sl, 'Text', 'No sheet loaded.', ...
                'FontSize', 10, 'FontColor', [0.5 0.5 0.5], 'VerticalAlignment', 'top', 'WordWrap', 'on');
            app.Lbl_SheetInfo.Layout.Row = 14;
            app.Lbl_SheetInfo.Layout.Column = [1 3];

            % --- SEZIONE 4: ANALISI E CALCOLO ---
            app.Drop_AxisX = uidropdown(sl, 'Items', app.VarMap(:,1), 'Value', 'Intermesh IN [mm]');
            app.Drop_AxisX.Layout.Row = 16; app.Drop_AxisX.Layout.Column = [1 2];

            app.Edit_MinX = uieditfield(sl, 'numeric', 'Value', 0, 'Visible', 'on');
            app.Edit_MinX.Layout.Row = 16; app.Edit_MinX.Layout.Column = 3;
            app.Edit_MaxX = uieditfield(sl, 'numeric', 'Value', 6, 'Visible', 'on');
            app.Edit_MaxX.Layout.Row = 16; app.Edit_MaxX.Layout.Column = 4;



            app.Drop_AxisY = uidropdown(sl, 'Items', app.VarMap(:,1), 'Value', 'Intermesh OUT [mm]');
            app.Drop_AxisY.Layout.Row = 17; app.Drop_AxisY.Layout.Column = [1 2];

            app.Edit_MinY = uieditfield(sl, 'numeric', 'Value', 0, 'Visible', 'on');
            app.Edit_MinY.Layout.Row = 17; app.Edit_MinY.Layout.Column = 3;
            app.Edit_MaxY = uieditfield(sl, 'numeric', 'Value', 2, 'Visible', 'on');
            app.Edit_MaxY.Layout.Row = 17; app.Edit_MaxY.Layout.Column = 4;

            app.Drop_OptMode = uidropdown(sl, 'Items', {'RES STRESS', 'Curvature'});
            app.Drop_OptMode.Layout.Row = 18; app.Drop_OptMode.Layout.Column = [1 2];

            % Tasto Verde AVVIA
            app.Btn_Run = uibutton(sl, 'Text', 'RUN', ...
                'BackgroundColor', [0 0.6 0], 'FontColor', 'w', 'FontWeight', 'bold', ...
                'Enable', 'off', ...
                'ButtonPushedFcn', @(s,e) app.prepareAnalysis());
            app.Btn_Run.Layout.Row = 18;
            app.Btn_Run.Layout.Column = [3 4];

            % --- 5. VISUALIZZAZIONI AVANZATE ---
            l_det = uilabel(sl, 'Text', 'DETTAGLI', 'FontWeight', 'bold');
            l_det.Layout.Row = 19; % Regola il numero di riga in base alla tua griglia
            l_det.Layout.Column = [1 2];

            % Riga 20: Stress Rulli & Isteresi
            app.Btn_ShowStress = uibutton(sl, 'Text', 'Roll Stress', 'Enable', 'off', 'ButtonPushedFcn', @(s,e) app.openStressWindow());
            app.Btn_ShowStress.Layout.Row = 20; app.Btn_ShowStress.Layout.Column = [1 2];

            app.Btn_ShowHysteresis = uibutton(sl, 'Text', 'Hardening Cycle', 'Enable', 'off', 'ButtonPushedFcn', @(s,e) app.openHysteresisWindow());
            app.Btn_ShowHysteresis.Layout.Row = 21; app.Btn_ShowHysteresis.Layout.Column = [1 2];

            % --- 3. Area Grafici (Layout Avanzato) ---
            % Griglia principale Dashboard: 2 Righe (Sinistra) x 2 Colonne
            app.DashboardGrid = uigridlayout(app.GridLayoutMain, [1, 2]);
            app.DashboardGrid.ColumnWidth = {'1.5x', '1x'};

            % Sottogriglia Sinistra (3 Grafici a cascata)
            LeftGrid = uigridlayout(app.DashboardGrid, [3, 1]);
            LeftGrid.RowHeight = {'1.2x', '1x', '1x'};
            LeftGrid.Padding = [0 0 0 0];

            % 1. Macchina
            app.Ax_Machine = uiaxes(LeftGrid);
            app.Ax_Machine.Title.String = 'Neutral line';

            % 2. Curvatura
            app.Ax_Curvature = uiaxes(LeftGrid);
            app.Ax_Curvature.Title.String = 'Longitudinal curvature';

            % 3. Plasticità
            app.Ax_Plastic = uiaxes(LeftGrid);
            app.Ax_Plastic.Title.String = 'Plasticization %';

            % --- COLONNA DESTRA (Mappe dei parametri macchina) ---
            RightPanel = uigridlayout(app.DashboardGrid, [2, 1]);
            RightPanel.RowHeight = {'1x', '1x'};
            RightPanel.Padding = [0 0 0 0];
            RightPanel.ColumnWidth = {'1x'};
            RightPanel.RowSpacing = 5;

            app.Ax_StressMap = uiaxes(RightPanel);
            app.Ax_StressMap.Layout.Row = 2;
            app.Ax_StressMap.Layout.Column = 1;
            app.Ax_StressMap.ButtonDownFcn = @(s,e) app.onMapClick(s,e);

            app.Ax_CurvMap = uiaxes(RightPanel);
            app.Ax_CurvMap.Layout.Row = 1;
            app.Ax_CurvMap.Layout.Column = 1;
            app.Ax_CurvMap.ButtonDownFcn = @(s,e) app.onMapClick(s,e);

            % Inizializzazione Dati Vuoti
            app.CurrentSheetData = [];

        end
    end
end
