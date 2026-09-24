classdef LevelerSuite < matlab.apps.AppBase
    %LEVELERSUITE Pagina di presentazione: nessuna logica di calcolo.
    properties (Access = public)
        UIFigure
        GridMain
        LblTitle
        BtnGen
        BtnSim
        LblCredit
    end
    methods (Access = public)
        function app = LevelerSuite(visibility)
            if nargin < 1, visibility = 'on'; end
            app.UIFigure = uifigure('Name','Leveler Pro Suite - Coilset v2', ...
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
                'ButtonPushedFcn',@(~,~) SheetSpecApp());
            app.BtnSim = uibutton(app.GridMain,'Text','2. LEVELER SIMULATOR', ...
                'FontSize',16,'FontWeight','bold','BackgroundColor',[0 0.6 0], ...
                'FontColor','w','ButtonPushedFcn',@(~,~) LevelerApp());
            app.LblCredit = uilabel(app.GridMain,'Text','Coilset | Linear or power-law isotropic + kinematic hardening', ...
                'HorizontalAlignment','center','FontColor',[0.6 0.6 0.6],'FontSize',10);
        end
        function delete(app)
            if isgraphics(app.UIFigure), delete(app.UIFigure); end
        end
    end
end
