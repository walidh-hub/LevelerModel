function setPlotVisibility(object, visible, tag)
    state = ParetoExplorer.onOff(visible);
    if ~strcmp(char(object.Visible), state), object.Visible = state; end
    if ~visible, tag = ''; end
    if ~strcmp(object.Tag, tag), object.Tag = tag; end
end
