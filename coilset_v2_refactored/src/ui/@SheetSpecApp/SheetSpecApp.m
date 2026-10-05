classdef SheetSpecApp < matlab.apps.AppBase
    %SHEETSPECAPP Lamiera libera: forma, tensioni residue e memoria distinte.
    %   I profili di stato caricati rimangono autorevoli. Modificare materiale,
    %   geometria o tensioni non cancella la memoria plastica: serve RESET.
    %   Le API pubbliche permettono verifiche reali con finestre nascoste.

    properties (Access = public)
        ControlFigure
        GraphFigure
        GridControls
        GridGraphs
        Pnl_Mat
        Pnl_Long
        Edit_E
        Edit_Sy
        Edit_Rm
        Edit_t
        Edit_W
        Drop_Model
        Edit_Hiso
        Edit_Hkin
        Edit_K_hol
        Edit_n_hol
        Lbl_MaterialNote
        Edit_K0_Min
        Edit_K0_Max
        Edit_K0_Val
        Sld_K0
        Drop_Profile
        Edit_A2
        Edit_A3
        Edit_A4
        Drop_Source
        Drop_Process
        Drop_Memory
        Edit_Notes
        Ax_Mat
        Ax_SigL
        Ax_Coilset
        Lbl_Summary
        Lbl_Validation
        Lbl_Memory
        Btn_Load
        Btn_Import
        Btn_Release
        Btn_Assume
        Btn_Reset
        Btn_Save
    end

    properties (Access = private)
        ReferenceSheet
    end

    events
        % Emesso anche quando i controlli sono invalidi: il ricevente deve
        % leggere getSheet() e gestire l'errore, senza usare dati precedenti.
        SheetChanged
    end

    % MANUTENZIONE: proprieta, eventi e ciclo di vita sono definiti qui.
    % Ogni altro metodo e nel file omonimo di questa cartella @SheetSpecApp.
    % README.md contiene la mappa per responsabilita.

    methods (Access = public)
        % Ciclo di vita della finestra
        function app = SheetSpecApp(Sheet, visibility)
            if nargin < 1, Sheet = normalizeSheet(); end
            if nargin < 2, visibility = 'on'; end
            Sheet = normalizeSheet(Sheet);
            app.createComponents();
            app.setSheet(Sheet);
            app.ControlFigure.Visible = visibility;
            app.GraphFigure.Visible = visibility;
        end

        function delete(app)
            if ~isempty(app.GraphFigure) && isvalid(app.GraphFigure), delete(app.GraphFigure); end
            if ~isempty(app.ControlFigure) && isvalid(app.ControlFigure), delete(app.ControlFigure); end
        end

        % Dati della lamiera e collegamento Live
        Sheet = getSheet(app)
        setSheet(app, Sheet)

        % File e stato iniziale
        loadSheet(app, filename)
        saveSheet(app, filename)
        importProfile(app, samples)
        assumeProfile(app, coefficients)
        releaseInitialState(app)
        resetMemory(app)

        % Grafici e validazione a video
        valid = updatePlots(app)

    end

    methods (Access = private)
        % Dati della lamiera e collegamento Live
        Sheet = readControls(app, generateProfile)
        updateControlState(app)

        % Costruzione dei controlli
        createComponents(app)
        field = numericField(app, parent, label, value, positive)
        field = signedField(app, parent, label)
        createSmartSlider(app, parent)
        setSliderValue(app, value)

        % Azioni utente
        onSliderChange(app, value)
        onLimitsChange(app)
        onInputChange(app)
        onProfileChange(app)
        onSave(app)
        onLoad(app)
        onImport(app)
        onRelease(app)
        onAssume(app)
        onReset(app)

        % Grafici e validazione a video
        updateMaterialPlot(app, material)
        updateCoilsetPlot(app, curvature)

    end
end
