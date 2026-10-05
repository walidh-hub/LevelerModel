function sheet = reviewLegacySheet(app, sheet)
%REVIEWLEGACYSHEET Gestisce l approvazione del rilascio libero per lamiere precedenti.
    % Prepariamo il risultato prima della scelta: la conversione
    % cambia lo stato fisico e non equivale a cambiare etichetta.
    released = releaseSheetState(sheet);
    before = diagnoseInitialStress(sheet.State.Sigma_Res,sheet.Geo.t,sheet.Geo.W);
    after = diagnoseInitialStress(released.State.Sigma_Res,released.Geo.t,released.Geo.W);
    message = sprintf(['This file contains an initial force or bending moment.\n' ...
        'A free release would change:\nK0: %.5g -> %.5g 1/m\n' ...
        'RMS: %.5g -> %.5g MPa\n\n' ...
        'Apply the released state, or open the sheet editor to define a residual profile. ' ...
        'The original file will not be overwritten.'], ...
        sheet.Defects.K0_Geo*1000,released.Defects.K0_Geo*1000,before.RMS,after.RMS);
    choice = uiconfirm(app.UIFigure,message,'Initial state needs review', ...
        'Options',{'Apply free state','Open sheet editor','Cancel'}, ...
        'DefaultOption',2,'CancelOption',3);
    if strcmp(choice,'Apply free state')
        sheet = released;
    elseif strcmp(choice,'Open sheet editor')
        SheetSpecApp(sheet);
        sheet = [];
    else
        sheet = [];
    end
end
