function tests = test_pareto
%TEST_PARETO Selezione unica e notifica immediata delle viste reali.
tests = functiontests(localfunctions);
end

function testSelectionDoesNotAccumulateHiddenMarkers(testCase)
result = sampleResult();
explorer = ParetoExplorer(result);
cleanup = onCleanup(@() delete(explorer));
explorer.UIFigure.Visible = 'off';
explorer.LimitStress.Value = true;
explorer.MaxStress.Value = 12;
explorer.LimitCurvature.Value = true;
explorer.MaxCurvature.Value = 0.3;
for index = [1 2 3 2 1]
    explorer.selectPoint(index);
    explorer.updateLimits();
    marker = findall(explorer.Axes, 'Tag', 'ParetoSelection');
    verifyNumElements(testCase, marker, 1);
    verifyEqual(testCase, marker.XData, result.Objectives(index, 1));
    verifyEqual(testCase, marker.YData, result.Objectives(index, 2));
    verifyNumElements(testCase, findall(explorer.Axes, 'Tag', 'StressExcluded'), 1);
    verifyNumElements(testCase, findall(explorer.Axes, 'Tag', 'CurvatureExcluded'), 1);
    verifyEqual(testCase, explorer.Axes.Tag, 'ParetoAxes');
end
explorer.LimitStress.Value = false;
explorer.LimitCurvature.Value = false;
explorer.updateLimits();
verifyEmpty(testCase, findall(explorer.Axes, 'Tag', 'StressExcluded'));
verifyEmpty(testCase, findall(explorer.Axes, 'Tag', 'CurvatureExcluded'));
verifyNumElements(testCase, findall(explorer.Axes, 'Tag', 'ParetoSelection'), 1);
clear cleanup;
end

function testPlotAndDropdownImmediatelyNotifyCurrentPoint(testCase)
result = sampleResult();
calls = zeros(0, 2);
explorer = ParetoExplorer(result, @recordSelection);
cleanup = onCleanup(@() delete(explorer));
explorer.UIFigure.Visible = 'off';
verifyEqual(testCase, calls, result.Points(1, :));
explorer.PointSelector.Value = 2;
explorer.PointSelector.ValueChangedFcn(explorer.PointSelector, []);
verifyEqual(testCase, calls(end, :), result.Points(2, :));
verifyEqual(testCase, size(calls, 1), 2);
verifyEqual(testCase, explorer.SelectedIndex, 2);
front = findobj(explorer.Axes, 'DisplayName', 'Frontiera campionata');
event = struct('IntersectionPoint', [result.Objectives(3, :) 0]);
front.ButtonDownFcn(front, event);
verifyEqual(testCase, calls(end, :), result.Points(3, :));
verifyEqual(testCase, size(calls, 1), 3);
verifyEqual(testCase, explorer.PointSelector.Value, 3);
verifyTrue(testCase, contains(explorer.DetailLabel.Text, 'Campione n. 3'));

% I vincoli segnano l'esclusione ma non impediscono l'ispezione sincronizzata.
explorer.LimitStress.Value = true;
explorer.MaxStress.Value = 0;
explorer.updateLimits();
explorer.selectPoint(2);
verifyEqual(testCase, calls(end, :), result.Points(2, :));
verifyEqual(testCase, size(calls, 1), 4);
verifyTrue(testCase, contains(explorer.DetailLabel.Text, 'ESCLUSA'));
verifyEqual(testCase, char(explorer.ApplyButton.Enable), 'on');
explorer.ApplyButton.ButtonPushedFcn(explorer.ApplyButton, []);
verifyEqual(testCase, size(calls, 1), 5);
verifyEqual(testCase, calls(end, :), result.Points(2, :));
verifyError(testCase, @() explorer.selectPoint(4), 'Leveler:InvalidSelection');
verifyEqual(testCase, size(calls, 1), 5);
clear cleanup;

    function recordSelection(inlet, outlet)
        calls(end+1, :) = [inlet outlet];
    end
end

