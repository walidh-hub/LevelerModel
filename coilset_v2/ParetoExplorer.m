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

    methods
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

        function updateResult(app, result, resetSelection)
            % Pubblicazione incrementale: i limiti restano quelli scelti
            % dall'utente. Una riga puo' cambiare indice dopo un riordino,
            % quindi si conserva il campione mediante le sue coordinate.
            % resetSelection segnala esplicitamente un nuovo run; una
            % pubblicazione vuota cancella comunque il vecchio campione.
            if nargin < 3, resetSelection = false; end
            validateattributes(resetSelection, {'logical'}, {'scalar'});
            point = [];
            if ~resetSelection && ~isempty(app.SelectedIndex) && ...
                    app.SelectedIndex <= size(app.Result.Points, 1)
                point = app.Result.Points(app.SelectedIndex, :);
            end
            app.Result = result;
            app.SelectedIndex = [];
            app.Eligible = false(size(result.Feasible));
            if isempty(result.Points)
                app.UnselectedText = app.waitingText();
            elseif ~isempty(point)
                tolerance = 1e-12 * max(1, max(abs(point)));
                match = all(abs(result.Points - point) <= tolerance, 2) & ...
                    result.Feasible(:) & all(isfinite(result.Objectives), 2);
                app.SelectedIndex = find(match, 1);
                if isempty(app.SelectedIndex)
                    app.UnselectedText = 'Il campione selezionato non e'' piu'' disponibile. Scegliere un nuovo punto.';
                end
            else
                app.UnselectedText = 'Nessun campione selezionato. Scegliere un punto da ispezionare.';
            end
            app.updatePlotRanges();
            if ~isgraphics(app.UIFigure), return; end
            app.refreshPointSelector();
            app.updateLimits();
        end

        function updateLimits(app)
            % La frontiera originale resta visibile; i limiti filtrano il
            % campione esistente e non avviano una nuova ottimizzazione.
            if ~isgraphics(app.UIFigure), return; end
            app.setEnabled(app.MaxStress, app.LimitStress.Value);
            app.setEnabled(app.MaxCurvature, app.LimitCurvature.Value);
            app.Eligible = app.Result.Feasible(:) & ...
                all(isfinite(app.Result.Objectives), 2);
            if app.LimitStress.Value
                app.Eligible = app.Eligible & ...
                    app.Result.Objectives(:, 1) <= app.MaxStress.Value;
            end
            if app.LimitCurvature.Value
                app.Eligible = app.Eligible & ...
                    app.Result.Objectives(:, 2) <= app.MaxCurvature.Value;
            end
            app.drawPlot();
            app.updateDetails();
        end

        function selectPoint(app, index, notify)
            % notify=false allinea il Pareto a una selezione fatta altrove,
            % senza rimandare il medesimo evento alla finestra principale.
            if nargin < 3, notify = true; end
            validateattributes(notify, {'logical'}, {'scalar'});
            if notify && app.IsApplying, return; end
            app.validateSelection(index);
            app.SelectedIndex = index;
            if notify
                app.applySelection();
            else
                app.updateLimits();
            end
        end

        function clearSelection(app, message)
            % Non modifica la macchina: nessun campione rappresenta il punto
            % che essa sta mostrando, quindi non esiste una selezione Pareto.
            if nargin < 2
                if isempty(app.Result.Points)
                    message = app.waitingText();
                else
                    message = 'Punto della macchina non presente fra i campioni ammissibili.';
                end
            end
            app.SelectedIndex = [];
            app.UnselectedText = message;
            app.updateLimits();
        end

        function delete(app)
            if ~isempty(app.UIFigure) && isgraphics(app.UIFigure)
                app.UIFigure.CloseRequestFcn = [];
                delete(app.UIFigure);
            end
        end
    end

    methods (Access = private)
        function maxima = updatePlotRanges(app)
            feasible = app.Result.Feasible(:) & ...
                all(isfinite(app.Result.Objectives), 2);
            values = app.Result.Objectives(feasible, :);
            if isempty(values), values = [1 0.01]; end
            maxima = max(values, [], 1);
            span = max(maxima, [1 0.01]);
            app.PlotLimits = [0 span(1) * 1.08; 0 span(2) * 1.08];
        end

        function refreshPointSelector(app)
            % Non riscrivere Items/ItemsData ad ogni refresh: il trasferimento
            % di un elenco lungo alla UI costa piu' del confronto dei dati.
            feasible = app.Result.Feasible(:) & ...
                all(isfinite(app.Result.Objectives), 2);
            indices = find(feasible);
            points = app.Result.Points(indices, :);
            state = double(~isempty(app.Result.Points));
            if ~isempty(indices), state = 2; end
            if app.SelectorState == state && ...
                    isequal(app.SelectorIndices, indices) && ...
                    isequal(app.SelectorPoints, points)
                return;
            end
            previousCount = numel(app.SelectorIndices);
            appendOnly = state == 2 && app.SelectorState == 2 && ...
                numel(indices) >= previousCount && ...
                isequal(indices(1:previousCount), app.SelectorIndices) && ...
                isequal(points(1:previousCount, :), app.SelectorPoints);
            if appendOnly
                items = app.PointSelector.Items;
                for k = previousCount+1:numel(indices)
                    items{end+1} = sprintf('n. %d | IN %.6g, OUT %.6g mm', ...
                        indices(k), points(k, 1), points(k, 2)); %#ok<AGROW>
                end
                itemData = [0; indices];
            else
                [items, itemData] = app.pointItems(indices);
            end
            if ~isequal(app.PointSelector.Items, items)
                app.PointSelector.Items = items;
            end
            if ~isequal(app.PointSelector.ItemsData, itemData(:)')
                app.PointSelector.ItemsData = itemData(:)';
            end
            app.setEnabled(app.PointSelector, ~isempty(indices));
            app.SelectorIndices = indices;
            app.SelectorPoints = points;
            app.SelectorState = state;
        end

        function [items, indices] = pointItems(app, indices)
            % La voce zero non e' mai un campione: evita selezioni fittizie
            % prima della prima valutazione o dopo l'invalidazione dei dati.
            items = cell(1, numel(indices));
            for k = 1:numel(indices)
                point = app.Result.Points(indices(k), :);
                items{k} = sprintf('n. %d | IN %.6g, OUT %.6g mm', ...
                    indices(k), point(1), point(2));
            end
            if isempty(indices)
                if isempty(app.Result.Points)
                    items = {'In attesa dati'};
                else
                    items = {'Nessun punto ammissibile'};
                end
                indices = 0;
            else
                items = [{'Nessun campione selezionato'}, items];
                indices = [0; indices(:)];
            end
        end

        function validateSelection(app, index)
            if ~isnumeric(index) || ~isreal(index) || ~isscalar(index) || ~isfinite(index) || ...
                    index ~= fix(index) || index < 1 || ...
                    index > size(app.Result.Points, 1) || ...
                    ~app.Result.Feasible(index) || ...
                    any(~isfinite(app.Result.Objectives(index, :)))
                error('Leveler:InvalidSelection', 'Selezionare un punto simulato e ammissibile.');
            end
        end

        function onPointSelected(app, index)
            if index == 0
                app.clearSelection('Nessun campione selezionato. Scegliere un punto da ispezionare.');
            else
                app.selectPoint(index);
            end
        end

        function drawPlot(app)
            % Scatter, frontiera, legenda e cerchio si creano una sola volta.
            % Cambiare solo XData/YData evita reset assi e layout della legenda
            % per ogni snapshot o selezione della medesima ottimizzazione.
            if ~isfield(app.PlotObjects, 'Inside') || ...
                    ~isgraphics(app.PlotObjects.Inside)
                app.createPlotObjects();
            end
            objects = app.PlotObjects;
            values = app.Result.Objectives;
            allFeasible = app.Result.Feasible(:) & all(isfinite(values), 2);
            excluded = allFeasible & ~app.Eligible;
            front = app.Result.ParetoIndices(:);
            insideValues = values(app.Eligible, :);
            outsideValues = values(excluded, :);
            frontValues = sortrows(values(front, :), [1 2]);
            ranges = app.PlotLimits;
            state = struct('Inside', insideValues, 'Outside', outsideValues, ...
                'Front', frontValues, 'Ranges', ranges, ...
                'StressLimit', app.LimitStress.Value, 'StressMax', app.MaxStress.Value, ...
                'CurvatureLimit', app.LimitCurvature.Value, 'CurvatureMax', app.MaxCurvature.Value);
            previous = app.LastPlotState;
            first = isempty(fieldnames(previous));
            if first || ~isequaln(previous.Inside, insideValues)
                set(objects.Inside, 'XData', insideValues(:, 1), 'YData', insideValues(:, 2));
            end
            if first || ~isequaln(previous.Outside, outsideValues)
                set(objects.Outside, 'XData', outsideValues(:, 1), 'YData', outsideValues(:, 2));
            end
            if first || ~isequaln(previous.Front, frontValues)
                set(objects.Front, 'XData', frontValues(:, 1), 'YData', frontValues(:, 2));
            end
            rangesChanged = first || ~isequal(previous.Ranges, ranges);
            if rangesChanged
                set(app.Axes, 'XLim', ranges(1, :), 'YLim', ranges(2, :));
            end
            stressChanged = first || previous.StressLimit ~= state.StressLimit || ...
                previous.StressMax ~= state.StressMax;
            if stressChanged || rangesChanged
                visible = state.StressLimit && state.StressMax < ranges(1, 2);
                if visible
                    left = max(ranges(1, 1), state.StressMax);
                    set(objects.StressPatch, 'XData', [left ranges(1, 2) ranges(1, 2) left], ...
                        'YData', [ranges(2, 1) ranges(2, 1) ranges(2, 2) ranges(2, 2)]);
                    objects.StressLine.Value = state.StressMax;
                end
                app.setPlotVisibility(objects.StressPatch, visible, 'StressExcluded');
                app.setPlotVisibility(objects.StressLine, visible, '');
            end
            curvatureChanged = first || previous.CurvatureLimit ~= state.CurvatureLimit || ...
                previous.CurvatureMax ~= state.CurvatureMax;
            if curvatureChanged || rangesChanged
                visible = state.CurvatureLimit && state.CurvatureMax < ranges(2, 2);
                if visible
                    bottom = max(ranges(2, 1), state.CurvatureMax);
                    set(objects.CurvaturePatch, 'XData', ...
                        [ranges(1, 1) ranges(1, 2) ranges(1, 2) ranges(1, 1)], ...
                        'YData', [bottom bottom ranges(2, 2) ranges(2, 2)]);
                    objects.CurvatureLine.Value = state.CurvatureMax;
                end
                app.setPlotVisibility(objects.CurvaturePatch, visible, 'CurvatureExcluded');
                app.setPlotVisibility(objects.CurvatureLine, visible, '');
            end
            if isempty(app.SelectedIndex)
                app.setPlotVisibility(objects.Selection, false, 'ParetoSelection');
            else
                row = values(app.SelectedIndex, :);
                if ~isequal(objects.Selection.XData, row(1)) || ...
                        ~isequal(objects.Selection.YData, row(2))
                    set(objects.Selection, 'XData', row(1), 'YData', row(2));
                end
                app.setPlotVisibility(objects.Selection, true, 'ParetoSelection');
            end
            app.LastPlotState = state;
        end

        function createPlotObjects(app)
            ax = app.Axes;
            hold(ax, 'on');
            % Le zone escluse restano dietro ai campioni. Da nascoste non
            % portano il tag della zona attiva, ma conservano lo stesso handle.
            objects.StressPatch = patch(ax, zeros(1, 4), zeros(1, 4), ...
                [0.25 0.25 0.25], 'FaceAlpha', 0.17, 'EdgeColor', 'none', ...
                'HitTest', 'off', 'HandleVisibility', 'off', 'Visible', 'off');
            objects.CurvaturePatch = patch(ax, zeros(1, 4), zeros(1, 4), ...
                [0.25 0.25 0.25], 'FaceAlpha', 0.17, 'EdgeColor', 'none', ...
                'HitTest', 'off', 'HandleVisibility', 'off', 'Visible', 'off');
            objects.StressLine = xline(ax, 0, ':', 'Limite RMS', ...
                'HandleVisibility', 'off', 'HitTest', 'off', 'Visible', 'off');
            objects.CurvatureLine = yline(ax, 0, ':', 'Limite curvatura', ...
                'HandleVisibility', 'off', 'HitTest', 'off', 'Visible', 'off');
            objects.Inside = scatter(ax, [], [], 30, [0.23 0.52 0.76], 'filled', ...
                'DisplayName', 'Punti nei limiti', ...
                'ButtonDownFcn', @(~,event) app.selectFromPlot(event));
            objects.Outside = scatter(ax, [], [], 30, [0.55 0.55 0.55], 'x', ...
                'DisplayName', 'Punti oltre i limiti', ...
                'ButtonDownFcn', @(~,event) app.selectFromPlot(event));
            objects.Front = plot(ax, NaN, NaN, '-o', ...
                'Color', [0.85 0.32 0.12], 'LineWidth', 1.7, 'MarkerSize', 5, ...
                'DisplayName', 'Frontiera campionata', ...
                'ButtonDownFcn', @(~,event) app.selectFromPlot(event));
            objects.Selection = plot(ax, NaN, NaN, 'o', 'MarkerSize', 12, ...
                'MarkerEdgeColor', [0.08 0.08 0.08], 'LineWidth', 2, ...
                'HandleVisibility', 'off', 'HitTest', 'off', 'Visible', 'off');
            xlabel(ax, 'Tensione residua RMS [MPa]');
            ylabel(ax, '|Curvatura finale| [1/m]');
            title(ax, 'Compromesso fra tensione residua e curvatura finale');
            grid(ax, 'on');
            legendHandle = legend(ax, 'Location', 'northeast');
            legendHandle.AutoUpdate = 'off';
            hold(ax, 'off');
            ax.ButtonDownFcn = @(~,event) app.selectFromPlot(event);
            app.PlotObjects = objects;
            app.LastPlotState = struct();
        end

        function selectFromPlot(app, event)
            if isprop(event, 'IntersectionPoint') || ...
                    (isstruct(event) && isfield(event, 'IntersectionPoint'))
                position = event.IntersectionPoint(1:2);
            else
                point = app.Axes.CurrentPoint;
                position = point(1, 1:2);
            end
            candidates = find(app.Result.Feasible(:) & ...
                all(isfinite(app.Result.Objectives), 2));
            if isempty(candidates), return; end
            span = [diff(app.Axes.XLim), diff(app.Axes.YLim)];
            delta = (app.Result.Objectives(candidates, :) - position) ./ span;
            [distance, nearest] = min(sum(delta.^2, 2));
            % Un clic su una linea lontana dai campioni non seleziona nulla.
            if distance <= 0.04^2
                app.selectPoint(candidates(nearest));
            end
        end

        function updateDetails(app)
            counts = sprintf('%d punti nei limiti su %d ammissibili.\n%d simulazioni complessive.', ...
                nnz(app.Eligible), nnz(app.Result.Feasible), app.Result.EvaluationCount);
            if isfield(app.Result, 'Cancelled') && app.Result.Cancelled
                % IsPartial descrive un run ancora in corso. Anche dopo
                % l'arresto volontario il campione resta incompleto.
                summary = sprintf('Run annullato: risultati parziali.\n%s', counts);
            elseif isempty(app.Result.Points)
                summary = sprintf('In attesa dati.\n%s', counts);
            elseif isfield(app.Result, 'IsPartial') && app.Result.IsPartial
                phase = '';
                if isfield(app.Result, 'Phase') && ~isempty(app.Result.Phase)
                    phase = sprintf(' (%s)', char(app.Result.Phase));
                end
                summary = sprintf('Risultati parziali%s.\n%s', phase, counts);
            else
                summary = counts;
            end
            app.setLabelText(app.SummaryLabel, summary);
            if isempty(app.SelectedIndex)
                if app.PointSelector.Value ~= 0, app.PointSelector.Value = 0; end
                app.setLabelText(app.DetailLabel, app.UnselectedText);
                app.setEnabled(app.ApplyButton, false);
                return;
            end
            index = app.SelectedIndex;
            if app.PointSelector.Value ~= index, app.PointSelector.Value = index; end
            point = app.Result.Points(index, :);
            values = app.Result.Objectives(index, :);
            if app.Eligible(index)
                state = 'Soluzione nei limiti impostati';
            else
                state = 'Soluzione ESCLUSA dai limiti impostati';
            end
            if ismember(index, app.Result.ParetoIndices)
                membership = 'Punto della frontiera campionata';
            else
                membership = 'Punto dominato da un altro campione';
            end
            detail = sprintf([ ...
                'Campione n. %d\n\nIntermesh ingresso: %.6g mm\n' ...
                'Intermesh uscita: %.6g mm\n\n' ...
                'Tensione residua RMS: %.6g MPa\n' ...
                '|Curvatura finale|: %.6g 1/m\n\n%s\n\n%s'], ...
                index, point(1), point(2), values(1), values(2), membership, state);
            app.setLabelText(app.DetailLabel, detail);
            app.setEnabled(app.ApplyButton, ~isempty(app.ApplyFcn));
        end

        function applySelection(app)
            % I vincoli determinano l'ammissibilita', non la possibilita' di
            % ispezionare un campione. Entrambe le finestre mostrano lo stesso
            % punto anche se il dettaglio lo segnala come escluso dai limiti.
            if app.IsApplying, return; end
            app.updateLimits();
            if isempty(app.SelectedIndex) || isempty(app.ApplyFcn)
                return;
            end
            point = app.Result.Points(app.SelectedIndex, :);
            app.IsApplying = true;
            cleanup = onCleanup(@() app.finishApply());
            app.ApplyFcn(point(1), point(2));
        end

        function finishApply(app)
            if isvalid(app), app.IsApplying = false; end
        end
    end

    methods (Static, Access = private)
        function setPlotVisibility(object, visible, tag)
            state = ParetoExplorer.onOff(visible);
            if ~strcmp(char(object.Visible), state), object.Visible = state; end
            if ~visible, tag = ''; end
            if ~strcmp(object.Tag, tag), object.Tag = tag; end
        end

        function setEnabled(control, enabled)
            state = ParetoExplorer.onOff(enabled);
            if ~strcmp(char(control.Enable), state), control.Enable = state; end
        end

        function setLabelText(label, value)
            if ~isequal(label.Text, value), label.Text = value; end
        end

        function value = waitingText()
            value = 'In attesa dati. La finestra si aggiornera'' appena saranno disponibili i primi campioni.';
        end

        function value = onOff(enabled)
            if enabled, value = 'on'; else, value = 'off'; end
        end
    end
end
