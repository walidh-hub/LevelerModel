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

function testThreeObjectiveFrontPreservesDominanceBeyondProjection(testCase)
result = energyResult();
% I campioni 2 e 3 sono dominati nella proiezione RMS-curvatura, ma il
% lavoro inferiore li rende non dominati quando si considerano tre obiettivi.
verifyEqual(testCase, find(paretoMask(result.Objectives, result.Feasible)), [1; 2; 3]);
verifyEqual(testCase, find(paretoMask(result.Objectives(:, 1:2), result.Feasible)), 1);
explorer = ParetoExplorer(result, [], 2);
cleanup = onCleanup(@() delete(explorer));
explorer.UIFigure.Visible = 'off';
front = findall(explorer.Axes, 'Tag', 'ParetoFront3D');
verifyNumElements(testCase, front, 1);
verifyClass(testCase, front, 'matlab.graphics.chart.primitive.Scatter');
verifyEqual(testCase, front.XData(:), result.Objectives(1:3, 1));
verifyEqual(testCase, front.YData(:), result.Objectives(1:3, 2));
verifyEqual(testCase, front.CData(:), result.Objectives(1:3, 3));
verifyEqual(testCase, numel(front.CData), numel(front.XData));
inside = findobj(explorer.Axes, 'DisplayName', 'Punti nei limiti');
verifyEqual(testCase, inside.CData(:), result.Objectives(:, 3));
verifyEqual(testCase, numel(inside.CData), numel(inside.XData));
verifyEqual(testCase, explorer.Axes.CLim, [-5 20]);
verifyEqual(testCase, char(explorer.EnergyColorbar.Visible), 'on');
verifyTrue(testCase, contains(explorer.EnergyColorbar.Label.String, 'J/m'));
verifyTrue(testCase, contains(explorer.DetailLabel.Text, 'Lavoro plastico per lunghezza: -5 J/m'));
verifyTrue(testCase, contains(explorer.DetailLabel.Text, 'Pareto nei tre obiettivi'));
verifyTrue(testCase, contains(explorer.SummaryLabel.Text, 'Pareto: 3'));
verifyTrue(testCase, contains(explorer.SummaryLabel.Text, '3 obiettivi'));
legacyFront = findall(explorer.Axes, 'DisplayName', 'Frontiera campionata');
verifyEqual(testCase, char(legacyFront.Visible), 'off');
verifyEmpty(testCase, findall(explorer.Axes, 'Tag', 'ParetoFront2D'));
verifyEqual(testCase, explorer.Axes.XLabel.String, 'Tensione residua RMS [MPa]');
verifyEqual(testCase, explorer.Axes.YLabel.String, '|Curvatura finale| [1/m]');
clear cleanup;
end

function testSignedEnergyLimitIsInclusiveWithoutGeometricShading(testCase)
result = energyResult();
calls = zeros(0, 2);
explorer = ParetoExplorer(result, @recordSelection, []);
cleanup = onCleanup(@() delete(explorer));
explorer.UIFigure.Visible = 'off';
explorer.LimitEnergy.Value = true;
explorer.MaxEnergy.Value = -5;
explorer.updateLimits();
inside = findobj(explorer.Axes, 'DisplayName', 'Punti nei limiti');
outside = findobj(explorer.Axes, 'DisplayName', 'Punti oltre i limiti');
front = findall(explorer.Axes, 'Tag', 'ParetoFront3D');
verifyEqual(testCase, inside.XData, 6);
verifyEqual(testCase, inside.YData, 0.2);
verifyEqual(testCase, inside.CData, -5);
verifyEqual(testCase, outside.XData(:), [5; 8; 10]);
verifyEqual(testCase, front.XData, 6);
verifyEqual(testCase, front.CData, -5);
verifyEmpty(testCase, findall(explorer.Axes, 'Tag', 'EnergyExcluded'));
verifyEmpty(testCase, findall(explorer.Axes, 'Tag', 'StressExcluded'));
verifyEmpty(testCase, findall(explorer.Axes, 'Tag', 'CurvatureExcluded'));
verifyEmpty(testCase, calls);
% Anche le altre soglie ammettono esattamente il valore impostato.
explorer.LimitStress.Value = true;
explorer.MaxStress.Value = 6;
explorer.LimitCurvature.Value = true;
explorer.MaxCurvature.Value = 0.2;
explorer.updateLimits();
verifyEqual(testCase, inside.XData, 6);
verifyEqual(testCase, inside.CData, -5);
verifyNumElements(testCase, findall(explorer.Axes, 'Tag', 'StressExcluded'), 1);
verifyNumElements(testCase, findall(explorer.Axes, 'Tag', 'CurvatureExcluded'), 1);
explorer.selectPoint(2);
verifyEqual(testCase, calls, result.Points(2, :));
verifyFalse(testCase, contains(explorer.DetailLabel.Text, 'ESCLUSA'));
% Un punto filtrato resta ispezionabile; il click usa soltanto gli assi 1:2.
event = struct('IntersectionPoint', [result.Objectives(3, 1:2), 0]);
outside.ButtonDownFcn(outside, event);
verifyEqual(testCase, explorer.SelectedIndex, 3);
verifyEqual(testCase, calls(end, :), result.Points(3, :));
verifyEqual(testCase, size(calls, 1), 2);
verifyTrue(testCase, contains(explorer.DetailLabel.Text, 'ESCLUSA'));
selection = findall(explorer.Axes, 'Tag', 'ParetoSelection');
verifyNumElements(testCase, selection, 1);
verifyEqual(testCase, selection.XData, result.Objectives(3, 1));
verifyEqual(testCase, selection.YData, result.Objectives(3, 2));
clear cleanup;

    function recordSelection(inlet, outlet)
        calls(end+1, :) = [inlet outlet];
    end
