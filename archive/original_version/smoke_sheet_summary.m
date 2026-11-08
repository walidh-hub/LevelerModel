function smoke_sheet_summary(previewPath)
% Check the loaded-sheet text and its placement in the sidebar.
if nargin < 1, previewPath = ''; end
loaded = load('new_sheet.sheet', '-mat');
sheet = loaded.Sheet;
summary = formatSheetSummary(sheet);
assert(contains(summary, 'Loaded sheet: Linear'));
assert(contains(summary, 'Initial surface stress'));
assert(contains(summary, 'Crossbow'));
assert(contains(summary, 'Wave'));

legacy = sheet;
legacy.Mat = rmfield(legacy.Mat, 'Rm');
legacy.Defects = rmfield(legacy.Defects, {'Sig_Long', 'WaveType'});
assert(contains(formatSheetSummary(legacy), 'Rm'));

app = LevelerApp;
cleanup = onCleanup(@() close('all', 'force'));
app.Lbl_SheetInfo.Text = summary;
app.Lbl_SheetInfo.FontColor = [0 0.4 0];
drawnow;
if ~isempty(previewPath), exportapp(app.UIFigure, previewPath); end
fprintf('SHEET_SUMMARY_OK %d lines\n', numel(splitlines(string(summary))));
clear cleanup;
end
