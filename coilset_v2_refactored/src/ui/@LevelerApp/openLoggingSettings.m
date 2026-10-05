function openLoggingSettings(app)
%OPENLOGGINGSETTINGS Configura destinazione, campionamento e dettaglio del log.
    if app.IsRunning, return; end
    current = normalizeLoggingOptions(app.LoggingOptions);
    d = uifigure('Name','Logging Settings','Position',[500 180 620 570], ...
        'WindowStyle','modal');
    gl = uigridlayout(d,[12 2]);
    gl.ColumnWidth = {240,'1x'};
    gl.RowHeight = {34,34,34,34,34,34,34,34,34,34,'1x',42};
    enabled = uicheckbox(gl,'Text','Enable calculation log', ...
        'Value',current.Enabled,'Tag','LogEnabled', ...
        'ValueChangedFcn',@toggleFields);
    enabled.Layout.Row = 1; enabled.Layout.Column = [1 2];
    label('Log folder',2);
    folder = uieditfield(gl,'text','Value',current.Folder,'Tag','LogFolder');
    folder.Layout.Row = 2; folder.Layout.Column = 2;
    browse = uibutton(gl,'Text','Choose folder...', ...
        'ButtonPushedFcn',@chooseFolder);
    browse.Layout.Row = 3; browse.Layout.Column = [1 2];
    label('Verbosity',4);
    level = uidropdown(gl,'Items',{'results','evaluations', ...
        'diagnostics','full','custom'},'Value',current.Level, ...
        'Tag','LogLevel','ValueChangedFcn',@toggleFields);
    level.Layout.Row = 4; level.Layout.Column = 2;
    label('Every N optimization evaluations',5);
    everyN = uieditfield(gl,'numeric','Value',current.EveryN, ...
        'Limits',[1 Inf],'RoundFractionalValues','on','Tag','LogEveryN');
    everyN.Layout.Row = 5; everyN.Layout.Column = 2;
    label('Maximum detailed trace [MB]',6);
    maxMB = uieditfield(gl,'numeric','Value',current.MaxDetailMB, ...
        'Limits',[1 Inf],'Tag','LogMaxDetailMB');
    maxMB.Layout.Row = 6; maxMB.Layout.Column = 2;
    contact = flag('Contact search and QP iterations',7, ...
        current.TraceContact,'LogContact');
    material = flag('Material return mapping',8, ...
        current.TraceMaterial,'LogMaterial');
    unloading = flag('Initial/final unloading',9, ...
        current.TraceUnloading,'LogUnloading');
    gradient = flag('Optimization gradient steps',10, ...
        current.TraceGradient,'LogGradient');
    note = uilabel(gl,'WordWrap','on','VerticalAlignment','top', ...
        'Text',['Every point keeps its result and full x-curvature array. ' ...
            'Every N samples detailed solver steps; manual calculations are ' ...
            'always recorded. Failed points are indexed even when unsampled.']);
    note.Layout.Row = 11; note.Layout.Column = [1 2];
    cancel = uibutton(gl,'Text','Cancel','ButtonPushedFcn',@(~,~) delete(d));
    cancel.Layout.Row = 12; cancel.Layout.Column = 1;
    apply = uibutton(gl,'Text','Apply','ButtonPushedFcn',@applySettings);
    apply.Layout.Row = 12; apply.Layout.Column = 2;
    toggleFields();

    function label(text,row)
        control = uilabel(gl,'Text',text);
        control.Layout.Row = row; control.Layout.Column = 1;
    end
    function control = flag(text,row,value,tag)
        control = uicheckbox(gl,'Text',text,'Value',value,'Tag',tag);
        control.Layout.Row = row; control.Layout.Column = [1 2];
    end
    function chooseFolder(~,~)
        chosen = uigetdir(folder.Value,'Choose calculation log folder');
        if ~isequal(chosen,0), folder.Value = chosen; end
    end
    function toggleFields(~,~)
        state = 'off';
        if enabled.Value, state = 'on'; end
        folder.Enable = state; browse.Enable = state;
        level.Enable = state; maxMB.Enable = state;
        everyN.Enable = 'off';
        if enabled.Value && ~ismember(level.Value,{'results','full'})
            everyN.Enable = 'on';
        end
        categoryState = 'off';
        if enabled.Value && strcmp(level.Value,'custom')
            categoryState = 'on';
        end
        for control = [contact material unloading gradient]
            control.Enable = categoryState;
        end
    end
    function applySettings(~,~)
        selection = struct('Enabled',enabled.Value,'Folder',folder.Value, ...
            'Level',level.Value,'EveryN',everyN.Value, ...
            'MaxDetailMB',maxMB.Value, ...
            'TraceContact',contact.Value,'TraceMaterial',material.Value, ...
            'TraceUnloading',unloading.Value,'TraceGradient',gradient.Value);
        if strcmp(level.Value,'full') || strcmp(level.Value,'diagnostics')
            selection.TraceContact = true;
            selection.TraceMaterial = true;
            selection.TraceUnloading = true;
            selection.TraceGradient = true;
        elseif ismember(level.Value,{'results','evaluations'})
            selection.TraceContact = false;
            selection.TraceMaterial = false;
            selection.TraceUnloading = false;
            selection.TraceGradient = false;
        end
        if strcmp(level.Value,'full'), selection.EveryN = 1; end
        try
            app.LoggingOptions = normalizeLoggingOptions(selection);
            delete(d);
        catch exception
            uialert(d,exception.message,'Invalid logging settings');
        end
    end
end
