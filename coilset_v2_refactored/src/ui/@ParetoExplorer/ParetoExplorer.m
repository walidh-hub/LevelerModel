classdef ParetoExplorer < handle
    %PARETOEXPLORER Selezione di soluzioni effettivamente simulate.
    % explorer = ParetoExplorer(result, @(in,out) callback(in,out))
    % I limiti sono soglie massime sugli obiettivi, inclusive. Le aree grigie
    % indicano i punti esclusi dai vincoli, ancora ispezionabili in macchina.
    % Ogni selezione corrisponde a una riga di Points e aggiorna il callback;
    % non viene interpolata alcuna soluzione fra i punti.
    % updateResult pubblica nuovi campioni nella stessa finestra, senza
    % richiamare il calcolo o applicare automaticamente una selezione.
    % Un terzo argomento initialIndex allinea una vista macchina esistente
    % senza notificarla; [] indica che il suo punto non e' nel campione.

    properties
        UIFigure
        Axes
        LimitStress
        LimitCurvature
        MaxStress
        MaxCurvature
        ApplyButton
        DetailLabel
        SummaryLabel
        PointSelector
        Result
        SelectedIndex = []
    end

    properties (Access = private)
        ApplyFcn
        Eligible
        PlotLimits
        PlotObjects = struct()
        LastPlotState = struct()
        SelectorIndices = zeros(0, 1)
        SelectorPoints = zeros(0, 2)
        SelectorState = -1
        IsApplying = false
        UnselectedText = 'Nessun punto ammissibile disponibile. Ampliare il dominio o verificare i parametri.'
    end

    % MANUTENZIONE: proprieta, eventi e ciclo di vita sono definiti qui.
    % Ogni altro metodo e nel file omonimo di questa cartella @ParetoExplorer.
    % README.md contiene la mappa per responsabilita.

    methods
        % Ciclo di vita della finestra
        function app = ParetoExplorer(result, applyFcn, initialIndex)
            if nargin < 2, applyFcn = []; end
            if ~isempty(applyFcn) && ~isa(applyFcn, 'function_handle')
                error('Leveler:InvalidCallback', 'La selezione deve usare una funzione callback.');
            end
            app.Result = result;
            if nargin >= 3 && ~isempty(initialIndex)
                app.validateSelection(initialIndex);
            end
            app.ApplyFcn = applyFcn;
            app.Eligible = false(size(result.Feasible));
            finiteFeasible = result.Feasible(:) & all(isfinite(result.Objectives), 2);
            maxima = app.updatePlotRanges();
            if isempty(result.Points)
                app.UnselectedText = app.waitingText();
            end

            app.UIFigure = uifigure('Name', 'Pareto - intermesh ingresso e uscita', ...
                'Position', [150 60 1160 760], 'Tag', 'ParetoExplorer', ...
                'CloseRequestFcn', @(~,~) delete(app));
            layout = uigridlayout(app.UIFigure, [2 2]);
            layout.RowHeight = {'1x', 52};
            layout.ColumnWidth = {'1x', 330};
            layout.Padding = [16 16 16 16];
            layout.ColumnSpacing = 18;

            app.Axes = uiaxes(layout, 'Tag', 'ParetoAxes');
            app.Axes.Layout.Row = 1;
            app.Axes.Layout.Column = 1;
            app.Axes.ButtonDownFcn = @(~,event) app.selectFromPlot(event);
            panel = uipanel(layout, 'Title', 'Vincoli e soluzione selezionata');
            panel.Layout.Row = 1;
            panel.Layout.Column = 2;
            side = uigridlayout(panel, [11 1]);
            side.RowHeight = {24, 28, 24, 28, 38, 26, 28, '1x', 36, 38, 24};
            side.Padding = [14 12 14 12];

            app.LimitStress = uicheckbox(side, 'Text', 'Limite tensione residua RMS [MPa]', ...
                'ValueChangedFcn', @(~,~) app.updateLimits(), 'Tag', 'LimitStress');
            app.LimitStress.Layout.Row = 1;
            app.MaxStress = uieditfield(side, 'numeric', 'Limits', [0 Inf], ...
                'Value', maxima(1), 'Enable', 'off', ...
                'ValueChangedFcn', @(~,~) app.updateLimits(), 'Tag', 'MaxStress');
            app.MaxStress.Layout.Row = 2;
            app.LimitCurvature = uicheckbox(side, 'Text', 'Limite |curvatura finale| [1/m]', ...
                'ValueChangedFcn', @(~,~) app.updateLimits(), 'Tag', 'LimitCurvature');
            app.LimitCurvature.Layout.Row = 3;
            app.MaxCurvature = uieditfield(side, 'numeric', 'Limits', [0 Inf], ...
                'Value', maxima(2), 'Enable', 'off', ...
                'ValueChangedFcn', @(~,~) app.updateLimits(), 'Tag', 'MaxCurvature');
            app.MaxCurvature.Layout.Row = 4;
            hint = uilabel(side, 'Text', ...
                'La zona grigia supera i limiti. Tutti i punti restano ispezionabili.', ...
                'WordWrap', 'on', 'FontColor', [0.35 0.35 0.35]);
            hint.Layout.Row = 5;
            heading = uilabel(side, 'Text', 'Scegli nel grafico o nell''elenco', ...
                'FontWeight', 'bold');
            heading.Layout.Row = 6;
            app.PointSelector = uidropdown(side, 'Items', {'In attesa dati'}, ...
                'ItemsData', 0, 'Value', 0, ...
                'ValueChangedFcn', @(source,~) app.onPointSelected(source.Value), ...
                'Enable', 'off', 'Tag', 'ParetoPointSelector');
            app.PointSelector.Layout.Row = 7;
            app.DetailLabel = uilabel(side, 'Text', '', ...
                'VerticalAlignment', 'top', 'WordWrap', 'on', 'Tag', 'ParetoDetails');
            app.DetailLabel.Layout.Row = 8;
            app.ApplyButton = uibutton(side, 'Text', 'Aggiorna vista macchina', ...
                'ButtonPushedFcn', @(~,~) app.applySelection(), ...
                'Tag', 'ApplyIntermesh', 'Enable', 'off');
            app.ApplyButton.Layout.Row = 9;
            app.SummaryLabel = uilabel(side, 'Text', '', 'WordWrap', 'on');
            app.SummaryLabel.Layout.Row = 10;
            units = uilabel(side, 'Text', 'Intermesh in mm; tensione in MPa.', ...
                'FontColor', [0.4 0.4 0.4]);
            units.Layout.Row = 11;
            footer = uilabel(layout, 'Text', ...
                ['Frontiera di Pareto approssimata sui punti valutati. ' ...
                 'Le linee collegano i campioni e non rappresentano nuove simulazioni.'], ...
                'WordWrap', 'on', 'FontColor', [0.3 0.3 0.3]);
            footer.Layout.Row = 2;
            footer.Layout.Column = [1 2];
            app.refreshPointSelector();

            if nargin >= 3
                if isempty(initialIndex)
                    app.clearSelection();
                else
                    app.selectPoint(initialIndex, false);
                end
            else
                front = result.ParetoIndices(:);
                front = front(ismember(front, find(finiteFeasible)));
                if ~isempty(front)
                    app.SelectedIndex = front(1);
                elseif any(finiteFeasible)
                    app.SelectedIndex = find(finiteFeasible, 1);
                end
                app.applySelection();
            end
        end

        function delete(app)
            if ~isempty(app.UIFigure) && isgraphics(app.UIFigure)
                app.UIFigure.CloseRequestFcn = [];
                delete(app.UIFigure);
            end
        end

        % Dati e selezione pubblica
        updateResult(app, result, resetSelection)
        updateLimits(app)
        selectPoint(app, index, notify)
        clearSelection(app, message)

    end

    methods (Access = private)
        % Elenco e selezione dei campioni
        refreshPointSelector(app)
        [items, indices] = pointItems(app, indices)
        validateSelection(app, index)
        onPointSelected(app, index)
        selectFromPlot(app, event)

        % Disegno della frontiera
        maxima = updatePlotRanges(app)
        drawPlot(app)
        createPlotObjects(app)

        % Dettagli e applicazione
        updateDetails(app)
        applySelection(app)
        finishApply(app)

    end

    methods (Static, Access = private)
        % Utilita grafiche statiche
        setPlotVisibility(object, visible, tag)
        setEnabled(control, enabled)
        setLabelText(label, value)
        value = waitingText()
        value = onOff(enabled)

    end
end