function testSynchronizationDoesNotNotifyOrReenter(testCase)
result = sampleResult();
calls = 0;
explorer = [];
explorer = ParetoExplorer(result, @recordSelection);
cleanup = onCleanup(@() delete(explorer));
explorer.UIFigure.Visible = 'off';
verifyEqual(testCase, calls, 1);
explorer.selectPoint(2, false);
verifyEqual(testCase, calls, 1);
verifyEqual(testCase, explorer.SelectedIndex, 2);
verifyEqual(testCase, explorer.PointSelector.Value, 2);
explorer.selectPoint(3);
verifyEqual(testCase, calls, 2);
verifyEqual(testCase, explorer.SelectedIndex, 3);
marker = findall(explorer.Axes, 'Tag', 'ParetoSelection');
verifyNumElements(testCase, marker, 1);
verifyEqual(testCase, marker.XData, result.Objectives(3, 1));
clear cleanup;

    function recordSelection(~, ~)
        calls = calls + 1;
        if ~isempty(explorer)
            % Un consumatore che rimanda l'evento non provoca loop o cambio
            % della selezione durante la notifica gia' in corso.
            explorer.selectPoint(1);
        end
    end
end

function testInitialSelectionAndUnmatchedMachinePoint(testCase)
result = sampleResult();
calls = 0;
explorer = ParetoExplorer(result, @recordSelection, 2);
cleanup = onCleanup(@() delete(explorer));
explorer.UIFigure.Visible = 'off';
verifyEqual(testCase, calls, 0);
verifyEqual(testCase, explorer.SelectedIndex, 2);
verifyEqual(testCase, explorer.PointSelector.Value, 2);
marker = findall(explorer.Axes, 'Tag', 'ParetoSelection');
verifyEqual(testCase, marker.XData, 10);
explorer.clearSelection();
verifyEqual(testCase, calls, 0);
verifyEmpty(testCase, explorer.SelectedIndex);
verifyEqual(testCase, explorer.PointSelector.Value, 0);
verifyEmpty(testCase, findall(explorer.Axes, 'Tag', 'ParetoSelection'));
verifyEqual(testCase, char(explorer.ApplyButton.Enable), 'off');
verifyTrue(testCase, contains(explorer.DetailLabel.Text, 'Punto della macchina non presente'));
explorer.selectPoint(3, false);
verifyEqual(testCase, calls, 0);
verifyEqual(testCase, explorer.PointSelector.Value, 3);
explorer.PointSelector.Value = 0;
explorer.PointSelector.ValueChangedFcn(explorer.PointSelector, []);
verifyEmpty(testCase, explorer.SelectedIndex);
verifyEqual(testCase, calls, 0);
clear cleanup;

explorer = ParetoExplorer(result, @recordSelection, []);
cleanup = onCleanup(@() delete(explorer));
explorer.UIFigure.Visible = 'off';
verifyEmpty(testCase, explorer.SelectedIndex);
verifyEqual(testCase, explorer.PointSelector.Value, 0);
verifyEmpty(testCase, findall(explorer.Axes, 'Tag', 'ParetoSelection'));
verifyEqual(testCase, calls, 0);
explorer.selectPoint(1);
verifyEqual(testCase, calls, 1);
clear cleanup;

    function recordSelection(~, ~)
        calls = calls + 1;
    end
end

function testEmptyPartialAndFinalPublishPreservesSelectionAndLimits(testCase)
calls = zeros(0, 2);
explorer = ParetoExplorer(emptyResult(), @recordSelection, []);
cleanup = onCleanup(@() delete(explorer));
explorer.UIFigure.Visible = 'off';
figureHandle = explorer.UIFigure;
axesHandle = explorer.Axes;
selectorHandle = explorer.PointSelector;
verifyEmpty(testCase, calls);
verifyEmpty(testCase, explorer.SelectedIndex);
verifyEqual(testCase, explorer.PointSelector.Value, 0);
verifyEqual(testCase, char(explorer.PointSelector.Enable), 'off');
verifyEqual(testCase, char(explorer.ApplyButton.Enable), 'off');
verifyTrue(testCase, contains(explorer.DetailLabel.Text, 'In attesa dati'));

explorer.LimitStress.Value = true;
explorer.MaxStress.Value = 12;
explorer.LimitCurvature.Value = true;
explorer.MaxCurvature.Value = 0.3;
explorer.updateLimits();
partial = sampleResult();
partial.Points = partial.Points(1:2, :);
partial.Objectives = partial.Objectives(1:2, :);
partial.Feasible = partial.Feasible(1:2);
partial.ParetoIndices = [1; 2];
partial.EvaluationCount = 2;
partial.IsPartial = true;
partial.Phase = 'grid';
explorer.updateResult(partial);
verifyEmpty(testCase, calls);
verifyEmpty(testCase, explorer.SelectedIndex);
verifyEqual(testCase, explorer.PointSelector.Value, 0);
verifyTrue(testCase, contains(explorer.SummaryLabel.Text, 'Risultati parziali (grid)'));
verifyEqual(testCase, char(explorer.PointSelector.Enable), 'on');
explorer.selectPoint(2);
verifyEqual(testCase, calls, partial.Points(2, :));

