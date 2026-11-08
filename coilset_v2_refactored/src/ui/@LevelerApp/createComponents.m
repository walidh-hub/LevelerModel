function createComponents(app, visibility)
%CREATECOMPONENTS Costruisce la schermata principale e collega controlli e callback.
    app.UIFigure = uifigure('Name','Leveler Pro - Coilset v2 Refactored','Position',[50 50 1450 850], ...
        'Visible',visibility,'CloseRequestFcn',@(~,~) app.requestClose());
    menu = uimenu(app.UIFigure,'Text','Session');
    app.SessionMenu = menu;
    uimenu(menu,'Text','Save...','MenuSelectedFcn',@(~,~) app.runSafely(@() app.saveSession()));
    uimenu(menu,'Text','Open...','MenuSelectedFcn',@(~,~) app.runSafely(@() app.loadSession()));
    uimenu(menu,'Text','Export exit sheet...', ...
        'MenuSelectedFcn',@(~,~) app.runSafely(@() app.exportExitSheet()));
    uimenu(menu,'Text','Logging settings...', ...
        'MenuSelectedFcn',@(~,~) app.openLoggingSettings());
    app.GridLayoutMain = uigridlayout(app.UIFigure,[1 2]);
    app.GridLayoutMain.ColumnWidth = {310,'1x'};
    app.LeftSidebar = uipanel(app.GridLayoutMain,'Title','Machine Controls');
    sl = uigridlayout(app.LeftSidebar,[26 4]);
    sl.ColumnWidth = {'1x','1x',48,48};
    sl.RowHeight = [repmat({24},1,11),{118},repmat({27},1,10),{20,20,100,'1x'}];
    sl.RowHeight{19} = 48;
    sl.RowSpacing = 4; sl.Scrollable = 'on';
    labelAt('MACHINE',1,[1 4],true);
    app.Edit_N = numberAt('Rollers N:',2,11,[3 Inf]);
    app.Edit_N.RoundFractionalValues = 'on';
    app.Edit_P = numberAt('Pitch P [mm]:',3,90,[eps Inf]);
    app.Edit_P.Tooltip = ...
        'Center-to-center spacing between rollers in the same bank.';
    app.Edit_Diameter = numberAt('Diameter D [mm]:',4,160,[eps Inf]);
    app.Edit_Diameter.Tooltip = ...
        'Outer roller diameter. The solver uses the corresponding radius D/2.';
    app.Edit_L_before = numberAt('L before [mm]:',5,90,[eps Inf]);
    app.Edit_L_after = numberAt('L after [mm]:',6,90,[eps Inf]);
    app.Edit_L_before.Tooltip = ...
        'Distance from the entry clamp to the first roller center.';
    app.Edit_L_after.Tooltip = ...
        'Distance from the last roller center to the exit clamp.';
    for control = [app.Edit_N app.Edit_P app.Edit_Diameter ...
            app.Edit_L_before app.Edit_L_after]
        control.ValueChangedFcn = @(~,~) app.invalidateResults();
    end
    labelAt('PROCESS',7,[1 4],true);
    app.Edit_I_in = numberAt('I_in [mm]:',8,4,[-Inf Inf]);
    app.Edit_I_out = numberAt('I_out [mm]:',9,0.5,[-Inf Inf]);
    app.Btn_Simulate = buttonAt('SIMULATE POINT',10,[1 4], ...
        @() app.runSafely(@() app.selectIntermesh( ...
            app.Edit_I_in.Value,app.Edit_I_out.Value,'manual')));
    app.Btn_Simulate.Enable = 'off';
    loadRow = uigridlayout(sl,[1 3]);
    loadRow.Layout.Row = 11; loadRow.Layout.Column = [1 4];
    loadRow.ColumnWidth = {'1x',64,18}; loadRow.RowHeight = {'1x'};
    loadRow.Padding = [0 0 0 0]; loadRow.ColumnSpacing = 6;
    app.Btn_LoadSheet = uibutton(loadRow,'Text','Load Sheet', ...
        'ButtonPushedFcn',@(~,~) app.runSafely(@() app.loadSheet()));
    app.Btn_LoadSheet.BackgroundColor = [1 0.8 0.4];
    app.Check_Live = uicheckbox(loadRow,'Text','Live','Value',false, ...
        'Tag','LiveSheetToggle','FontSize',11, ...
        'ValueChangedFcn',@(~,~) app.runSafely(@() app.toggleLiveSheet()));
    app.Lamp_Live = uilamp(loadRow,'Color',[0.75 0.1 0.1],'Tag','LiveSheetLamp');
    app.setLiveIndicator(false,'Live off: load a file or connect the Sheet page.');
    app.Lbl_SheetInfo = labelAt('No sheet loaded.',12,[1 4],false);
    app.Lbl_SheetInfo.WordWrap = 'on'; app.Lbl_SheetInfo.FontSize = 10;
    app.Lbl_SheetInfo.VerticalAlignment = 'top';
    labelAt('OPTIMIZATION',13,[1 2],true);
    labelAt('Min',13,3,false); labelAt('Max',13,4,false);
    app.Drop_AxisX = uidropdown(sl,'Items',{'Intermesh IN [mm]'});
    app.Drop_AxisX.Layout.Row = 14; app.Drop_AxisX.Layout.Column = [1 2];
    app.Drop_AxisY = uidropdown(sl,'Items',{'Intermesh OUT [mm]'});
    app.Drop_AxisY.Layout.Row = 15; app.Drop_AxisY.Layout.Column = [1 2];
    app.Edit_MinX = boundAt(14,3,0); app.Edit_MaxX = boundAt(14,4,6);
    app.Edit_MinY = boundAt(15,3,0); app.Edit_MaxY = boundAt(15,4,2);
    app.Btn_Run = buttonAt('RUN OPTIMIZATION',16,[1 4],@() app.prepareAnalysis());
    app.Btn_Run.BackgroundColor = [0 0.6 0]; app.Btn_Run.FontColor = 'w';
    app.Btn_Run.Enable = 'off';
    app.Btn_Pareto = buttonAt('OPEN PARETO FRONT',17,[1 4],@() app.openPareto());
    app.Btn_Pareto.Enable = 'off';
    app.Btn_PointLog = buttonAt('LOG DEL PUNTO',18,[1 4], ...
        @() app.openPointLog());
    app.Btn_PointLog.Enable = 'off';
    viewOptions = uigridlayout(sl,[2 1]);
    viewOptions.Layout.Row = 19; viewOptions.Layout.Column = [1 4];
    viewOptions.RowHeight = {22,22}; viewOptions.Padding = [0 0 0 0];
    viewOptions.RowSpacing = 2;
    app.Check_ShowParetoMarkers = uicheckbox(viewOptions, ...
        'Text','Show Pareto circles on maps','Value',true, ...
        'ValueChangedFcn',@(~,~) app.toggleParetoMarkers());
    app.Check_FollowLatest = uicheckbox(viewOptions, ...
        'Text','Follow latest evaluated point','Value',true, ...
        'Tag','FollowLatestPoint', ...
        'ValueChangedFcn',@(~,~) app.followLatestPoint());
    labelAt('DETAILS',20,[1 4],true);
    app.Btn_ShowStress = buttonAt('Roll Stress',21,[1 4],@() app.openStressWindow());
    app.Btn_ShowHysteresis = buttonAt('Hardening Cycle',22,[1 4],@() app.openHysteresisWindow());
    app.Btn_ShowStress.Enable = 'off'; app.Btn_ShowHysteresis.Enable = 'off';
    labelAt('X: above Rm.  ^: not converged.',23,[1 4],false);
    labelAt('O: other failure. Green circles: Pareto.',24,[1 4],false);
    app.Lbl_Result = labelAt('Run a simulation or optimize the intermeshes.',25,[1 4],false);
    app.Lbl_Result.WordWrap = 'on'; app.Lbl_Result.FontSize = 10;

    app.DashboardGrid = uigridlayout(app.GridLayoutMain,[1 2]);
    app.DashboardGrid.ColumnWidth = {'1.5x','1x'};
    left = uigridlayout(app.DashboardGrid,[3 1]); left.RowHeight = {'1.2x','1x','1x'};
    app.Ax_Machine = uiaxes(left); title(app.Ax_Machine,'Machine geometry and elastic line');
    app.Ax_Curvature = uiaxes(left); title(app.Ax_Curvature,'Longitudinal curvature');
    app.Ax_Plastic = uiaxes(left); title(app.Ax_Plastic,'Plastic penetration');
    right = uigridlayout(app.DashboardGrid,[2 1]);
    app.Ax_CurvMap = uiaxes(right); title(app.Ax_CurvMap,'Final |curvature| [1/m]');
    app.Ax_StressMap = uiaxes(right); title(app.Ax_StressMap,'Residual stress RMS [MPa]');

    function label = labelAt(text,row,column,bold)
        label = uilabel(sl,'Text',text,'FontSize',11);
        label.Layout.Row = row; label.Layout.Column = column;
        if bold, label.FontWeight = 'bold'; end
    end
    function edit = numberAt(text,row,value,limits)
        labelAt(text,row,[1 2],false);
        edit = uieditfield(sl,'numeric','Value',value,'Limits',limits);
        edit.Layout.Row = row; edit.Layout.Column = [3 4];
    end
    function edit = boundAt(row,column,value)
        edit = uieditfield(sl,'numeric','Value',value, ...
            'ValueChangedFcn',@(~,~) app.invalidateResults());
        edit.Layout.Row = row; edit.Layout.Column = column;
    end
    function button = buttonAt(text,row,column,callback)
        button = uibutton(sl,'Text',text,'ButtonPushedFcn',@(~,~) callback());
        button.Layout.Row = row; button.Layout.Column = column;
    end
end