end

function testEnergySnapshotsReuseHandlesLimitsAndSelection(testCase)
result = energyResult();
empty = emptyResult();
empty.Objectives = zeros(0, 3);
empty.ObjectiveNames = result.ObjectiveNames;
empty.ObjectiveUnits = result.ObjectiveUnits;
calls = zeros(0, 2);
explorer = ParetoExplorer(empty, @recordSelection, []);
cleanup = onCleanup(@() delete(explorer));
explorer.UIFigure.Visible = 'off';
verifyEmpty(testCase, calls);
verifyEmpty(testCase, explorer.SelectedIndex);
verifyEqual(testCase, char(explorer.LimitEnergy.Visible), 'on');
verifyTrue(testCase, contains(explorer.SummaryLabel.Text, 'In attesa dati'));
energyBar = explorer.EnergyColorbar;
front = findall(explorer.Axes, 'Tag', 'ParetoFront3D');
inside = findobj(explorer.Axes, 'DisplayName', 'Punti nei limiti');
childCount = numel(explorer.Axes.Children);
explorer.LimitEnergy.Value = true;
explorer.MaxEnergy.Value = -2;
explorer.updateLimits();
% Il live puo' aprire una sessione storica o invalidare il nuovo run prima
% dei primi dati: anche le pubblicazioni vuote possono cambiare lo schema.
explorer.updateResult(emptyResult());
verifyEqual(testCase, char(explorer.LimitEnergy.Visible), 'off');
verifyEqual(testCase, char(energyBar.Visible), 'off');
verifyEmpty(testCase, findall(explorer.Axes, 'Tag', 'ParetoFront3D'));
verifyEmpty(testCase, inside.XData);
verifyEqual(testCase, inside.CData, [0.23 0.52 0.76]);
explorer.updateResult(empty);
verifyEqual(testCase, char(explorer.LimitEnergy.Visible), 'on');
verifyEqual(testCase, char(energyBar.Visible), 'on');
verifyEqual(testCase, explorer.EnergyColorbar, energyBar);
verifyEqual(testCase, findall(explorer.Axes, 'Tag', 'ParetoFront3D'), front);
verifyEmpty(testCase, inside.XData);
verifyEmpty(testCase, inside.CData);
verifyEqual(testCase, explorer.MaxEnergy.Value, -2);
verifyTrue(testCase, explorer.LimitEnergy.Value);
verifyEmpty(testCase, calls);
partial = result;
partial.Points = result.Points(1:2, :);
partial.Objectives = result.Objectives(1:2, :);
partial.Feasible = result.Feasible(1:2);
partial.ParetoIndices = [1; 2];
partial.EvaluationCount = 2;
partial.IsPartial = true;
partial.Phase = 'grid';
explorer.updateResult(partial);
verifyEmpty(testCase, calls);
verifyEmpty(testCase, explorer.SelectedIndex);
verifyEqual(testCase, inside.CData, -5);
verifyTrue(testCase, contains(explorer.SummaryLabel.Text, 'Risultati parziali (grid)'));
explorer.selectPoint(2);
verifyEqual(testCase, calls, result.Points(2, :));

