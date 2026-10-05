function tests = test_view_refresh
%TEST_VIEW_REFRESH Frequenze delle viste senza avviare UI o kernel.
tests = functiontests(localfunctions);
end

function setupOnce(testCase)
testCase.TestData.PreviousPath = path;
addpath(fileparts(fileparts(mfilename('fullpath'))), '-begin');
setupCoilset();
end

function teardownOnce(testCase)
path(testCase.TestData.PreviousPath);
end

function testStartupAndIndependentClocksCannotStarveOneView(testCase)
[plots, detail] = viewRefreshDue(false, Inf, Inf, 0, 0);
verifyTrue(testCase, plots);
verifyTrue(testCase, detail);

% Ridisegnare le mappe non azzera il tempo del dettaglio, e viceversa.
[plots, detail] = viewRefreshDue(false, 0, 0.75, 0, 0);
verifyFalse(testCase, plots);
verifyTrue(testCase, detail);
[plots, detail] = viewRefreshDue(false, 0.15, 0, 0, 0);
verifyTrue(testCase, plots);
verifyFalse(testCase, detail);
end

function testExpensiveCreationHasBoundedWaitBeforeNextFrame(testCase)
% Anche una prima creazione da 20 secondi non impone altre decine di
% secondi di silenzio: le attese massime sono 1 e 2 secondi.
[plots, detail] = viewRefreshDue(false, 0.999, 1.999, 20, 20);
verifyFalse(testCase, plots);
verifyFalse(testCase, detail);
[plots, detail] = viewRefreshDue(false, 1, 2, 20, 20);
verifyTrue(testCase, plots);
verifyTrue(testCase, detail);
[plots, detail] = viewRefreshDue(false, 1, 0, 20, 20);
verifyTrue(testCase, plots);
verifyFalse(testCase, detail);
end

function testForcedSelectionOrRunEndRefreshesBothImmediately(testCase)
[plots, detail] = viewRefreshDue(true, 0, 0, 20, 20);
verifyTrue(testCase, plots);
verifyTrue(testCase, detail);
end

function testCheapUpdatesRestoreFastCadenceAfterCostlyFrame(testCase)
[plots, detail] = viewRefreshDue(false, 0.2, 0.8, 20, 20);
verifyFalse(testCase, plots);
verifyFalse(testCase, detail);
[plots, detail] = viewRefreshDue(false, 0.2, 0.8, 0.01, 0.01);
verifyTrue(testCase, plots);
verifyTrue(testCase, detail);

% Con costi intermedi le frequenze restano proporzionali a ciascuna vista.
[plots, detail] = viewRefreshDue(false, 0.399, 1.199, 0.1, 0.3);
verifyFalse(testCase, plots);
verifyFalse(testCase, detail);
[plots, detail] = viewRefreshDue(false, 0.4, 1.2, 0.1, 0.3);
verifyTrue(testCase, plots);
verifyTrue(testCase, detail);
end
