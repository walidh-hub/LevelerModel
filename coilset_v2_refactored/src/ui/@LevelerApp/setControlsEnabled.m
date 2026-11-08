function setControlsEnabled(app, enabled)
%SETCONTROLSENABLED Abilita o blocca gli input secondo lo stato del calcolo e della lamiera.
    if enabled, state = 'on'; else, state = 'off'; end
    controls = [app.Edit_N app.Edit_P app.Edit_Diameter app.Edit_L_before ...
        app.Edit_L_after app.Edit_I_in app.Edit_I_out ...
        app.Edit_MinX app.Edit_MaxX app.Edit_MinY app.Edit_MaxY];
    for control = controls, control.Enable = state; end
    app.Check_Live.Enable = state;
    app.Btn_LoadSheet.Enable = matlab.lang.OnOffSwitchState(enabled && ~app.Check_Live.Value);
    ready = enabled && ~isempty(app.CurrentSheetData) && ...
        (~app.Check_Live.Value || app.LiveSheetValid);
    app.Btn_Run.Enable = matlab.lang.OnOffSwitchState(ready);
    app.Btn_Simulate.Enable = matlab.lang.OnOffSwitchState(ready);
    app.SessionMenu.Enable = state;
    app.updateViewButtons();
end
