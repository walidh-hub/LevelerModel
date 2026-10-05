function displayPoint(app,data,drawMaps)
%DISPLAYPOINT Mostra un punto e sincronizza intermesh, mappe, Pareto e dettagli.
    if nargin<3, drawMaps = true; end
    app.CurrentDetailData = data;
    p = data.p; metrics = data.Metrics;
    if app.Edit_I_in.Value~=p.I_in, app.Edit_I_in.Value = p.I_in; end
    if app.Edit_I_out.Value~=p.I_out, app.Edit_I_out.Value = p.I_out; end
    key = struct('Parameters',p,'Metrics',metrics);
    if ~isequaln(key,app.LastRenderedDetailKey)
        app.drawDetailPlots();
        app.refreshDetailWindows();
        app.LastRenderedDetailKey = key;
    end
    if drawMaps
        if ~isempty(app.GridResults), app.drawObjectiveMaps([p.I_in p.I_out]); end
        app.updateResultLabel(app.viewResult());
    end
    app.Btn_PointLog.Enable = 'on';
    app.Btn_ShowStress.Enable = 'on';
    app.Btn_ShowHysteresis.Enable = 'on';
    if ~isempty(app.ParetoWindow) && isvalid(app.ParetoWindow) && ~isempty(app.GridResults)
        index = find(all(app.GridResults.Points == [p.I_in p.I_out],2) & ...
            app.GridResults.Feasible(:) & all(isfinite(app.GridResults.Objectives),2),1);
        if isempty(index)
            app.ParetoWindow.clearSelection();
        elseif ~isequal(app.ParetoWindow.SelectedIndex,index)
            app.ParetoWindow.selectPoint(index,false);
        end
    end
end