order = [3 1 4 2];
result.Points = result.Points(order, :);
result.Objectives = result.Objectives(order, :);
result.Feasible = result.Feasible(order);
result.ParetoIndices = [1; 2; 4];
result.IsPartial = false;
result.ObjectiveNames{3} = 'Lavoro firmato della strip';
for n = 1:3
    explorer.updateResult(result);
    verifyEqual(testCase, explorer.SelectedIndex, 4);
    verifyEqual(testCase, size(calls, 1), 1);
    verifyEqual(testCase, explorer.EnergyColorbar, energyBar);
    verifyEqual(testCase, findall(explorer.Axes, 'Tag', 'ParetoFront3D'), front);
    verifyEqual(testCase, findobj(explorer.Axes, 'DisplayName', 'Punti nei limiti'), inside);
    verifyEqual(testCase, numel(explorer.Axes.Children), childCount);
end
verifyEqual(testCase, explorer.MaxEnergy.Value, -2);
verifyTrue(testCase, explorer.LimitEnergy.Value);
verifyEqual(testCase, explorer.Axes.CLim, [-5 20]);
verifyTrue(testCase, contains(explorer.EnergyColorbar.Label.String, 'Lavoro firmato della strip'));
verifyTrue(testCase, contains(explorer.DetailLabel.Text, 'Lavoro firmato della strip: -5 J/m'));
verifyFalse(testCase, contains(explorer.SummaryLabel.Text, 'Risultati parziali'));
verifyNumElements(testCase, findall(explorer.Axes, 'Tag', 'ParetoSelection'), 1);
clear cleanup;

    function recordSelection(inlet, outlet)
        calls(end+1, :) = [inlet outlet];
    end
end

function testTwoObjectiveSessionsHideUnavailableEnergyAndCanSwitchBack(testCase)
legacy = sampleResult();
explorer = ParetoExplorer(legacy, [], 2);
cleanup = onCleanup(@() delete(explorer));
explorer.UIFigure.Visible = 'off';
verifyEqual(testCase, char(explorer.LimitEnergy.Visible), 'off');
verifyEqual(testCase, char(explorer.MaxEnergy.Visible), 'off');
verifyEqual(testCase, char(explorer.LimitEnergy.Enable), 'off');
verifyEmpty(testCase, explorer.EnergyColorbar);
front = findall(explorer.Axes, 'Tag', 'ParetoFront2D');
verifyEqual(testCase, front.LineStyle, '-');
verifyEqual(testCase, front.XData(:), legacy.Objectives(1:3, 1));
inside = findobj(explorer.Axes, 'DisplayName', 'Punti nei limiti');
verifyEqual(testCase, inside.CData, [0.23 0.52 0.76]);
clear cleanup;

result = energyResult();
explorer = ParetoExplorer(result, [], 2);
cleanup = onCleanup(@() delete(explorer));
explorer.UIFigure.Visible = 'off';
explorer.LimitEnergy.Value = true;
explorer.MaxEnergy.Value = -5;
explorer.updateLimits();
energyBar = explorer.EnergyColorbar;
energyFront = findall(explorer.Axes, 'Tag', 'ParetoFront3D');
legacy = result;
legacy.Objectives = result.Objectives(:, 1:2);
legacy.ObjectiveNames = result.ObjectiveNames(1:2);
legacy.ObjectiveUnits = result.ObjectiveUnits(1:2);
legacy.ParetoIndices = 1;
explorer.updateResult(legacy);
verifyEqual(testCase, explorer.SelectedIndex, 2);
verifyEqual(testCase, char(explorer.LimitEnergy.Visible), 'off');
verifyEqual(testCase, char(explorer.MaxEnergy.Visible), 'off');
verifyEqual(testCase, char(explorer.MaxEnergy.Enable), 'off');
verifyEqual(testCase, char(energyBar.Visible), 'off');
verifyEmpty(testCase, findall(explorer.Axes, 'Tag', 'ParetoFront3D'));
inside = findobj(explorer.Axes, 'DisplayName', 'Punti nei limiti');
verifyEqual(testCase, inside.XData(:), legacy.Objectives(:, 1));
verifyEqual(testCase, inside.CData, [0.23 0.52 0.76]);
verifyFalse(testCase, contains(explorer.DetailLabel.Text, 'J/m'));
verifyFalse(testCase, contains(explorer.DetailLabel.Text, 'ESCLUSA'));
explorer.updateResult(result);
verifyEqual(testCase, explorer.SelectedIndex, 2);
verifyEqual(testCase, explorer.MaxEnergy.Value, -5);
verifyTrue(testCase, explorer.LimitEnergy.Value);
verifyEqual(testCase, explorer.EnergyColorbar, energyBar);
verifyEqual(testCase, char(energyBar.Visible), 'on');
verifyEqual(testCase, findall(explorer.Axes, 'Tag', 'ParetoFront3D'), energyFront);
verifyEqual(testCase, inside.XData, 6);
verifyEqual(testCase, inside.CData, -5);
verifyNumElements(testCase, findall(explorer.Axes, 'Tag', 'ParetoSelection'), 1);
clear cleanup;
end

