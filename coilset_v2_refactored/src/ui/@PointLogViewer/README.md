# PointLogViewer

Questa cartella e una classe MATLAB: [`PointLogViewer.m`](PointLogViewer.m) dichiara proprieta, eventi, accesso ai metodi e ciclo di vita. Gli altri file `.m` sono metodi della stessa classe, non funzioni libere.

Il file della classe e anche un indice: le firme sono raggruppate per responsabilita. Per modificare un comportamento, aprire il metodo omonimo indicato qui sotto.

## Ingresso dati e selezione pubblica

Ricezione del manifest progressivo e scelta del punto da consultare.

[`updateManifest.m`](updateManifest.m); [`selectPoint.m`](selectPoint.m).

## Manifest e identita delle tracce

Normalizzazione, identita stabile dei campioni, cache e dati gia presenti in memoria.

[`normalizeManifest.m`](normalizeManifest.m); [`entryKey.m`](entryKey.m); [`traceIdentity.m`](traceIdentity.m); [`inMemoryTrace.m`](inMemoryTrace.m); [`liveSummary.m`](liveSummary.m).

## Elenco punti e inseguimento del run

Aggiornamento della tendina e scelta se seguire automaticamente gli ultimi campioni.

[`refreshPointSelector.m`](refreshPointSelector.m); [`selectPointFromUser.m`](selectPointFromUser.m); [`changeFollowLatest.m`](changeFollowLatest.m).

## Costruzione della finestra

Creazione delle schede, dei filtri e delle tabelle.

[`createComponents.m`](createComponents.m); [`createSummaryTab.m`](createSummaryTab.m); [`createContactTab.m`](createContactTab.m); [`createMaterialTab.m`](createMaterialTab.m); [`createCurvatureTab.m`](createCurvatureTab.m); [`createRawTab.m`](createRawTab.m); [`makeEventTable.m`](makeEventTable.m); [`makeIndexedTable.m`](makeIndexedTable.m).

## Lettura e completamento delle tracce

Caricamento delle tracce MAT, trattamento dei dati assenti e stato di attesa.

[`showEmptyManifest.m`](showEmptyManifest.m); [`readTrace.m`](readTrace.m); [`emptyTrace.m`](emptyTrace.m); [`completeTrace.m`](completeTrace.m).

## Coordinamento del disegno

Aggiornamento della sola scheda attiva, riepilogo e provenienza del risultato.

[`renderPoint.m`](renderPoint.m); [`clearHiddenEventTables.m`](clearHiddenEventTables.m); [`renderActiveTab.m`](renderActiveTab.m); [`originLabel.m`](originLabel.m); [`renderRunState.m`](renderRunState.m); [`renderSummary.m`](renderSummary.m).

## Filtri, contatti e materiale

Selezione degli eventi per ciclo, stazione e fibra; dettagli delle iterazioni.

[`rebuildContactFilters.m`](rebuildContactFilters.m); [`rebuildMaterialFilters.m`](rebuildMaterialFilters.m); [`setFilterItems.m`](setFilterItems.m); [`setTypeFilterItems.m`](setTypeFilterItems.m); [`renderContact.m`](renderContact.m); [`renderMaterial.m`](renderMaterial.m); [`showEventDetails.m`](showEventDetails.m).

## Curvatura e dati grezzi

Grafico x-curvatura, tabella numerica e vista integrale della traccia.

[`ensureCurvatureLine.m`](ensureCurvatureLine.m); [`renderCurvature.m`](renderCurvature.m); [`rawHeaderLines.m`](rawHeaderLines.m); [`renderRawHeader.m`](renderRawHeader.m); [`renderRaw.m`](renderRaw.m).

## Ricalcolo ed esportazione

Ricalcolo esplicito del campione e salvataggio di curvatura o traccia.

[`replaySelected.m`](replaySelected.m); [`exportCurvature.m`](exportCurvature.m); [`exportTrace.m`](exportTrace.m); [`defaultFilename.m`](defaultFilename.m).

## Selezione e proiezione degli eventi

Ricerca degli eventi e dei valori relativi alla fibra scelta.

[`eventIndices.m`](eventIndices.m); [`uniqueEventNumbers.m`](uniqueEventNumbers.m); [`uniqueFibers.m`](uniqueFibers.m); [`projectFiber.m`](projectFiber.m); [`fiberIDs.m`](fiberIDs.m); [`eventNumber.m`](eventNumber.m); [`filterNumber.m`](filterNumber.m); [`normalizeEvents.m`](normalizeEvents.m).

## Presentazione dei valori nelle tabelle

Colonne scalari separate, espansione degli array, unita e formattazione.

[`populateEventTable.m`](populateEventTable.m); [`isDisplayScalar.m`](isDisplayScalar.m); [`scalarCell.m`](scalarCell.m); [`numericCell.m`](numericCell.m); [`flattenField.m`](flattenField.m); [`fieldUnit.m`](fieldUnit.m); [`arrayIndex.m`](arrayIndex.m); [`eventDetails.m`](eventDetails.m); [`valueText.m`](valueText.m).

## Utilita di conversione

Accesso difensivo ai campi, conversioni di testo e riconoscimento dei percorsi.

[`field.m`](field.m); [`asChar.m`](asChar.m); [`onOff.m`](onOff.m); [`onOffText.m`](onOffText.m); [`isAbsolutePath.m`](isAbsolutePath.m).

## Regole per gli interventi

- Conservare le firme pubbliche: LevelerApp, le altre finestre e i test le utilizzano.
- Un nuovo metodo richiede sia il file omonimo sia una firma nel blocco `methods` con l'accesso appropriato.
- Le callback continuano a passare attraverso l'istanza `app`; non trasferire le proprieta private in variabili globali.
- I calcoli fisici restano nelle funzioni di dominio; la vista li richiama e presenta i risultati.
- Avviare la versione con lo script nella radice del progetto; non aggiungere direttamente la cartella `@PointLogViewer` al path MATLAB.
