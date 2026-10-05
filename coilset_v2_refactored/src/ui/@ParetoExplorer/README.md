# ParetoExplorer

Questa cartella e una classe MATLAB: [`ParetoExplorer.m`](ParetoExplorer.m) dichiara proprieta, eventi, accesso ai metodi e ciclo di vita. Gli altri file `.m` sono metodi della stessa classe, non funzioni libere.

Il file della classe e anche un indice: le firme sono raggruppate per responsabilita. Per modificare un comportamento, aprire il metodo omonimo indicato qui sotto.

## Dati e selezione pubblica

Ingresso dei risultati progressivi e sincronizzazione del punto con LevelerApp.

[`updateResult.m`](updateResult.m); [`updateLimits.m`](updateLimits.m); [`selectPoint.m`](selectPoint.m); [`clearSelection.m`](clearSelection.m).

## Elenco e selezione dei campioni

Preparazione della tendina e identificazione di un campione realmente valutato.

[`refreshPointSelector.m`](refreshPointSelector.m); [`pointItems.m`](pointItems.m); [`validateSelection.m`](validateSelection.m); [`onPointSelected.m`](onPointSelected.m); [`selectFromPlot.m`](selectFromPlot.m).

## Disegno della frontiera

Limiti degli assi e aggiornamento degli oggetti grafici riutilizzati.

[`updatePlotRanges.m`](updatePlotRanges.m); [`drawPlot.m`](drawPlot.m); [`createPlotObjects.m`](createPlotObjects.m).

## Dettagli e applicazione

Valori del punto scelto e callback che applica gli intermesh alla finestra principale.

[`updateDetails.m`](updateDetails.m); [`applySelection.m`](applySelection.m); [`finishApply.m`](finishApply.m).

## Utilita grafiche statiche

Aggiornamenti elementari di visibilita, abilitazione e testo.

[`setPlotVisibility.m`](setPlotVisibility.m); [`setEnabled.m`](setEnabled.m); [`setLabelText.m`](setLabelText.m); [`waitingText.m`](waitingText.m); [`onOff.m`](onOff.m).

## Regole per gli interventi

- Conservare le firme pubbliche: LevelerApp, le altre finestre e i test le utilizzano.
- Un nuovo metodo richiede sia il file omonimo sia una firma nel blocco `methods` con l'accesso appropriato.
- Le callback continuano a passare attraverso l'istanza `app`; non trasferire le proprieta private in variabili globali.
- I calcoli fisici restano nelle funzioni di dominio; la vista li richiama e presenta i risultati.
- Avviare la versione con lo script nella radice del progetto; non aggiungere direttamente la cartella `@ParetoExplorer` al path MATLAB.
