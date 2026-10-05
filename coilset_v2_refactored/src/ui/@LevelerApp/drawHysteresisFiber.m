function drawHysteresisFiber(app)
%DRAWHYSTERESISFIBER Disegna il ciclo sforzo-deformazione della fibra selezionata.
    d = app.CurrentDetailData;
    if isempty(d), return; end
    ax = app.HysteresisAxes;
    [~,index] = min(abs(d.z-app.HysteresisSlider.Value));
    z = d.z(index);
    strain = d.Axial_Strain_History-z*(d.Kappa-d.Initial_Kappa);
    stress = d.Stress_History(:,index);
    h = app.HysteresisGraphics;
    if isempty(h) || numel(h.Rolls)~=d.p.N || ~isgraphics(h.Line)
        cla(ax); hold(ax,'on'); grid(ax,'on');
        h.Line = plot(ax,NaN,NaN,'b-','LineWidth',1.5);
        h.Rolls = gobjects(1,d.p.N);
        h.Labels = gobjects(1,d.p.N);
        for k = 1:d.p.N
            h.Rolls(k) = plot(ax,NaN,NaN,'ro','MarkerFaceColor','r');
            h.Labels(k) = text(ax,0,0,sprintf(' R%d',k));
        end
        xlabel(ax,'Strain increment from input state [-]'); ylabel(ax,'Stress [MPa]');
        hold(ax,'off');
        app.HysteresisGraphics = h;
    end
    set(h.Line,'XData',strain,'YData',stress);
    for k = 1:d.p.N
        [~,peak] = min(abs(d.x-d.Machine.Xc(k)));
        set(h.Rolls(k),'XData',strain(peak),'YData',stress(peak));
        h.Labels(k).Position = [strain(peak) stress(peak) 0];
    end
    title(ax,sprintf('IN %.4g mm | OUT %.4g mm | Fiber z = %.3g mm', ...
        d.p.I_in,d.p.I_out,z));
    app.HysteresisLabel.Text = sprintf('Fiber position: %.4g mm',z);
end
