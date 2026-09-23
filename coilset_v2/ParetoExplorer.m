classdef ParetoExplorer < handle
    %PARETOEXPLORER Selezione di soluzioni effettivamente simulate.
    % explorer = ParetoExplorer(result, @(in,out) callback(in,out))
    % I limiti sono soglie massime sugli obiettivi, inclusive. Le aree grigie
    % indicano i punti esclusi dai vincoli, ancora ispezionabili in macchina.
    % Ogni selezione corrisponde a una riga di Points e aggiorna il callback;
    % non viene interpolata alcuna soluzione fra i punti.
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
            values = result.Objectives(finiteFeasible, :);
            if isempty(values), values = [1 1]; end
            maxima = max(values, [], 1);
            span = max(maxima, [1 0.01]);
            app.PlotLimits = [0 span(1) * 1.08; 0 span(2) * 1.08];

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
            indices = find(finiteFeasible);
            items = cell(1, numel(indices));
            for k = 1:numel(indices)
                point = result.Points(indices(k), :);
                items{k} = sprintf('n. %d | IN %.6g, OUT %.6g mm', indices(k), point(1), point(2));
            end
            % L'elenco permette di distinguere intermesh diversi con
            % obiettivi identici, che nel grafico risultano sovrapposti.
            if isempty(indices)
                items = {'Nessun punto ammissibile'};
                indices = 0;
            else
                % Una voce esplicita evita di mostrare un campione precedente
                % quando la macchina sta visualizzando un punto non valutato.
                items = [{'Nessun campione selezionato'}, items];
                indices = [0; indices(:)];
            end
            app.PointSelector = uidropdown(side, 'Items', items, ...
                'ItemsData', indices(:)', 'Value', indices(1), ...
                'ValueChangedFcn', @(source,~) app.onPointSelected(source.Value), ...
                'Enable', app.onOff(any(finiteFeasible)), 'Tag', 'ParetoPointSelector');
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

            if nargin >= 3
                if isempty(initialIndex)
                    app.clearSelection();
                else
                    app.selectPoint(initialIndex, false);
                end
            else
                if ~isempty(result.ParetoIndices)
                    app.SelectedIndex = result.ParetoIndices(1);
                elseif any(finiteFeasible)
                    app.SelectedIndex = find(finiteFeasible, 1);
                end
                app.applySelection();
            end
        end

        function updateLimits(app)
            % La frontiera originale resta visibile; i limiti filtrano il
            % campione esistente e non avviano una nuova ottimizzazione.
            if ~isgraphics(app.UIFigure), return; end
            app.MaxStress.Enable = app.onOff(app.LimitStress.Value);
            app.MaxCurvature.Enable = app.onOff(app.LimitCurvature.Value);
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
                message = 'Punto della macchina non presente fra i campioni ammissibili.';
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
            ax = app.Axes;
            % cla senza reset conserva gli oggetti HandleVisibility='off':
            % cerchi di selezione e zone escluse si accumulerebbero nel tempo.
            cla(ax, 'reset');
            ax.Tag = 'ParetoAxes';
            hold(ax, 'on');
            ranges = app.PlotLimits;
            if app.LimitStress.Value && app.MaxStress.Value < ranges(1, 2)
                left = max(ranges(1, 1), app.MaxStress.Value);
                patch(ax, [left ranges(1, 2) ranges(1, 2) left], ...
                    [ranges(2, 1) ranges(2, 1) ranges(2, 2) ranges(2, 2)], ...
                    [0.25 0.25 0.25], 'FaceAlpha', 0.17, 'EdgeColor', 'none', ...
                    'HitTest', 'off', 'HandleVisibility', 'off', 'Tag', 'StressExcluded');
                xline(ax, app.MaxStress.Value, ':', 'Limite RMS', ...
                    'HandleVisibility', 'off', 'HitTest', 'off');
            end
            if app.LimitCurvature.Value && app.MaxCurvature.Value < ranges(2, 2)
                bottom = max(ranges(2, 1), app.MaxCurvature.Value);
                patch(ax, [ranges(1, 1) ranges(1, 2) ranges(1, 2) ranges(1, 1)], ...
                    [bottom bottom ranges(2, 2) ranges(2, 2)], ...
                    [0.25 0.25 0.25], 'FaceAlpha', 0.17, 'EdgeColor', 'none', ...
                    'HitTest', 'off', 'HandleVisibility', 'off', 'Tag', 'CurvatureExcluded');
                yline(ax, app.MaxCurvature.Value, ':', 'Limite curvatura', ...
                    'HandleVisibility', 'off', 'HitTest', 'off');
            end
            values = app.Result.Objectives;
            allFeasible = app.Result.Feasible(:) & all(isfinite(values), 2);
            excluded = allFeasible & ~app.Eligible;
            scatter(ax, values(app.Eligible, 1), values(app.Eligible, 2), 30, ...
                [0.23 0.52 0.76], 'filled', 'DisplayName', 'Punti nei limiti', ...
                'ButtonDownFcn', @(~,event) app.selectFromPlot(event));
            scatter(ax, values(excluded, 1), values(excluded, 2), 30, ...
                [0.55 0.55 0.55], 'x', 'DisplayName', 'Punti oltre i limiti', ...
                'ButtonDownFcn', @(~,event) app.selectFromPlot(event));
            front = app.Result.ParetoIndices;
            if ~isempty(front)
                [~, order] = sortrows(values(front, :), [1 2]);
                front = front(order);
                plot(ax, values(front, 1), values(front, 2), '-o', ...
                    'Color', [0.85 0.32 0.12], 'LineWidth', 1.7, ...
                    'MarkerSize', 5, 'DisplayName', 'Frontiera campionata', ...
                    'ButtonDownFcn', @(~,event) app.selectFromPlot(event));
            end
            if ~isempty(app.SelectedIndex)
                row = values(app.SelectedIndex, :);
                plot(ax, row(1), row(2), 'o', 'MarkerSize', 12, ...
                    'MarkerEdgeColor', [0.08 0.08 0.08], 'LineWidth', 2, ...
                    'HandleVisibility', 'off', 'HitTest', 'off', 'Tag', 'ParetoSelection');
            end
            xlabel(ax, 'Tensione residua RMS [MPa]');
            ylabel(ax, '|Curvatura finale| [1/m]');
            title(ax, 'Compromesso fra tensione residua e curvatura finale');
            xlim(ax, ranges(1, :));
            ylim(ax, ranges(2, :));
            grid(ax, 'on');
            legend(ax, 'Location', 'northeast');
            hold(ax, 'off');
            ax.ButtonDownFcn = @(~,event) app.selectFromPlot(event);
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
            app.SummaryLabel.Text = sprintf('%d punti nei limiti su %d ammissibili.\n%d simulazioni complessive.', ...
                nnz(app.Eligible), nnz(app.Result.Feasible), app.Result.EvaluationCount);
            app.ApplyButton.Enable = 'off';
            if isempty(app.SelectedIndex)
                app.PointSelector.Value = 0;
                app.DetailLabel.Text = app.UnselectedText;
                return;
            end
            index = app.SelectedIndex;
            app.PointSelector.Value = index;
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
            app.DetailLabel.Text = sprintf([ ...
                'Campione n. %d\n\nIntermesh ingresso: %.6g mm\n' ...
                'Intermesh uscita: %.6g mm\n\n' ...
                'Tensione residua RMS: %.6g MPa\n' ...
                '|Curvatura finale|: %.6g 1/m\n\n%s\n\n%s'], ...
                index, point(1), point(2), values(1), values(2), membership, state);
            app.ApplyButton.Enable = app.onOff(~isempty(app.ApplyFcn));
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
        function value = onOff(enabled)
            if enabled, value = 'on'; else, value = 'off'; end
        end
    end
end
