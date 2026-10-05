function drawObjectiveMaps(app, selected)
%DRAWOBJECTIVEMAPS Disegna le due mappe obiettivo e i marker di selezione o esclusione.
    r = app.GridResults;
    % Solo i nodi gia valutati hanno un motivo di esclusione.
    evaluated = min([numel(r.Fail), numel(r.Status), r.GridEvaluationCount]);
    stressLimit = false(size(r.Fail));
    notConverged = false(size(r.Fail));
    otherFailure = false(size(r.Fail));
    failed = r.Fail(1:evaluated);
    failed = failed(:);
    aboveRm = strcmp(r.Status(1:evaluated),'stress_limit');
    aboveRm = aboveRm(:);
    noConvergence = strcmp(r.Status(1:evaluated),'not_converged');
    noConvergence = noConvergence(:);
    stressLimit(1:evaluated) = failed & aboveRm;
    notConverged(1:evaluated) = failed & noConvergence;
    otherFailure(1:evaluated) = failed & ~aboveRm & ~noConvergence;
    drawMap(app.Ax_StressMap,r.S,'Residual stress RMS [MPa]',1);
    drawMap(app.Ax_CurvMap,abs(r.C)*1000,'Final |curvature| [1/m]',2);
    function drawMap(ax, values, label, slot)
        h = app.MapGraphics{slot};
        if isempty(h) || ~isgraphics(h.Grid)
            cla(ax); hold(ax,'on'); grid(ax,'on');
            h.Surface = gobjects(0); h.Kind = ''; h.Colorbar = gobjects(0);
            h.Grid = plot(ax,NaN,NaN,'k.','MarkerSize',4,'HitTest','off');
            h.Stress = plot(ax,NaN,NaN,'kx','MarkerSize',7,'HitTest','off');
            h.Convergence = plot(ax,NaN,NaN,'^','Color',[0.85 0.2 0], ...
                'MarkerSize',7,'LineWidth',1.3,'HitTest','off');
            h.Other = plot(ax,NaN,NaN,'o','Color',[0.65 0 0.65], ...
                'MarkerSize',7,'LineWidth',1.3,'HitTest','off');
            h.Pareto = plot(ax,NaN,NaN,'wo','MarkerEdgeColor',[0 0.4 0], ...
                'MarkerFaceColor','w','MarkerSize',6,'HitTest','off');
            h.Selected = plot(ax,NaN,NaN,'rp','MarkerFaceColor','r', ...
                'MarkerSize',13,'HitTest','off');
            xlabel(ax,'Intermesh IN [mm]'); ylabel(ax,'Intermesh OUT [mm]');
            xlim(ax,[min(r.X(:)) max(r.X(:))]); ylim(ax,[min(r.Y(:)) max(r.Y(:))]);
            colormap(ax,'parula'); hold(ax,'off');
            ax.ButtonDownFcn = @(~,event) app.onMapClick(event);
        end
        values(r.Fail) = NaN;
        finiteValues = values(isfinite(values));
        if ~isempty(finiteValues)
            finite = isfinite(values);
            cells = finite(1:end-1,1:end-1) & finite(2:end,1:end-1) & ...
                finite(1:end-1,2:end) & finite(2:end,2:end);
            liveMap = isfield(r,'IsPartial') && r.IsPartial;
            useContour = ~liveMap && max(finiteValues)-min(finiteValues)>1e-12 && any(cells,'all');
            if liveMap
                kind = 'image';
            elseif useContour
                kind = 'contour';
            else
                kind = 'scatter';
            end
            if ~strcmp(kind,h.Kind) || ~isgraphics(h.Surface)
                if isgraphics(h.Surface), delete(h.Surface); end
                hold(ax,'on');
                if liveMap
                    % Nel run ogni cella mostra il suo campione reale.
                    % Le celle non calcolate restano trasparenti: si
                    % aggiorna una texture, senza rifare i contorni.
                    h.Surface = image(ax,'XData',[r.X(1,1) r.X(1,end)], ...
                        'YData',[r.Y(1,1) r.Y(end,1)],'CData',values, ...
                        'CDataMapping','scaled','AlphaData',isfinite(values), ...
                        'AlphaDataMapping','none','HitTest','off');
                elseif useContour
                    [~,h.Surface] = contourf(ax,r.X,r.Y,values,20, ...
                        'LineStyle','none','HitTest','off');
                else
                    h.Surface = scatter(ax,r.X(:),r.Y(:),24,values(:), ...
                        'filled','HitTest','off');
                end
                hold(ax,'off');
                uistack(h.Surface,'bottom');
                h.Kind = kind;
            elseif liveMap
                if ~isequaln(h.Surface.CData,values)
                    set(h.Surface,'CData',values,'AlphaData',isfinite(values));
                end
            elseif useContour
                if ~isequaln(h.Surface.ZData,values)
                    h.Surface.ZData = values;
                    h.Surface.LevelList = linspace(min(finiteValues),max(finiteValues),20);
                end
            else
                if ~isequaln(h.Surface.CData,values(:)), h.Surface.CData = values(:); end
            end
            h.Surface.Visible = 'on';
            if isempty(h.Colorbar) || ~isgraphics(h.Colorbar)
                h.Colorbar = colorbar(ax);
            end
            h.Colorbar.Visible = 'on';
        else
            if isgraphics(h.Surface), h.Surface.Visible = 'off'; end
            if isgraphics(h.Colorbar), h.Colorbar.Visible = 'off'; end
        end
        updateLine(h.Grid,r.X(1:evaluated),r.Y(1:evaluated),'');
        updateLine(h.Stress,r.X(stressLimit),r.Y(stressLimit),'OptimizationStressLimit');
        updateLine(h.Convergence,r.X(notConverged),r.Y(notConverged),'OptimizationNotConverged');
        updateLine(h.Other,r.X(otherFailure),r.Y(otherFailure),'OptimizationOtherFailure');
        points = zeros(0,2);
        if ~isempty(r.ParetoIndices)
            points = r.Points(r.ParetoIndices,:);
        end
        updateLine(h.Pareto,points(:,1),points(:,2),'OptimizationParetoMarkers');
        h.Pareto.Visible = matlab.lang.OnOffSwitchState(app.Check_ShowParetoMarkers.Value);
        if isempty(selected)
            updateLine(h.Selected,[],[],'OptimizationSelection');
        else
            updateLine(h.Selected,selected(1),selected(2),'OptimizationSelection');
        end
        if isfield(r,'IsPartial') && r.IsPartial
            label = sprintf('%s | partial: %d points',label,r.EvaluationCount);
        end
        if ~strcmp(ax.Title.String,label), ax.Title.String = label; end
        app.MapGraphics{slot} = h;
    end
    function updateLine(line,x,y,tag)
        x = x(:)'; y = y(:)';
        if ~isequaln(line.XData,x) || ~isequaln(line.YData,y)
            set(line,'XData',x,'YData',y);
        end
        if isempty(x), tag = ''; end
        if ~strcmp(line.Tag,tag), line.Tag = tag; end
    end
end