% Un ordine diverso non deve spostare la selezione su un altro intermesh.
final = sampleResult();
order = [3 1 2 4];
final.Points = final.Points(order, :);
final.Objectives = final.Objectives(order, :);
final.Feasible = final.Feasible(order);
final.IsPartial = false;
for n = 1:3
    explorer.updateResult(final);
    verifyEqual(testCase, size(calls, 1), 1);
    verifyEqual(testCase, explorer.SelectedIndex, 3);
    verifyEqual(testCase, explorer.PointSelector.Value, 3);
    verifyNumElements(testCase, findall(explorer.Axes, 'Tag', 'ParetoSelection'), 1);
end
verifyEqual(testCase, explorer.UIFigure, figureHandle);
verifyEqual(testCase, explorer.Axes, axesHandle);
verifyEqual(testCase, explorer.PointSelector, selectorHandle);
verifyTrue(testCase, explorer.LimitStress.Value);
verifyTrue(testCase, explorer.LimitCurvature.Value);
verifyEqual(testCase, explorer.MaxStress.Value, 12);
verifyEqual(testCase, explorer.MaxCurvature.Value, 0.3);
verifyFalse(testCase, contains(explorer.SummaryLabel.Text, 'Risultati parziali'));
verifyGreaterThan(testCase, explorer.Axes.XLim(2), max(final.Objectives(1:3, 1)));

explorer.updateResult(emptyResult());
verifyEmpty(testCase, explorer.SelectedIndex);
verifyEmpty(testCase, findall(explorer.Axes, 'Tag', 'ParetoSelection'));
verifyEqual(testCase, explorer.PointSelector.Value, 0);
verifyEqual(testCase, char(explorer.PointSelector.Enable), 'off');
verifyEqual(testCase, char(explorer.ApplyButton.Enable), 'off');
verifyTrue(testCase, contains(explorer.SummaryLabel.Text, 'In attesa dati'));
verifyEqual(testCase, size(calls, 1), 1);
verifyEqual(testCase, explorer.MaxStress.Value, 12);
verifyEqual(testCase, explorer.MaxCurvature.Value, 0.3);
clear cleanup;

    function recordSelection(inlet, outlet)
        calls(end+1, :) = [inlet outlet];
    end
end

function testPublishClearsMissingOrExplicitlyResetSelection(testCase)
result = sampleResult();
explorer = ParetoExplorer(result, [], 2);
cleanup = onCleanup(@() delete(explorer));
explorer.UIFigure.Visible = 'off';
result.Feasible(2) = false;
result.ParetoIndices = [1; 3];
explorer.updateResult(result);
verifyEmpty(testCase, explorer.SelectedIndex);
verifyEqual(testCase, explorer.PointSelector.Value, 0);
verifyEmpty(testCase, findall(explorer.Axes, 'Tag', 'ParetoSelection'));
explorer.selectPoint(1, false);
explorer.updateResult(result, true);
verifyEmpty(testCase, explorer.SelectedIndex);
verifyEqual(testCase, explorer.PointSelector.Value, 0);
clear cleanup;
end

function testCancelledFinalResultRemainsExplicitlyPartial(testCase)
result = sampleResult();
explorer = ParetoExplorer(result, [], 2);
cleanup = onCleanup(@() delete(explorer));
explorer.UIFigure.Visible = 'off';
result.Cancelled = true;
result.IsPartial = false;
result.Phase = 'finished';
explorer.updateResult(result);
verifyTrue(testCase, contains(explorer.SummaryLabel.Text, 'annullato'));
verifyTrue(testCase, contains(explorer.SummaryLabel.Text, 'risultati parziali'));
verifyEqual(testCase, explorer.SelectedIndex, 2);
verifyNumElements(testCase, findall(explorer.Axes, 'Tag', 'ParetoSelection'), 1);
result = emptyResult();
result.Cancelled = true;
result.IsPartial = false;
explorer.updateResult(result);
verifyTrue(testCase, contains(explorer.SummaryLabel.Text, 'annullato'));
verifyFalse(testCase, contains(explorer.SummaryLabel.Text, 'In attesa dati'));
clear cleanup;
end

