function setEnabled(control, enabled)
    state = ParetoExplorer.onOff(enabled);
    if ~strcmp(char(control.Enable), state), control.Enable = state; end
end
