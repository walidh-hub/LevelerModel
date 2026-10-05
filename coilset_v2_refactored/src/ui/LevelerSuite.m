classdef LevelerSuite < matlab.apps.AppBase
    %LEVELERSUITE Pagina di presentazione: nessuna logica di calcolo.
    properties (Access = public)
        UIFigure
        GridMain
        LblTitle
        BtnGen
        BtnSim
        LblCredit
        SheetApp
        ProcessApp
    end
    properties (Access = private)
        ChildVisibility
    end
    methods (Access = public)
        function app = LevelerSuite(visibility)
            if nargin < 1, visibility = 'on'; end
            app.ChildVisibility = visibility;
            app.UIFigure = uifigure('Name','Leveler Pro Suite - Coilset v2 Refactored', ...
                'Position',[100 100 500 400],'Resize','off','Visible',visibility, ...
                'CloseRequestFcn',@(~,~) delete(app));
            app.GridMain = uigridlayout(app.UIFigure,[4 1]);
            app.GridMain.RowHeight = {'1x','1x','1x',30};
            app.GridMain.Padding = [40 40 40 40]; app.GridMain.RowSpacing = 20;
            app.LblTitle = uilabel(app.GridMain,'Text','LEVELER PRO SUITE', ...
                'HorizontalAlignment','center','FontSize',24,'FontWeight','bold', ...
                'FontColor',[0 0.45 0.74]);
            app.BtnGen = uibutton(app.GridMain,'Text','1. SHEET GENERATOR', ...
                'FontSize',16,'FontWeight','bold','BackgroundColor',[0.9 0.9 0.9], ...
                'ButtonPushedFcn',@(~,~) app.openGenerator());
            app.BtnSim = uibutton(app.GridMain,'Text','2. LEVELER SIMULATOR', ...
                'FontSize',16,'FontWeight','bold','BackgroundColor',[0 0.6 0], ...
                'FontColor','w','ButtonPushedFcn',@(~,~) app.openSimulator());
            app.LblCredit = uilabel(app.GridMain,'Text','Coilset | Linear or power-law isotropic + kinematic hardening', ...
                'HorizontalAlignment','center','FontColor',[0.6 0.6 0.6],'FontSize',10);
        end

        function sheetApp = openGenerator(app)
            % Le due pagine condividono lo stesso editor di lamiera.
            if isempty(app.SheetApp) || ~isvalid(app.SheetApp)
                app.SheetApp = SheetSpecApp(normalizeSheet(), app.ChildVisibility);
            end
            sheetApp = app.SheetApp;
            sheetApp.ControlFigure.Visible = app.ChildVisibility;
            sheetApp.GraphFigure.Visible = app.ChildVisibility;
        end

        function processApp = openSimulator(app)
            if isempty(app.ProcessApp) || ~isvalid(app.ProcessApp)
                app.ProcessApp = LevelerApp(app.ChildVisibility, @() LevelerSuite.liveEditor(app));
            end
            processApp = app.ProcessApp;
            processApp.UIFigure.Visible = app.ChildVisibility;
        end

        function delete(app)
            % Chiudere la pagina di presentazione conserva le finestre di
            % lavoro e i dati non salvati dell'editor e del processo.
            if isgraphics(app.UIFigure), delete(app.UIFigure); end
        end
    end

    methods (Static)
        function sheetApp = liveEditor(suite)
            % Una pagina Suite chiusa non deve impedire al processo ancora
            % aperto di creare successivamente un editor autonomo.
            sheetApp = [];
            if isvalid(suite)
                sheetApp = suite.openGenerator();
            end
        end
    end
end