function testConstantSignedEnergyHasValidColorScaleAndRejectsMissingValue(testCase)
result = energyResult();
result.Objectives(:, 3) = -4;
result.Objectives(3, 3) = NaN;
result.ParetoIndices = 1;
explorer = ParetoExplorer(result, [], 2);
cleanup = onCleanup(@() delete(explorer));
explorer.UIFigure.Visible = 'off';
verifyLessThan(testCase, explorer.Axes.CLim(1), -4);
verifyGreaterThan(testCase, explorer.Axes.CLim(2), -4);
verifyEqual(testCase, explorer.PointSelector.ItemsData, [0 1 2 4]);
verifyError(testCase, @() explorer.selectPoint(3), 'Leveler:InvalidSelection');
explorer.LimitEnergy.Value = true;
explorer.MaxEnergy.Value = -4;
explorer.updateLimits();
inside = findobj(explorer.Axes, 'DisplayName', 'Punti nei limiti');
verifyEqual(testCase, inside.CData(:), [-4; -4; -4]);
verifyTrue(testCase, contains(explorer.SummaryLabel.Text, '3 punti nei limiti su 3 ammissibili'));
clear cleanup;
end

function testOverlappingProjectionSelectsSampleFromClickedSeries(testCase)
result = energyResult();
result.Points = result.Points(1:2, :);
result.Objectives = [5 0.1 10; 5 0.1 -5];
result.Feasible = true(2, 1);
result.ParetoIndices = 2;
result.EvaluationCount = 2;
calls = zeros(0, 2);
explorer = ParetoExplorer(result, @recordSelection, []);
cleanup = onCleanup(@() delete(explorer));
explorer.UIFigure.Visible = 'off';
explorer.LimitEnergy.Value = true;
explorer.MaxEnergy.Value = -5;
explorer.updateLimits();
front = findall(explorer.Axes, 'Tag', 'ParetoFront3D');
inside = findobj(explorer.Axes, 'DisplayName', 'Punti nei limiti');
outside = findobj(explorer.Axes, 'DisplayName', 'Punti oltre i limiti');
event = struct('IntersectionPoint', [5 0.1 0]);
verifyEqual(testCase, front.CData, -5);
verifyEqual(testCase, inside.CData, -5);

% Il primo campione ha gli stessi assi, ma non appartiene al rombo cliccato.
front.ButtonDownFcn(front, event);
verifyEqual(testCase, explorer.SelectedIndex, 2);
verifyEqual(testCase, calls, result.Points(2, :));
verifyFalse(testCase, contains(explorer.DetailLabel.Text, 'ESCLUSA'));
verifyTrue(testCase, contains(explorer.DetailLabel.Text, ': -5 J/m'));
inside.ButtonDownFcn(inside, event);
verifyEqual(testCase, explorer.SelectedIndex, 2);
verifyEqual(testCase, calls(end, :), result.Points(2, :));
verifyEqual(testCase, size(calls, 1), 2);
% La serie grigia e l'elenco conservano l'ispezione del campione escluso.
outside.ButtonDownFcn(outside, event);
verifyEqual(testCase, explorer.SelectedIndex, 1);
verifyEqual(testCase, calls(end, :), result.Points(1, :));
verifyTrue(testCase, contains(explorer.DetailLabel.Text, 'ESCLUSA'));
explorer.PointSelector.Value = 2;
explorer.PointSelector.ValueChangedFcn(explorer.PointSelector, []);
verifyEqual(testCase, explorer.SelectedIndex, 2);
verifyEqual(testCase, calls(end, :), result.Points(2, :));
verifyEqual(testCase, size(calls, 1), 4);
verifyNumElements(testCase, findall(explorer.Axes, 'Tag', 'ParetoSelection'), 1);
clear cleanup;

    function recordSelection(inlet, outlet)
        calls(end+1, :) = [inlet outlet];
    end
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

function result = energyResult()
result.Points = [-1 -0.2; 0.5 0.1; 1 0.4; 2 1];
result.Objectives = [5 0.1 10; 6 0.2 -5; 8 0.15 0; 10 0.3 20];
result.Feasible = true(4, 1);
result.ParetoIndices = [1; 2; 3];
result.EvaluationCount = 4;
result.ObjectiveNames = {'Tensione residua RMS', '|Curvatura finale|', 'Plastic_Work_Per_Length'};
result.ObjectiveUnits = {'MPa', '1/m', 'J/m'};
end