function testSnapshotsReuseGraphicsAndAppendPointList(testCase)
result = sampleResult();
explorer = ParetoExplorer(result, [], 2);
cleanup = onCleanup(@() delete(explorer));
explorer.UIFigure.Visible = 'off';
explorer.LimitStress.Value = true;
explorer.MaxStress.Value = 12;
explorer.LimitCurvature.Value = true;
explorer.MaxCurvature.Value = 0.3;
explorer.updateLimits();
inside = findobj(explorer.Axes, 'DisplayName', 'Punti nei limiti');
outside = findobj(explorer.Axes, 'DisplayName', 'Punti oltre i limiti');
front = findobj(explorer.Axes, 'DisplayName', 'Frontiera campionata');
selection = findall(explorer.Axes, 'Tag', 'ParetoSelection');
stressPatch = findall(explorer.Axes, 'Tag', 'StressExcluded');
curvaturePatch = findall(explorer.Axes, 'Tag', 'CurvatureExcluded');
legendHandle = findall(explorer.UIFigure, 'Type', 'legend');
childCount = numel(explorer.Axes.Children);
oldItems = explorer.PointSelector.Items;

% Anche una pubblicazione identica conserva oggetti, legenda e selezione.
for n = 1:3
    explorer.updateResult(result);
    verifyEqual(testCase, findobj(explorer.Axes, 'DisplayName', 'Punti nei limiti'), inside);
    verifyEqual(testCase, findobj(explorer.Axes, 'DisplayName', 'Punti oltre i limiti'), outside);
    verifyEqual(testCase, findobj(explorer.Axes, 'DisplayName', 'Frontiera campionata'), front);
    verifyEqual(testCase, findall(explorer.Axes, 'Tag', 'ParetoSelection'), selection);
    verifyEqual(testCase, findall(explorer.UIFigure, 'Type', 'legend'), legendHandle);
    verifyEqual(testCase, numel(explorer.Axes.Children), childCount);
end
result.Points(end+1, :) = [-0.8 0.2];
result.Objectives(end+1, :) = [4 0.3];
result.Feasible(end+1) = true;
result.ParetoIndices = [5; 2; 3];
result.EvaluationCount = 5;
explorer.updateResult(result);
verifyEqual(testCase, explorer.PointSelector.Items(1:numel(oldItems)), oldItems);
verifyEqual(testCase, explorer.PointSelector.ItemsData, [0 1 2 3 5]);
verifyEqual(testCase, explorer.SelectedIndex, 2);
verifyEqual(testCase, findobj(explorer.Axes, 'DisplayName', 'Punti nei limiti'), inside);
verifyEqual(testCase, front.XData(:), [4; 10; 20]);
verifyEqual(testCase, numel(explorer.Axes.Children), childCount);

% Nascondere e riattivare i limiti non ricrea le zone escluse.
explorer.LimitStress.Value = false;
explorer.LimitCurvature.Value = false;
explorer.updateLimits();
verifyEmpty(testCase, findall(explorer.Axes, 'Tag', 'StressExcluded'));
verifyEmpty(testCase, findall(explorer.Axes, 'Tag', 'CurvatureExcluded'));
verifyEqual(testCase, char(stressPatch.Visible), 'off');
verifyEqual(testCase, char(curvaturePatch.Visible), 'off');
explorer.LimitStress.Value = true;
explorer.LimitCurvature.Value = true;
explorer.updateLimits();
verifyEqual(testCase, findall(explorer.Axes, 'Tag', 'StressExcluded'), stressPatch);
verifyEqual(testCase, findall(explorer.Axes, 'Tag', 'CurvatureExcluded'), curvaturePatch);
explorer.clearSelection();
verifyEmpty(testCase, findall(explorer.Axes, 'Tag', 'ParetoSelection'));
verifyEqual(testCase, char(selection.Visible), 'off');
explorer.selectPoint(3, false);
verifyEqual(testCase, findall(explorer.Axes, 'Tag', 'ParetoSelection'), selection);
verifyEqual(testCase, selection.XData, result.Objectives(3, 1));
verifyEqual(testCase, selection.YData, result.Objectives(3, 2));
verifyEqual(testCase, numel(explorer.Axes.Children), childCount);
clear cleanup;
end

function result = emptyResult()
result.Points = zeros(0, 2);
result.Objectives = zeros(0, 2);
result.Feasible = false(0, 1);
result.ParetoIndices = zeros(0, 1);
result.EvaluationCount = 0;
end

function result = sampleResult()
result.Points = [-1 -0.2; 0.5 0.1; 1 0.4; 2 1];
result.Objectives = [5 0.4; 10 0.2; 20 0.1; NaN NaN];
result.Feasible = [true; true; true; false];
result.ParetoIndices = [1; 2; 3];
result.EvaluationCount = 4;
end
