function drawDetailPlots(app)
%DRAWDETAILPLOTS Aggiorna geometria, contatti, curvatura e penetrazione plastica.
    d = app.CurrentDetailData; p = d.p;
    ax = app.Ax_Machine;
    h = app.DetailPlotGraphics;
    if isempty(h) || numel(h.Rollers)~=p.N || ~isgraphics(h.Sheet)
        cla(ax); hold(ax,'on'); grid(ax,'on'); axis(ax,'equal');
        h.Sheet = patch(ax,'XData',NaN,'YData',NaN, ...
            'FaceColor',[0.4 0.7 1],'EdgeColor','b','FaceAlpha',0.8);
        h.Rollers = gobjects(1,p.N);
        h.Angles = gobjects(1,p.N);
        for k = 1:p.N
            h.Rollers(k) = patch(ax,'XData',NaN,'YData',NaN, ...
                'FaceColor',[0.85 0.85 0.85],'EdgeColor','k');
        end
        h.Contacts = plot(ax,NaN,NaN,'ro','MarkerFaceColor','r');
        for k = 1:p.N
            h.Angles(k) = text(ax,0,0,'','HorizontalAlignment','center', ...
                'Color','r','FontSize',8,'Visible','off');
        end
        h.Clamps = gobjects(1,2);
        h.ClampPoints = gobjects(1,2);
        h.ClampLabels = gobjects(1,2);
        for k = 1:2
            h.Clamps(k) = plot(ax,NaN,NaN,'k-','LineWidth',4,'Tag','SheetClamp');
            h.ClampPoints(k) = plot(ax,NaN,NaN,'ks','MarkerFaceColor','k', ...
                'MarkerSize',5,'Tag','SheetClampPoint');
            h.ClampLabels(k) = text(ax,0,0,'','HorizontalAlignment','center');
        end
        xlabel(ax,'Length [mm]'); ylabel(ax,'Height [mm]'); hold(ax,'off');
        curveAx = app.Ax_Curvature;
        cla(curveAx); hold(curveAx,'on'); grid(curveAx,'on');
        h.CurveArea = area(curveAx,NaN,NaN,'FaceColor','c', ...
            'FaceAlpha',0.2,'EdgeColor','none');
        h.CurveLine = plot(curveAx,NaN,NaN,'b-','LineWidth',1.5);
        yline(curveAx,0,'k-');
        h.FreeCurvature = yline(curveAx,0,'r--','');
        title(curveAx,'Clamped path curvature');
        ylabel(curveAx,'Curvature [1/m]'); xlabel(curveAx,'Position [mm]');
        hold(curveAx,'off');
        plasticAx = app.Ax_Plastic;
        cla(plasticAx); hold(plasticAx,'on'); grid(plasticAx,'on');
        h.Plastic = area(plasticAx,NaN,NaN,'FaceColor',[1 0.5 0.2],'FaceAlpha',0.4);
        yline(plasticAx,80,'g--','Reference 80%');
        title(plasticAx,'Plastic penetration'); ylabel(plasticAx,'Yielded layers [%]');
        xlabel(plasticAx,'Position [mm]'); ylim(plasticAx,[0 100]); hold(plasticAx,'off');
        app.DetailPlotGraphics = h;
    end
    % Le deformate sono gia integrate nel kernel: nessun secondo
    % calcolo geometrico e nessuna ricostruzione degli assi nel run.
    x = vertcat(d.Segments.x_global);
    y = vertcat(d.Segments.Deflection);
    set(h.Sheet,'XData',[x;flipud(x)],'YData',[y+p.t/2;flipud(y-p.t/2)]);
    angle = linspace(0,2*pi,80);
    for k = 1:p.N
        set(h.Rollers(k),'XData',d.Machine.Xc(k)+p.R*cos(angle), ...
            'YData',d.Machine.Yc(k)+p.R*sin(angle));
        if d.Machine.Active(k)
            contactX = d.Machine.Contact_X(k);
            contactY = d.Machine.Contact_Y(k);
            set(h.Angles(k),'Position',[contactX contactY+(-1)^(k+1)*p.R/2 0], ...
                'String',sprintf('%.4f rad',atan(d.Machine.Contact_Slope(k))), ...
                'Visible','on');
        else
            h.Angles(k).Visible = 'off';
        end
    end
    active = d.Machine.Active;
    set(h.Contacts,'XData',d.Machine.Contact_X(active), ...
        'YData',d.Machine.Contact_Y(active),'Tag','RollContact');
    % Gli estremi della linea sono incastrati: la curva del kernel
    % arriva ai due riferimenti con quota e pendenza nulle.
    clampHalfHeight = max(p.t,0.12*p.R);
    ends = [x(1) x(end)];
    lengths = [p.L_before p.L_after];
    names = {'L_{in}','L_{out}'};
    for k = 1:2
        set(h.Clamps(k),'XData',[ends(k) ends(k)], ...
            'YData',[-clampHalfHeight clampHalfHeight]);
        set(h.ClampPoints(k),'XData',ends(k),'YData',0);
        set(h.ClampLabels(k),'Position',[ends(k) -clampHalfHeight-0.12*p.R 0], ...
            'String',sprintf('%s = %.4g mm',names{k},lengths(k)));
    end
    if ~d.Metrics.Contact_Feasible
        title(ax,'Roll contact geometry not admissible');
    elseif d.Metrics.No_Contact
        title(ax,'Clamped path - no roll contact');
    else
        title(ax,'Clamped machine geometry and roll contacts');
    end
    xlim(ax,[min(x)-0.2*p.P max(x)+0.2*p.P]);
    ylim(ax,[min([y-p.t/2;d.Machine.Yc-1.1*p.R]) ...
        max([y+p.t/2;d.Machine.Yc+1.1*p.R])]);
    ax = app.Ax_Curvature;
    set(h.CurveArea,'XData',d.x,'YData',d.Kappa*1000);
    set(h.CurveLine,'XData',d.x,'YData',d.Kappa*1000);
    h.FreeCurvature.Value = d.Curvature*1000;
    h.FreeCurvature.Label = sprintf('Free after release %.4g 1/m',d.Curvature*1000);
    xlim(ax,[min(d.x) max(d.x)]);
    ax = app.Ax_Plastic;
    set(h.Plastic,'XData',d.x,'YData',d.Plastic_Profile);
    xlim(ax,[min(d.x) max(d.x)]);
end
