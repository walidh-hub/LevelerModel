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

function result = sampleResult()
result.Points = [-1 -0.2; 0.5 0.1; 1 0.4; 2 1];
result.Objectives = [5 0.4; 10 0.2; 20 0.1; NaN NaN];
result.Feasible = [true; true; true; false];
result.ParetoIndices = [1; 2; 3];
result.EvaluationCount = 4;
end
