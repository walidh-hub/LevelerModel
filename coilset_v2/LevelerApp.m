classdef LevelerApp < matlab.apps.AppBase
    %LEVELERAPP Interfaccia del modello longitudinale e dell'ottimizzazione.
    % Il calcolo vive in Leveler_Kernel / optimizeIntermesh. Questa classe
    % raccoglie gli input e disegna i risultati, senza leggi di materiale.

    properties (Access = public)
        UIFigure
        GridLayoutMain
        LeftSidebar
        DashboardGrid
        Edit_N, Edit_P, Edit_R
        Edit_I_in, Edit_I_out
        Drop_AxisX, Edit_MinX, Edit_MaxX
        Drop_AxisY, Edit_MinY, Edit_MaxY
        Btn_Run, Btn_Simulate, Btn_LoadSheet, Btn_Pareto
        Check_ShowParetoMarkers
        Btn_ShowStress, Btn_ShowHysteresis
        Lbl_SheetInfo, Lbl_Result
        Ax_Machine, Ax_Curvature, Ax_Plastic, Ax_StressMap, Ax_CurvMap
        CurrentSheetData = []
        GridResults = []
        CurrentDetailData = []
        ParetoWindow = []
    end

    properties (Access = private)
        IsRunning = false
        DetailWindows = gobjects(0)
        StressWindow = gobjects(0)
        HysteresisWindow = gobjects(0)
        HysteresisAxes = gobjects(0)
        HysteresisLabel = gobjects(0)
        HysteresisSlider = gobjects(0)
        SessionMenu
    end

    methods (Access = public)
        function app = LevelerApp(visibility)
            % visibility='off' serve per le verifiche automatiche dell'UI.
            if nargin < 1, visibility = 'on'; end
            app.createComponents(visibility);
        end

        function setSheet(app, sheet)
            % Normalizzare prima di cambiare stato preserva la sessione
            % corrente se il file in ingresso contiene dati non supportati.
            assert(~app.IsRunning,'Leveler:Busy','Attendere o annullare il calcolo corrente.');
            sheet = normalizeSheet(sheet);
            app.requireFreeSheet(sheet);
            app.invalidateResults();
            app.CurrentSheetData = sheet;
            app.Lbl_SheetInfo.Text = formatSheetSummary(sheet);
            app.Lbl_SheetInfo.FontColor = [0 0.4 0];
            app.Btn_Run.Enable = 'on';
            app.Btn_Simulate.Enable = 'on';
        end

        function result = runOptimization(app, options)
            % API utilizzabile anche da uno script, oltre al pulsante RUN.
            if nargin < 2, options = struct(); end
            assert(~app.IsRunning, 'Leveler:Busy', 'Un calcolo e gia in corso.');
            base = app.readParameters();
            bounds = [app.Edit_MinX.Value app.Edit_MaxX.Value; ...
                      app.Edit_MinY.Value app.Edit_MaxY.Value];
            app.closePareto();
            app.IsRunning = true;
            app.setControlsEnabled(false);
            restore = onCleanup(@() app.finishCalculation());
            progress = [];
            if ~isfield(options, 'ProgressFcn')
                progress = uiprogressdlg(app.UIFigure, 'Title', 'Intermesh optimization', ...
                    'Message', 'Building objective maps...', 'Cancelable', 'on');
                options.ProgressFcn = @reportProgress;
            end
            closeProgress = onCleanup(@() app.closeProgress(progress));
            result = optimizeIntermesh(base, bounds, options);
            app.invalidateResults();
            app.GridResults = result;
            if ~isempty(result.ParetoIndices)
                % Mostriamo inizialmente l'estremo di tensione minima.
                % La scelta del compromesso resta all'utente nel Pareto.
                indices = result.ParetoIndices;
                [~, first] = min(result.Objectives(indices, 1));
                selected = result.Points(indices(first), :);
                app.selectIntermesh(selected(1), selected(2));
                app.Btn_Pareto.Enable = 'on';
            else
                app.drawObjectiveMaps([]);
                app.Lbl_Result.Text = 'No feasible point found in the evaluated set.';
            end
            if result.Cancelled
                app.Lbl_Result.Text = sprintf('Cancelled: %d evaluated points. Partial results shown.', ...
                    result.EvaluationCount);
            end
            clear closeProgress restore;

            function keepGoing = reportProgress(state)
                keepGoing = isvalid(app) && isgraphics(app.UIFigure);
                if ~keepGoing, return; end
                progress.Value = min(1, state.EvaluationCount / max(1, state.MaxEvaluations));
                progress.Message = sprintf('%s: %d / %d evaluations; %d Pareto points', ...
                    state.Phase, state.EvaluationCount, state.MaxEvaluations, state.ParetoCount);
                if strcmp(state.Phase,'gradient') && isfield(state,'GradientRun') && ...
                        isfield(state,'GradientIteration') && state.GradientRun > 0
                    progress.Message = sprintf('%s\nGradient search %d / 3, iteration %d', ...
                        progress.Message,state.GradientRun,state.GradientIteration);
                end
                drawnow;
                keepGoing = ~progress.CancelRequested;
            end
        end

        function selectIntermesh(app, inlet, outlet)
            % I punti del Pareto usano sempre gli input del relativo calcolo.
            if isempty(app.GridResults)
                p = app.readParameters();
            else
                p = app.GridResults.Base;
            end
            p.I_in = inlet;
            p.I_out = outlet;
            [metrics, data] = Leveler_Kernel(p);
            assert(metrics.Converged, 'Leveler:NotConverged', ...
                'Il calcolo del punto selezionato non e convergente.');
            data.p = p;
            data.Curvature = metrics.Curvature;
            data.Metrics = metrics;
            app.CurrentDetailData = data;
            app.Edit_I_in.Value = inlet;
            app.Edit_I_out.Value = outlet;
            app.drawDetailPlots();
            app.refreshDetailWindows();
            if ~isempty(app.GridResults), app.drawObjectiveMaps([inlet outlet]); end
            initial = diagnoseInitialStress(p.Initial_Sigma,p.t,p.W);
            app.Lbl_Result.Text = sprintf(['IN %.4g / OUT %.4g mm\n' ...
                'RMS %.4g -> %.4g MPa\n|curvature| %.4g -> %.4g 1/m'], ...
                inlet, outlet, initial.RMS, metrics.Residual_Stress_RMS, ...
                abs(p.K0)*1000, abs(metrics.Curvature)*1000);
            if ~metrics.Feasible
                app.Lbl_Result.Text = [app.Lbl_Result.Text newline ...
                    'Excluded: ' metrics.FailureReason];
            elseif metrics.No_Contact
                app.Lbl_Result.Text = [app.Lbl_Result.Text newline 'Free pass: initial state preserved.'];
            end
            app.Btn_ShowStress.Enable = 'on';
            app.Btn_ShowHysteresis.Enable = 'on';
            % Le due finestre mostrano sempre lo stesso campione. Il flag
            % false aggiorna il Pareto senza richiamare questa callback.
            if ~isempty(app.ParetoWindow) && isvalid(app.ParetoWindow) && ~isempty(app.GridResults)
                index = find(all(app.GridResults.Points == [inlet outlet],2) & ...
                    app.GridResults.Feasible(:) & all(isfinite(app.GridResults.Objectives),2),1);
                if isempty(index)
                    app.ParetoWindow.clearSelection();
                elseif ~isequal(app.ParetoWindow.SelectedIndex,index)
                    app.ParetoWindow.selectPoint(index,false);
                end
            end
        end

        function openPareto(app)
            if app.IsRunning, return; end
            if isempty(app.GridResults) || isempty(app.GridResults.ParetoIndices), return; end
            app.closePareto();
            % I campi IN/OUT possono contenere modifiche ancora da simulare.
            % La selezione rappresenta il risultato effettivamente mostrato.
            index = [];
            if ~isempty(app.CurrentDetailData)
                selected = [app.CurrentDetailData.p.I_in app.CurrentDetailData.p.I_out];
                index = find(all(app.GridResults.Points == selected,2) & ...
                    app.GridResults.Feasible(:) & all(isfinite(app.GridResults.Objectives),2),1);
            end
            app.ParetoWindow = ParetoExplorer(app.GridResults, ...
                @(inlet,outlet) app.selectIntermesh(inlet,outlet),index);
        end

        function saveSession(app, filename)
            assert(~app.IsRunning,'Leveler:Busy','Attendere o annullare il calcolo corrente.');
            if nargin < 2
                [file, folder] = uiputfile('*.mat', 'Save coilset session');
                if isequal(file, 0), return; end
                filename = fullfile(folder, file);
            end
            % Le versioni precedenti prescrivevano i contatti in base
            % all'intermesh: le loro mappe richiedono un nuovo calcolo.
            Session.Version = 4;
            Session.Sheet = normalizeSheet(app.CurrentSheetData);
            Session.Machine = app.readParameters();
            Session.Bounds = [app.Edit_MinX.Value app.Edit_MaxX.Value; ...
                              app.Edit_MinY.Value app.Edit_MaxY.Value];
            Session.Results = app.GridResults;
            Session.Selected = [app.Edit_I_in.Value app.Edit_I_out.Value];
            Session.HasDetail = ~isempty(app.CurrentDetailData);
            if Session.HasDetail
                Session.Selected = [app.CurrentDetailData.p.I_in app.CurrentDetailData.p.I_out];
            end
            save(filename, 'Session', '-mat');
        end

        function sheet = exportExitSheet(app, filename)
            % Il nuovo passaggio deve partire dallo stato finale completo,
            % non solo dal coilset o da un valore RMS.
            assert(~app.IsRunning,'Leveler:Busy','Attendere la fine del calcolo.');
            assert(~isempty(app.CurrentDetailData),'Leveler:NoExitState', ...
                'Simulare prima un punto per esportare lo stato in uscita.');
            d = app.CurrentDetailData;
            assert(d.Metrics.Feasible,'Leveler:InfeasibleExitState', ...
                'Non esportare come lamiera trattata un punto non ammissibile.');
            sheet = app.CurrentSheetData;
            sheet.Defects.K0_Geo = d.Curvature;
            sheet.Defects.Sig_Long = 0;
            sheet.State.Sigma_Res = d.Sigma_Res;
            sheet.State.Alpha_Final = d.Alpha_Final;
            sheet.State.Eps_Pl_Final = d.Eps_Pl_Final;
            sheet.Initial.ProfileType = 'sampled';
            sheet.Initial.Coefficients = [0 0 0];
            sheet.Initial.Source = 'simulated';
            sheet.Initial.Memory = 'preserved';
            sheet.Initial.Reference = 'free';
            sheet.Initial.Notes = sprintf('Leveler exit: intermesh IN %.6g, OUT %.6g mm.', ...
                d.p.I_in,d.p.I_out);
            sheet = normalizeSheet(sheet);
            if nargin < 2
                [file,folder] = uiputfile('*.sheet','Export free exit state');
                if isequal(file,0), return; end
                filename = fullfile(folder,file);
            end
            Sheet = sheet; % Nome della variabile nel formato .sheet.
            save(filename,'Sheet','-mat');
        end

        function loadSession(app, filename)
            assert(~app.IsRunning,'Leveler:Busy','Attendere o annullare il calcolo corrente.');
            interactive = nargin < 2;
            if interactive
                [file, folder] = uigetfile('*.mat', 'Open coilset session');
                if isequal(file, 0), return; end
                filename = fullfile(folder, file);
            end
            loaded = load(filename, '-mat');
            assert(isfield(loaded,'Session') && isstruct(loaded.Session) && ...
                isscalar(loaded.Session) && isfield(loaded.Session,'Version') && ...
                isscalar(loaded.Session.Version) && any(loaded.Session.Version == [2 3 4]), ...
                'Leveler:SessionVersion', 'Aprire una sessione coilset di versione 2, 3 o 4.');
            s = loaded.Session;
            sheet = normalizeSheet(s.Sheet);
            if strcmp(sheet.Initial.Reference,'legacy-loaded') && interactive
                sheet = app.reviewLegacySheet(sheet);
                if isempty(sheet), return; end
            end
            app.requireFreeSheet(sheet);
            previousModel = s.Version < 4;
            if previousModel
                % Recuperiamo gli input, mai mappe/Pareto calcolati con
                % un'altra fisica. La sessione corrente cambia solo dopo
                % che tutti gli ingressi sono stati controllati.
                s.Results = [];
                s.HasDetail = false;
            end
            validateLevelerParameters(s.Machine);
            validateattributes(s.Bounds, {'numeric'}, {'size',[2 2],'finite','real'});
            assert(all(s.Bounds(:,2)>s.Bounds(:,1)), 'Leveler:Bounds', 'Intervalli non validi.');
            validateattributes(s.Selected, {'numeric'}, {'size',[1 2],'finite','real'});
            if ~isempty(s.Results)
                app.validateSavedResults(s.Results, s.Bounds);
                expected = validateLevelerParameters(sheetToParameters(sheet, s.Machine));
                actualBase = validateLevelerParameters(s.Results.Base);
                fields = {'N','P','R','t','W','E','Sy','H_iso','H_kin','K0','Rm','ModelType', ...
                          'Initial_Sigma','Initial_Alpha','Initial_Eps_Pl','Initial_Kappa'};
                if expected.ModelType == 2
                    fields = [fields, {'K_hol','n_hol'}];
                end
                for k = 1:numel(fields)
                    name = fields{k};
                    assert(isequal(expected.(name), actualBase.(name)), ...
                        'Leveler:SessionMismatch', 'I risultati non corrispondono agli input salvati.');
                end
            end
            hasDetail = ~isempty(s.Results);
            if isfield(s,'HasDetail'), hasDetail = s.HasDetail; end
            if hasDetail
                candidate = sheetToParameters(sheet,s.Machine);
                candidate.I_in = s.Selected(1); candidate.I_out = s.Selected(2);
                metrics = Leveler_Kernel(candidate);
                assert(metrics.Converged,'Leveler:NotConverged', ...
                    'Il punto salvato non converge; la sessione corrente rimane invariata.');
            end
            app.setSheet(sheet);
            app.Edit_N.Value = s.Machine.N;
            app.Edit_P.Value = s.Machine.P;
            app.Edit_R.Value = s.Machine.R;
            app.Edit_MinX.Value = s.Bounds(1,1); app.Edit_MaxX.Value = s.Bounds(1,2);
            app.Edit_MinY.Value = s.Bounds(2,1); app.Edit_MaxY.Value = s.Bounds(2,2);
            app.GridResults = s.Results;
            app.Edit_I_in.Value = s.Selected(1); app.Edit_I_out.Value = s.Selected(2);
            if hasDetail
                app.selectIntermesh(s.Selected(1),s.Selected(2));
            elseif ~isempty(s.Results)
                app.drawObjectiveMaps([]);
            end
            if ~isempty(s.Results) && ~isempty(s.Results.ParetoIndices)
                app.Btn_Pareto.Enable = 'on';
            end
            if previousModel
                app.Lbl_Result.Text = ['Previous session inputs loaded. ' ...
                    'Run again: saved results used the previous roller model.'];
            end
        end

        function delete(app)
            app.closePareto();
            delete(app.DetailWindows(isgraphics(app.DetailWindows)));
            if isgraphics(app.UIFigure), delete(app.UIFigure); end
        end
    end

    methods (Access = private)
        function p = readParameters(app)
            assert(~isempty(app.CurrentSheetData), 'Leveler:MissingSheet', ...
                'Caricare prima un file .sheet.');
            machine = struct('N',app.Edit_N.Value,'P',app.Edit_P.Value, ...
                'R',app.Edit_R.Value,'I_in',app.Edit_I_in.Value,'I_out',app.Edit_I_out.Value);
            p = sheetToParameters(app.CurrentSheetData, machine);
            p = validateLevelerParameters(p);
        end

        function prepareAnalysis(app)
            if app.IsRunning, return; end
            % I parametri usati sono salvati insieme ai risultati: riaprire
            % il dialogo, anche dopo loadSession, ripropone gli stessi valori.
            saved = struct();
            if ~isempty(app.GridResults) && isfield(app.GridResults,'Options')
                saved = app.GridResults.Options;
            end
            d = uifigure('Name','Simulation Settings','Position',[450 220 550 530], ...
                'WindowStyle','modal');
            gl = uigridlayout(d,[10 2]); gl.ColumnWidth = {'1x',130};
            gl.RowHeight = {34,34,34,34,34,34,34,34,'1x',42};
            uilabel(gl,'Text','Grid points per axis:');
            gridSize = setting('GridSize',10);
            gridEdit = uieditfield(gl,'numeric','Value',gridSize(1),'Limits',[2 Inf], ...
                'RoundFractionalValues','on','Tag','GridPoints', ...
                'Tooltip','N valori di IN e N di OUT: N^2 simulazioni iniziali.');
            uilabel(gl,'Text','Pareto refinement rounds:');
            refineEdit = uieditfield(gl,'numeric','Value',setting('RefinementRounds',2), ...
                'Limits',[0 Inf],'RoundFractionalValues','on','Tag','RefinementRounds', ...
                'Tooltip',['Affinamenti della griglia vicino al Pareto, dopo il gradiente. ' ...
                    'Impostare 0 per usare solo griglia e gradiente.']);
            uilabel(gl,'Text','Maximum kernel evaluations:');
            budgetEdit = uieditfield(gl,'numeric','Value',setting('MaxEvaluations',300), ...
                'Limits',[4 Inf],'RoundFractionalValues','on','Tag','MaxEvaluations', ...
                'Tooltip',['Budget totale, comprese griglia, stima delle derivate, ' ...
                    'tentativi del gradiente e affinamento Pareto.']);
            gradientCheck = uicheckbox(gl,'Text','Enable gradient refinement', ...
                'Value',setting('GradientEnabled',false),'Tag','GradientEnabled', ...
                'ValueChangedFcn',@toggleGradient);
            gradientCheck.Layout.Column = [1 2];
            uilabel(gl,'Text','Maximum iterations per gradient search:');
            iterationsEdit = uieditfield(gl,'numeric','Value',setting('GradientMaxIterations',30), ...
                'Limits',[1 Inf],'RoundFractionalValues','on','Tag','GradientMaxIterations', ...
                'Tooltip',['Massimo per ciascuna delle tre ricerche: RMS, curvatura e ' ...
                    'compromesso 50/50. Il budget totale puo interromperle prima.']);
            uilabel(gl,'Text','Minimum normalized improvement:');
            toleranceEdit = uieditfield(gl,'numeric','Value',setting('GradientTolerance',1e-6), ...
                'Limits',[eps Inf],'Tag','GradientTolerance', ...
                'Tooltip',['Soglia di arresto sul miglioramento del costo normalizzato, ' ...
                    'senza unita: un valore piu piccolo richiede piu precisione.']);
            uilabel(gl,'Text','Initial step [% of intermesh range]:');
            initialStepEdit = uieditfield(gl,'numeric','Value',100*setting('GradientInitialStep',0.1), ...
                'Limits',[1e-6 100],'Tag','GradientInitialStep', ...
                'Tooltip',['Ampiezza iniziale del passo rispetto agli intervalli di IN e OUT. ' ...
                    'Se il risultato peggiora, il passo viene ridotto.']);
            uilabel(gl,'Text','Minimum step [% of intermesh range]:');
            stepToleranceEdit = uieditfield(gl,'numeric', ...
                'Value',100*setting('GradientStepTolerance',1e-4), ...
                'Limits',[1e-6 100],'Tag','GradientStepTolerance', ...
                'Tooltip',['La ricerca termina quando il passo diventa troppo piccolo. ' ...
                    '0.01% equivale a 0.0001 dell''intervallo di intermesh.']);
            hint = uilabel(gl,'WordWrap','on','VerticalAlignment','top','Tag','OptimizationHint', ...
                'Text',['Order: grid -> optional gradient -> Pareto refinement. ' ...
                    'Three gradient searches: RMS, curvature, 50/50 compromise. ' ...
                    'All trial simulations share the budget; Pareto rounds use what remains. ' ...
                    '0 Pareto rounds: grid + gradient only.']);
            hint.Layout.Column = [1 2];
            start = uibutton(gl,'Text','START OPTIMIZATION','Tag','StartAnalysis', ...
                'ButtonPushedFcn',@startAnalysis);
            start.Layout.Column = [1 2];
            toggleGradient();

            function value = setting(name,defaultValue)
                if isfield(saved,name), value = saved.(name); else, value = defaultValue; end
            end
            function toggleGradient(~,~)
                if gradientCheck.Value, state = 'on'; else, state = 'off'; end
                for field = [iterationsEdit toleranceEdit initialStepEdit stepToleranceEdit]
                    field.Enable = state;
                end
            end
            function startAnalysis(~,~)
                if budgetEdit.Value < gridEdit.Value^2
                    uialert(d,'The budget must include the full grid (points per axis squared).','Invalid budget');
                    return;
                end
                if gradientCheck.Value && stepToleranceEdit.Value > initialStepEdit.Value
                    uialert(d,'The minimum step must not exceed the initial step.','Invalid gradient settings');
                    return;
                end
                options = struct('GridSize',gridEdit.Value,'RefinementRounds',refineEdit.Value, ...
                    'MaxEvaluations',budgetEdit.Value, ...
                    'GradientEnabled',gradientCheck.Value, ...
                    'GradientMaxIterations',iterationsEdit.Value, ...
                    'GradientTolerance',toleranceEdit.Value, ...
                    'GradientInitialStep',initialStepEdit.Value/100, ...
                    'GradientStepTolerance',stepToleranceEdit.Value/100);
                if isfield(saved,'GradientDifferenceStep')
                    options.GradientDifferenceStep = saved.GradientDifferenceStep;
                end
                delete(d);
                app.runSafely(@() app.runOptimization(options));
            end
        end

        function runSafely(app, action)
            try
                action();
            catch exception
                if isgraphics(app.UIFigure) && strcmp(app.UIFigure.Visible,'on')
                    uialert(app.UIFigure,exception.message,'Calculation error');
                else
                    rethrow(exception);
                end
            end
        end

        function loadSheet(app)
            [file, folder] = uigetfile('*.sheet','Select Sheet File');
            if isequal(file,0), return; end
            loaded = load(fullfile(folder,file),'-mat');
            assert(isfield(loaded,'Sheet'),'Leveler:SheetFile','Il file non contiene Sheet.');
            sheet = normalizeSheet(loaded.Sheet);
            if strcmp(sheet.Initial.Reference,'legacy-loaded')
                sheet = app.reviewLegacySheet(sheet);
                if isempty(sheet), return; end
            end
            app.setSheet(sheet);
        end

        function sheet = reviewLegacySheet(app, sheet)
            % Prepariamo il risultato prima della scelta: la conversione
            % cambia lo stato fisico e non equivale a cambiare etichetta.
            released = releaseSheetState(sheet);
            before = diagnoseInitialStress(sheet.State.Sigma_Res,sheet.Geo.t,sheet.Geo.W);
            after = diagnoseInitialStress(released.State.Sigma_Res,released.Geo.t,released.Geo.W);
            message = sprintf(['This file contains an initial force or bending moment.\n' ...
                'A free release would change:\nK0: %.5g -> %.5g 1/m\n' ...
                'RMS: %.5g -> %.5g MPa\n\n' ...
                'Apply the released state, or open the sheet editor to define a residual profile. ' ...
                'The original file will not be overwritten.'], ...
                sheet.Defects.K0_Geo*1000,released.Defects.K0_Geo*1000,before.RMS,after.RMS);
            choice = uiconfirm(app.UIFigure,message,'Initial state needs review', ...
                'Options',{'Apply free state','Open sheet editor','Cancel'}, ...
                'DefaultOption',2,'CancelOption',3);
            if strcmp(choice,'Apply free state')
                sheet = released;
            elseif strcmp(choice,'Open sheet editor')
                SheetSpecApp(sheet);
                sheet = [];
            else
                sheet = [];
            end
        end

        function requireFreeSheet(~, sheet)
            assert(strcmp(sheet.Initial.Reference,'free'), 'Leveler:InitialStateNeedsReview', ...
                ['La lamiera contiene forza o momento iniziale. Aprirla in SheetSpecApp ' ...
                 'e definire il profilo libero oppure usare esplicitamente releaseSheetState(Sheet).']);
        end

        function invalidateResults(app)
            app.closePareto();
            delete(app.DetailWindows(isgraphics(app.DetailWindows)));
            app.DetailWindows = gobjects(0);
            app.StressWindow = gobjects(0);
            app.HysteresisWindow = gobjects(0);
            app.HysteresisAxes = gobjects(0);
            app.HysteresisLabel = gobjects(0);
            app.HysteresisSlider = gobjects(0);
            app.GridResults = [];
            app.CurrentDetailData = [];
            app.Btn_Pareto.Enable = 'off';
            app.Btn_ShowStress.Enable = 'off';
            app.Btn_ShowHysteresis.Enable = 'off';
            app.Lbl_Result.Text = 'Run a simulation or optimize the intermeshes.';
            axesList = [app.Ax_Machine app.Ax_Curvature app.Ax_Plastic app.Ax_StressMap app.Ax_CurvMap];
            for ax = axesList, cla(ax); colorbar(ax,'off'); end
        end

        function closePareto(app)
            if ~isempty(app.ParetoWindow) && isvalid(app.ParetoWindow)
                delete(app.ParetoWindow);
            end
            app.ParetoWindow = [];
        end

        function setControlsEnabled(app, enabled)
            if enabled, state = 'on'; else, state = 'off'; end
            controls = [app.Edit_N app.Edit_P app.Edit_R app.Edit_I_in app.Edit_I_out ...
                app.Edit_MinX app.Edit_MaxX app.Edit_MinY app.Edit_MaxY];
            for control = controls, control.Enable = state; end
            app.Btn_LoadSheet.Enable = state;
            app.Btn_Run.Enable = state;
            app.Btn_Simulate.Enable = state;
            app.SessionMenu.Enable = state;
            if ~enabled
                app.Btn_Pareto.Enable = 'off';
            elseif ~isempty(app.GridResults) && ~isempty(app.GridResults.ParetoIndices)
                app.Btn_Pareto.Enable = 'on';
            end
        end

        function finishCalculation(app)
            if isvalid(app) && isgraphics(app.UIFigure)
                app.IsRunning = false;
                app.setControlsEnabled(true);
            end
        end

        function closeProgress(~, progress)
            if ~isempty(progress) && isvalid(progress), close(progress); end
        end

        function requestClose(app)
            if app.IsRunning
                uialert(app.UIFigure,'Cancel the optimization before closing the window.','Calculation running');
            else
                delete(app);
            end
        end

        function drawObjectiveMaps(app, selected)
            r = app.GridResults;
            % Solo i nodi gia valutati hanno un motivo di esclusione.
            evaluated = min([numel(r.Fail), numel(r.Status), r.GridEvaluationCount]);
            stressLimit = false(size(r.Fail));
            notConverged = false(size(r.Fail));
            otherFailure = false(size(r.Fail));
            failed = r.Fail(1:evaluated);
            failed = failed(:);
            aboveRm = strcmp(r.Status(1:evaluated),'stress_limit');
            aboveRm = aboveRm(:);
            noConvergence = strcmp(r.Status(1:evaluated),'not_converged');
            noConvergence = noConvergence(:);
            stressLimit(1:evaluated) = failed & aboveRm;
            notConverged(1:evaluated) = failed & noConvergence;
            otherFailure(1:evaluated) = failed & ~aboveRm & ~noConvergence;
            drawMap(app.Ax_StressMap,r.S,'Residual stress RMS [MPa]');
            drawMap(app.Ax_CurvMap,abs(r.C)*1000,'Final |curvature| [1/m]');
            function drawMap(ax, values, label)
                cla(ax); hold(ax,'on'); grid(ax,'on');
                values(r.Fail) = NaN;
                finiteValues = values(isfinite(values));
                if ~isempty(finiteValues)
                    if max(finiteValues)-min(finiteValues) > 1e-12 && nnz(isfinite(values)) >= 4
                        contourf(ax,r.X,r.Y,values,20,'LineStyle','none','HitTest','off');
                    else
                        scatter(ax,r.X(:),r.Y(:),24,values(:),'filled','HitTest','off');
                    end
                    colorbar(ax); colormap(ax,'parula');
                end
                plot(ax,r.X(:),r.Y(:),'k.','MarkerSize',4,'HitTest','off');
                if any(stressLimit(:))
                    plot(ax,r.X(stressLimit),r.Y(stressLimit),'kx','MarkerSize',7, ...
                        'Tag','OptimizationStressLimit','HitTest','off');
                end
                if any(notConverged(:))
                    plot(ax,r.X(notConverged),r.Y(notConverged),'^', ...
                        'Color',[0.85 0.2 0],'MarkerSize',7,'LineWidth',1.3, ...
                        'Tag','OptimizationNotConverged','HitTest','off');
                end
                if any(otherFailure(:))
                    plot(ax,r.X(otherFailure),r.Y(otherFailure),'o', ...
                        'Color',[0.65 0 0.65],'MarkerSize',7,'LineWidth',1.3, ...
                        'Tag','OptimizationOtherFailure','HitTest','off');
                end
                if ~isempty(r.ParetoIndices)
                    points = r.Points(r.ParetoIndices,:);
                    markerVisibility = 'on';
                    if ~app.Check_ShowParetoMarkers.Value
                        markerVisibility = 'off';
                    end
                    plot(ax,points(:,1),points(:,2),'wo','MarkerEdgeColor',[0 0.4 0], ...
                        'MarkerFaceColor','w','MarkerSize',6,'Visible',markerVisibility, ...
                        'Tag','OptimizationParetoMarkers','HitTest','off');
                end
                if ~isempty(selected)
                    plot(ax,selected(1),selected(2),'rp','MarkerFaceColor','r', ...
                        'MarkerSize',13,'Tag','OptimizationSelection','HitTest','off');
                end
                xlabel(ax,'Intermesh IN [mm]'); ylabel(ax,'Intermesh OUT [mm]');
                title(ax,label); hold(ax,'off');
                xlim(ax,[min(r.X(:)) max(r.X(:))]); ylim(ax,[min(r.Y(:)) max(r.Y(:))]);
                ax.ButtonDownFcn = @(~,event) app.onMapClick(event);
            end
        end

        function toggleParetoMarkers(app)
            markerVisibility = 'on';
            if ~app.Check_ShowParetoMarkers.Value
                markerVisibility = 'off';
            end
            for ax = [app.Ax_StressMap app.Ax_CurvMap]
                markers = findall(ax,'Tag','OptimizationParetoMarkers');
                if ~isempty(markers)
                    set(markers,'Visible',markerVisibility);
                end
            end
        end

        function onMapClick(app, event)
            if isempty(app.GridResults) || app.IsRunning, return; end
            % Selezione del campione ammissibile piu vicino, mai interpolato.
            r = app.GridResults;
            candidates = find(r.Feasible);
            if isempty(candidates), return; end
            span = [max(r.X(:))-min(r.X(:)) max(r.Y(:))-min(r.Y(:))];
            distance = sum(((r.Points(candidates,:)-event.IntersectionPoint(1:2))./span).^2,2);
            [~,nearest] = min(distance);
            point = r.Points(candidates(nearest),:);
            app.runSafely(@() app.selectIntermesh(point(1),point(2)));
        end

        function drawDetailPlots(app)
            d = app.CurrentDetailData; p = d.p;
            ax = app.Ax_Machine;
            cla(ax); hold(ax,'on'); grid(ax,'on'); axis(ax,'equal');
            % Le deformate sono gia integrate nel kernel: nessun secondo
            % calcolo geometrico nell'interfaccia.
            x = vertcat(d.Segments.x_global);
            y = vertcat(d.Segments.Deflection);
            fill(ax,[x;flipud(x)],[y+p.t/2;flipud(y-p.t/2)], ...
                [0.4 0.7 1],'EdgeColor','b','FaceAlpha',0.8);
            angle = linspace(0,2*pi,80);
            for k = 1:p.N
                fill(ax,d.Machine.Xc(k)+p.R*cos(angle),d.Machine.Yc(k)+p.R*sin(angle), ...
                    [0.85 0.85 0.85],'EdgeColor','k');
                if d.Machine.Active(k)
                    contactX = d.Machine.Contact_X(k);
                    contactY = d.Machine.Contact_Y(k);
                    plot(ax,contactX,contactY,'ro','MarkerFaceColor','r','Tag','RollContact');
                    text(ax,contactX,contactY+(-1)^(k+1)*p.R/2, ...
                        sprintf('%.4f rad',atan(d.Machine.Contact_Slope(k))), ...
                        'HorizontalAlignment','center','Color','r','FontSize',8);
                end
            end
            if ~d.Metrics.Contact_Feasible
                title(ax,'Roll contact geometry not admissible');
            elseif d.Metrics.No_Contact
                title(ax,'Free sheet path - clearance verified');
            else
                title(ax,'Machine geometry and roll contacts');
            end
            xlabel(ax,'Length [mm]'); ylabel(ax,'Height [mm]');
            xlim(ax,[min(x)-p.P max(x)+p.P]);
            ylim(ax,[min([y-p.t/2;d.Machine.Yc-1.1*p.R]) ...
                max([y+p.t/2;d.Machine.Yc+1.1*p.R])]);
            hold(ax,'off');

            ax = app.Ax_Curvature;
            cla(ax); hold(ax,'on'); grid(ax,'on');
            area(ax,d.x,d.Kappa*1000,'FaceColor','c','FaceAlpha',0.2,'EdgeColor','none');
            plot(ax,d.x,d.Kappa*1000,'b-','LineWidth',1.5);
            yline(ax,0,'k-');
            yline(ax,d.Curvature*1000,'r--',sprintf('Final %.4g 1/m',d.Curvature*1000));
            title(ax,'Longitudinal curvature'); ylabel(ax,'Curvature [1/m]'); xlabel(ax,'Position [mm]');
            xlim(ax,[min(d.x) max(d.x)]); hold(ax,'off');

            ax = app.Ax_Plastic;
            cla(ax); hold(ax,'on'); grid(ax,'on');
            area(ax,d.x,d.Plastic_Profile,'FaceColor',[1 0.5 0.2],'FaceAlpha',0.4);
            yline(ax,80,'g--','Reference 80%');
            title(ax,'Plastic penetration'); ylabel(ax,'Yielded layers [%]'); xlabel(ax,'Position [mm]');
            ylim(ax,[0 100]); xlim(ax,[min(d.x) max(d.x)]); hold(ax,'off');
        end

        function openStressWindow(app)
            if isempty(app.CurrentDetailData), return; end
            if isempty(app.StressWindow) || ~isgraphics(app.StressWindow)
                app.StressWindow = uifigure('Name','Stress Analysis by Roller', ...
                    'Position',[100 100 1100 650]);
                app.DetailWindows(end+1) = app.StressWindow;
            end
            app.refreshStressWindow();
        end

        function refreshDetailWindows(app)
            if ~isempty(app.StressWindow) && isgraphics(app.StressWindow)
                app.refreshStressWindow();
            end
            if ~isempty(app.HysteresisWindow) && isgraphics(app.HysteresisWindow)
                app.refreshHysteresisWindow();
            end
        end

        function refreshStressWindow(app)
            d = app.CurrentDetailData;
            % Conserviamo la finestra; ricreiamo solo i grafici per gestire
            % anche un diverso numero di rulli o uno spessore differente.
            delete(app.StressWindow.Children);
            layout = tiledlayout(app.StressWindow,'flow', ...
                'Padding','compact','TileSpacing','compact');
            % Il kernel campiona tutti e tre i dati del rullo nello stesso
            % punto: contatto effettivo, oppure centro se non e' attivo.
            loadedStress = d.Roll_Loaded_Stress;
            limit = max(10,1.1*max(abs([loadedStress(:);d.Roll_Residuals(:);d.Sigma_Res(:)])));
            for k = 1:d.p.N
                ax = nexttile(layout); hold(ax,'on'); grid(ax,'on');
                plot(ax,loadedStress(:,k),d.z,'--','Color',[0.5 0.5 0.5]);
                plot(ax,d.Roll_Residuals(:,k),d.z,'b.-');
                yielded = d.Yield_Rolls(:,k)>0;
                plot(ax,loadedStress(yielded,k),d.z(yielded),'r.');
                xline(ax,0,'k-'); xlim(ax,[-limit limit]);
                title(ax,sprintf('Roller %d',k)); xlabel(ax,'Stress [MPa]'); ylabel(ax,'z [mm]');
            end
            ax = nexttile(layout); ax.Tag = 'ExitResidualStress';
            plot(ax,d.Sigma_Res,d.z,'b.-','Tag','ExitResidualStressProfile');
            grid(ax,'on'); xlim(ax,[-limit limit]);
            title(ax,'Exit - residual stress'); xlabel(ax,'Stress [MPa]'); ylabel(ax,'z [mm]');
        end

        function openHysteresisWindow(app)
            if isempty(app.CurrentDetailData), return; end
            if isempty(app.HysteresisWindow) || ~isgraphics(app.HysteresisWindow)
                d = app.CurrentDetailData;
                app.HysteresisWindow = uifigure('Name','Interactive Hysteresis Cycle', ...
                    'Position',[150 150 850 600]);
                app.DetailWindows(end+1) = app.HysteresisWindow;
                gl = uigridlayout(app.HysteresisWindow,[3 1]);
                gl.RowHeight = {'1x',24,60};
                app.HysteresisAxes = uiaxes(gl);
                app.HysteresisLabel = uilabel(gl, ...
                    'Text','Fiber position through thickness [mm]');
                app.HysteresisSlider = uislider(gl, ...
                    'Limits',[-d.p.t/2 d.p.t/2],'Value',d.p.t/2, ...
                    'ValueChangedFcn',@(~,~) app.drawHysteresisFiber());
            end
            app.refreshHysteresisWindow();
        end

        function refreshHysteresisWindow(app)
            halfThickness = app.CurrentDetailData.p.t/2;
            slider = app.HysteresisSlider;
            % Il valore scelto resta fisso finche' rientra nel nuovo spessore.
            slider.Value = min(max(slider.Value,-halfThickness),halfThickness);
            slider.Limits = [-halfThickness halfThickness];
            app.drawHysteresisFiber();
        end

        function drawHysteresisFiber(app)
            d = app.CurrentDetailData;
            ax = app.HysteresisAxes;
            [~,index] = min(abs(d.z-app.HysteresisSlider.Value));
            z = d.z(index);
            strain = d.Axial_Strain_History-z*(d.Kappa-d.Initial_Kappa);
            stress = d.Stress_History(:,index);
            cla(ax); hold(ax,'on'); grid(ax,'on');
            plot(ax,strain,stress,'b-','LineWidth',1.5);
            for k = 1:d.p.N
                [~,peak] = min(abs(d.x-d.Machine.Xc(k)));
                plot(ax,strain(peak),stress(peak),'ro','MarkerFaceColor','r');
                text(ax,strain(peak),stress(peak),sprintf(' R%d',k));
            end
            title(ax,sprintf('Fiber history at z = %.3g mm',z));
            xlabel(ax,'Strain increment from input state [-]'); ylabel(ax,'Stress [MPa]');
            app.HysteresisLabel.Text = sprintf('Fiber position: %.4g mm',z);
            hold(ax,'off');
        end

        function validateSavedResults(~, r, bounds)
            fields = {'X','Y','S','C','Fail','Base','Points','Objectives','Feasible','ParetoIndices'};
            assert(isstruct(r) && all(isfield(r,fields)), 'Leveler:SessionResults','Risultati incompleti.');
            validateLevelerParameters(r.Base);
            assert(isequal(size(r.X),size(r.Y),size(r.S),size(r.C),size(r.Fail)), ...
                'Leveler:SessionResults','Dimensioni delle mappe incoerenti.');
            validateattributes(r.Points,{'numeric'},{'2d','ncols',2,'finite','real'});
            validateattributes(r.Objectives,{'numeric'},{'size',size(r.Points),'real'});
            assert(numel(r.Feasible)==size(r.Points,1), 'Leveler:SessionResults','Maschera non valida.');
            assert(all(r.Points>=bounds(:,1)' & r.Points<=bounds(:,2)','all'), ...
                'Leveler:SessionResults','Punti fuori dagli intervalli.');
            valid = r.Feasible(:);
            assert(all(isfinite(r.Objectives(valid,:)) & r.Objectives(valid,:)>=0,'all'), ...
                'Leveler:SessionResults','Obiettivi non validi.');
            assert(isequal(sort(r.ParetoIndices(:)),find(paretoMask(r.Objectives,valid))), ...
                'Leveler:SessionResults','Frontiera di Pareto incoerente.');
        end

        function createComponents(app, visibility)
            app.UIFigure = uifigure('Name','Leveler Pro - Coilset v2','Position',[50 50 1450 850], ...
                'Visible',visibility,'CloseRequestFcn',@(~,~) app.requestClose());
            menu = uimenu(app.UIFigure,'Text','Session');
            app.SessionMenu = menu;
            uimenu(menu,'Text','Save...','MenuSelectedFcn',@(~,~) app.runSafely(@() app.saveSession()));
            uimenu(menu,'Text','Open...','MenuSelectedFcn',@(~,~) app.runSafely(@() app.loadSession()));
            uimenu(menu,'Text','Export exit sheet...', ...
                'MenuSelectedFcn',@(~,~) app.runSafely(@() app.exportExitSheet()));
            app.GridLayoutMain = uigridlayout(app.UIFigure,[1 2]);
            app.GridLayoutMain.ColumnWidth = {310,'1x'};
            app.LeftSidebar = uipanel(app.GridLayoutMain,'Title','Machine Controls');
            sl = uigridlayout(app.LeftSidebar,[23 4]);
            sl.ColumnWidth = {'1x','1x',48,48};
            sl.RowHeight = [repmat({24},1,9),{118},repmat({27},1,9),{20,20,100,'1x'}];
            sl.RowSpacing = 4; sl.Scrollable = 'on';
            labelAt('MACHINE',1,[1 4],true);
            app.Edit_N = numberAt('Rollers N:',2,11,[3 Inf]);
            app.Edit_N.RoundFractionalValues = 'on';
            app.Edit_P = numberAt('Pitch P [mm]:',3,90,[eps Inf]);
            app.Edit_R = numberAt('Radius R [mm]:',4,80,[eps Inf]);
            for control = [app.Edit_N app.Edit_P app.Edit_R]
                control.ValueChangedFcn = @(~,~) app.invalidateResults();
            end
            labelAt('PROCESS',5,[1 4],true);
            app.Edit_I_in = numberAt('I_in [mm]:',6,4,[-Inf Inf]);
            app.Edit_I_out = numberAt('I_out [mm]:',7,0.5,[-Inf Inf]);
            app.Btn_Simulate = buttonAt('SIMULATE POINT',8,[1 4], ...
                @() app.runSafely(@() app.selectIntermesh(app.Edit_I_in.Value,app.Edit_I_out.Value)));
            app.Btn_Simulate.Enable = 'off';
            app.Btn_LoadSheet = buttonAt('Load Sheet',9,[1 4],@() app.runSafely(@() app.loadSheet()));
            app.Btn_LoadSheet.BackgroundColor = [1 0.8 0.4];
            app.Lbl_SheetInfo = labelAt('No sheet loaded.',10,[1 4],false);
            app.Lbl_SheetInfo.WordWrap = 'on'; app.Lbl_SheetInfo.FontSize = 10;
            app.Lbl_SheetInfo.VerticalAlignment = 'top';
            labelAt('OPTIMIZATION',11,[1 2],true);
            labelAt('Min',11,3,false); labelAt('Max',11,4,false);
            app.Drop_AxisX = uidropdown(sl,'Items',{'Intermesh IN [mm]'});
            app.Drop_AxisX.Layout.Row = 12; app.Drop_AxisX.Layout.Column = [1 2];
            app.Drop_AxisY = uidropdown(sl,'Items',{'Intermesh OUT [mm]'});
            app.Drop_AxisY.Layout.Row = 13; app.Drop_AxisY.Layout.Column = [1 2];
            app.Edit_MinX = boundAt(12,3,0); app.Edit_MaxX = boundAt(12,4,6);
            app.Edit_MinY = boundAt(13,3,0); app.Edit_MaxY = boundAt(13,4,2);
            app.Btn_Run = buttonAt('RUN OPTIMIZATION',14,[1 4],@() app.prepareAnalysis());
            app.Btn_Run.BackgroundColor = [0 0.6 0]; app.Btn_Run.FontColor = 'w';
            app.Btn_Run.Enable = 'off';
            app.Btn_Pareto = buttonAt('OPEN PARETO FRONT',15,[1 4],@() app.openPareto());
            app.Btn_Pareto.Enable = 'off';
            app.Check_ShowParetoMarkers = uicheckbox(sl, ...
                'Text','Show Pareto circles on maps','Value',true, ...
                'ValueChangedFcn',@(~,~) app.toggleParetoMarkers());
            app.Check_ShowParetoMarkers.Layout.Row = 16;
            app.Check_ShowParetoMarkers.Layout.Column = [1 4];
            labelAt('DETAILS',17,[1 4],true);
            app.Btn_ShowStress = buttonAt('Roll Stress',18,[1 4],@() app.openStressWindow());
            app.Btn_ShowHysteresis = buttonAt('Hardening Cycle',19,[1 4],@() app.openHysteresisWindow());
            app.Btn_ShowStress.Enable = 'off'; app.Btn_ShowHysteresis.Enable = 'off';
            labelAt('X: above Rm.  ^: not converged.',20,[1 4],false);
            labelAt('O: other failure. Green circles: Pareto.',21,[1 4],false);
            app.Lbl_Result = labelAt('Run a simulation or optimize the intermeshes.',22,[1 4],false);
            app.Lbl_Result.WordWrap = 'on'; app.Lbl_Result.FontSize = 10;

            app.DashboardGrid = uigridlayout(app.GridLayoutMain,[1 2]);
            app.DashboardGrid.ColumnWidth = {'1.5x','1x'};
            left = uigridlayout(app.DashboardGrid,[3 1]); left.RowHeight = {'1.2x','1x','1x'};
            app.Ax_Machine = uiaxes(left); title(app.Ax_Machine,'Machine geometry and elastic line');
            app.Ax_Curvature = uiaxes(left); title(app.Ax_Curvature,'Longitudinal curvature');
            app.Ax_Plastic = uiaxes(left); title(app.Ax_Plastic,'Plastic penetration');
            right = uigridlayout(app.DashboardGrid,[2 1]);
            app.Ax_CurvMap = uiaxes(right); title(app.Ax_CurvMap,'Final |curvature| [1/m]');
            app.Ax_StressMap = uiaxes(right); title(app.Ax_StressMap,'Residual stress RMS [MPa]');

            function label = labelAt(text,row,column,bold)
                label = uilabel(sl,'Text',text,'FontSize',11);
                label.Layout.Row = row; label.Layout.Column = column;
                if bold, label.FontWeight = 'bold'; end
            end
            function edit = numberAt(text,row,value,limits)
                labelAt(text,row,[1 2],false);
                edit = uieditfield(sl,'numeric','Value',value,'Limits',limits);
                edit.Layout.Row = row; edit.Layout.Column = [3 4];
            end
            function edit = boundAt(row,column,value)
                edit = uieditfield(sl,'numeric','Value',value, ...
                    'ValueChangedFcn',@(~,~) app.invalidateResults());
                edit.Layout.Row = row; edit.Layout.Column = column;
            end
            function button = buttonAt(text,row,column,callback)
                button = uibutton(sl,'Text',text,'ButtonPushedFcn',@(~,~) callback());
                button.Layout.Row = row; button.Layout.Column = column;
            end
        end
    end
end
