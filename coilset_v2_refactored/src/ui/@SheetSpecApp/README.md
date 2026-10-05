# SheetSpecApp

Questa cartella e una classe MATLAB: [`SheetSpecApp.m`](SheetSpecApp.m) dichiara proprieta, eventi, accesso ai metodi e ciclo di vita. Gli altri file `.m` sono metodi della stessa classe, non funzioni libere.

Il file della classe e anche un indice: le firme sono raggruppate per responsabilita. Per modificare un comportamento, aprire il metodo omonimo indicato qui sotto.

## Dati della lamiera e collegamento Live

Lettura e applicazione dei controlli; la notifica SheetChanged rimane nella classe.

[`getSheet.m`](getSheet.m); [`setSheet.m`](setSheet.m); [`readControls.m`](readControls.m); [`updateControlState.m`](updateControlState.m).

## File e stato iniziale

Caricamento, salvataggio, profili residui e gestione esplicita della memoria plastica.

[`loadSheet.m`](loadSheet.m); [`saveSheet.m`](saveSheet.m); [`importProfile.m`](importProfile.m); [`assumeProfile.m`](assumeProfile.m); [`releaseInitialState.m`](releaseInitialState.m); [`resetMemory.m`](resetMemory.m).

## Costruzione dei controlli

Creazione delle finestre, campi numerici e cursore del coilset.

[`createComponents.m`](createComponents.m); [`numericField.m`](numericField.m); [`signedField.m`](signedField.m); [`createSmartSlider.m`](createSmartSlider.m); [`setSliderValue.m`](setSliderValue.m).

## Azioni utente

Callback dei controlli: acquisiscono gli input e delegano alle funzioni di stato o di disegno.

[`onSliderChange.m`](onSliderChange.m); [`onLimitsChange.m`](onLimitsChange.m); [`onInputChange.m`](onInputChange.m); [`onProfileChange.m`](onProfileChange.m); [`onSave.m`](onSave.m); [`onLoad.m`](onLoad.m); [`onImport.m`](onImport.m); [`onRelease.m`](onRelease.m); [`onAssume.m`](onAssume.m); [`onReset.m`](onReset.m).

## Grafici e validazione a video

Anteprime dello stato iniziale e della legge del materiale; aggiornamento del riepilogo.

[`updatePlots.m`](updatePlots.m); [`updateMaterialPlot.m`](updateMaterialPlot.m); [`updateCoilsetPlot.m`](updateCoilsetPlot.m).

## Regole per gli interventi

- Conservare le firme pubbliche: LevelerApp, le altre finestre e i test le utilizzano.
- Un nuovo metodo richiede sia il file omonimo sia una firma nel blocco `methods` con l'accesso appropriato.
- Le callback continuano a passare attraverso l'istanza `app`; non trasferire le proprieta private in variabili globali.
- I calcoli fisici restano nelle funzioni di dominio; la vista li richiama e presenta i risultati.
- Avviare la versione con lo script nella radice del progetto; non aggiungere direttamente la cartella `@SheetSpecApp` al path MATLAB.
