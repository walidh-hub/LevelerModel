function refreshStressWindow(app)
%REFRESHSTRESSWINDOW Aggiorna i profili di tensione e le fibre plasticizzate per ogni rullo.
    d = app.CurrentDetailData;
    if isempty(d)
        if isempty(findall(app.StressWindow,'Tag','StressWaiting'))
            delete(app.StressWindow.Children);
            app.StressAxes = gobjects(0);
            app.StressLayout = gobjects(0);
            waiting = uigridlayout(app.StressWindow,[1 1]);
            uilabel(waiting,'Text','Waiting for a completed simulation point.', ...
                'HorizontalAlignment','center','Tag','StressWaiting');
        end
        return;
    end
    d = completeRollStressData(d,d.p);
    app.CurrentDetailData = d;
    if ~isempty(app.LastEvaluationData) && isequal(app.LastEvaluationData.p,d.p)
        app.LastEvaluationData = d;
    end
    % Nel run N non cambia: gli stessi assi e le stesse linee ricevono
    % i nuovi array. Ricreiamo il layout solo se cambia la macchina.
    if numel(app.StressAxes)~=d.p.N+1 || ~all(isgraphics(app.StressAxes))
        delete(app.StressWindow.Children);
        app.StressLayout = tiledlayout(app.StressWindow,'flow', ...
            'Padding','compact','TileSpacing','compact');
        app.StressAxes = gobjects(1,d.p.N+1);
        for k = 1:d.p.N
            ax = nexttile(app.StressLayout);
            app.StressAxes(k) = ax;
            hold(ax,'on'); grid(ax,'on');
            plot(ax,NaN,NaN,'--','Color',[0.5 0.5 0.5], ...
                'Tag','LoadedStressProfile');
            plot(ax,NaN,NaN,'b.-','Tag','RollResidualStressProfile');
            plot(ax,NaN,NaN,'r.','Tag','YieldedFibers');
            xline(ax,0,'k-');
            title(ax,sprintf('Roller %d',k));
            xlabel(ax,'Stress [MPa]'); ylabel(ax,'z [mm]');
            hold(ax,'off');
        end
        ax = nexttile(app.StressLayout);
        app.StressAxes(end) = ax;
        ax.Tag = 'ExitResidualStress';
        plot(ax,NaN,NaN,'b.-','Tag','ExitResidualStressProfile');
        grid(ax,'on'); title(ax,'Exit - residual stress');
        xlabel(ax,'Stress [MPa]'); ylabel(ax,'z [mm]');
    end
    title(app.StressLayout,sprintf('IN %.4g mm | OUT %.4g mm',d.p.I_in,d.p.I_out));
    % Il kernel campiona tutti e tre i dati del rullo nello stesso
    % punto: contatto effettivo, oppure centro se non e' attivo.
    loadedStress = d.Roll_Loaded_Stress;
    limit = max(10,1.1*max(abs([loadedStress(:);d.Roll_Residuals(:);d.Sigma_Res(:)])));
    for k = 1:d.p.N
        ax = app.StressAxes(k);
        set(findall(ax,'Tag','LoadedStressProfile'), ...
            'XData',loadedStress(:,k),'YData',d.z);
        set(findall(ax,'Tag','RollResidualStressProfile'), ...
            'XData',d.Roll_Residuals(:,k),'YData',d.z);
        yielded = d.Yield_Rolls(:,k)>0;
        set(findall(ax,'Tag','YieldedFibers'), ...
            'XData',loadedStress(yielded,k),'YData',d.z(yielded));
        xlim(ax,[-limit limit]); ylim(ax,[-d.p.t/2 d.p.t/2]);
    end
    ax = app.StressAxes(end);
    set(findall(ax,'Tag','ExitResidualStressProfile'), ...
        'XData',d.Sigma_Res,'YData',d.z);
    xlim(ax,[-limit limit]); ylim(ax,[-d.p.t/2 d.p.t/2]);
end
