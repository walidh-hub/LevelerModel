function report = benchmark_live_rendering(outputFile, gridSize, previewFolder)
%BENCHMARK_LIVE_RENDERING Confronto ripetibile sugli stessi punti della griglia.
% Eseguire dalla cartella della versione da misurare: in MATLAB la cartella
% corrente precede il path. Source riporta il file effettivamente usato.
% Le finestre nascoste
% evitano di interferire con il desktop; il loro aggiornamento resta attivo.
% previewFolder opzionale esporta le viste DOPO la misura, senza alterarla.
if nargin<2, gridSize = 3; end
report.Source = which('LevelerApp');
fprintf('Source: %s\n',report.Source);
sheet = normalizeSheet();
sheet.Mat.Rm = 5000;
machine = struct('N',11,'P',90,'R',80,'L_before',90,'L_after',90, ...
    'I_in',2,'I_out',0.6);
base = sheetToParameters(sheet,machine);
bounds = [0 4;0 1.2];
options = struct('GridSize',gridSize,'RefinementRounds',0, ...
    'MaxEvaluations',gridSize^2,'ProgressFcn',@(~) true);
[x,y] = meshgrid(linspace(0,4,gridSize),linspace(0,1.2,gridSize));
Leveler_Kernel(base); % Compilazione iniziale esclusa dal tempo del kernel.

clock = tic;
for k = 1:numel(x)
    p = base; p.I_in = x(k); p.I_out = y(k);
    Leveler_Kernel(p);
end
report.KernelMetricsSeconds = toc(clock);
fprintf('Kernel metrics: %.3f s\n',report.KernelMetricsSeconds);
clock = tic;
for k = 1:numel(x)
    p = base; p.I_in = x(k); p.I_out = y(k);
    [~,data] = Leveler_Kernel(p); %#ok<ASGLU>
end
report.KernelDetailSeconds = toc(clock);
fprintf('Kernel detail: %.3f s\n',report.KernelDetailSeconds);
clock = tic;
reference = optimizeIntermesh(base,bounds,options);
report.OptimizerOnlySeconds = toc(clock);
fprintf('Optimizer only: %.3f s\n',report.OptimizerOnlySeconds);

for openDetails = [false true]
    app = LevelerApp('off');
    app.setSheet(sheet);
    app.Edit_MaxX.Value = bounds(1,2); app.Edit_MaxY.Value = bounds(2,2);
    cleanup = onCleanup(@() delete(app));
    if openDetails
        % Live abilita le viste vuote senza introdurre calcoli aggiuntivi.
        source = SheetSpecApp(sheet,'off');
        cleanupSource = onCleanup(@() delete(source));
        app.ConnectLiveSheet(source);
        buttons = [app.Btn_Pareto app.Btn_PointLog app.Btn_ShowStress app.Btn_ShowHysteresis];
        for button = buttons, button.ButtonPushedFcn(button,[]); end
    end
    % Il run dell'utente parte con finestre gia' create. Anche il frame
    % finale rientra nel tempo, non soltanto l'assegnazione dei suoi dati.
    drawnow;
    renderedMapTitle = '';
    displayedInputs = [];
    mapFrames = zeros(0,1);
    detailFrames = zeros(0,1);
    runOptions = options;
    runOptions.ProgressFcn = @observeViews;
    clock = tic;
    result = app.runOptimization(runOptions);
    drawnow;
    elapsed = toc(clock);
    observeViews(struct('EvaluationCount',result.EvaluationCount));
    assert(isequaln(result.Objectives,reference.Objectives) && ...
        isequal(result.Status,reference.Status),'Benchmark results changed.');
    if openDetails
        report.AllViewsSeconds = elapsed;
        report.AllViewFrames = struct('Maps',mapFrames,'Details',detailFrames);
        fprintf('All views: %.3f s\n',elapsed);
        if nargin>=3 && ~isempty(previewFolder)
            if ~isfolder(previewFolder), mkdir(previewFolder); end
            exportapp(app.UIFigure,fullfile(previewFolder,'leveler_energy.png'));
            exportapp(app.ParetoWindow.UIFigure,fullfile(previewFolder,'pareto_energy.png'));
            exportapp(app.PointLogWindow.UIFigure,fullfile(previewFolder,'log_energy.png'));
        end
        clear cleanupSource;
    else
        report.MainViewSeconds = elapsed;
        report.MainViewFrames = struct('Maps',mapFrames,'Details',detailFrames);
        fprintf('Main view: %.3f s\n',elapsed);
    end
    clear cleanup;
end
report.Points = reference.Points;
report.Objectives = reference.Objectives;
report.Status = reference.Status;
if nargin >= 1 && ~isempty(outputFile), save(outputFile,'report','-mat'); end

    function keepGoing = observeViews(state)
        % Si contano i frame effettivamente pubblicati, non le snapshot
        % ricevute: permette di confrontare anche la fluidita' delle mappe.
        titleText = char(string(app.Ax_StressMap.Title.String));
        if state.EvaluationCount>0 && ~strcmp(titleText,renderedMapTitle)
            count = regexp(titleText,'partial: (\d+) points','tokens','once');
            if isempty(count), count = state.EvaluationCount; else, count = str2double(count{1}); end
            mapFrames(end+1,1) = count;
            renderedMapTitle = titleText;
        end
        if ~isempty(app.CurrentDetailData)
            inputs = [app.Edit_I_in.Value app.Edit_I_out.Value];
            if ~isequal(inputs,displayedInputs)
                detailFrames(end+1,1) = state.EvaluationCount;
                displayedInputs = inputs;
            end
        end
        keepGoing = true;
    end
end
