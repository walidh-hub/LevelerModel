# LevelerApp: guida alla manutenzione

Questa cartella contiene la finestra di processo della versione 2. La classe
raccoglie gli input, avvia il calcolo e presenta i risultati. Le leggi del
materiale, il contatto e la ricerca dei punti ottimali rimangono nei rispettivi
moduli di calcolo.

Aprire prima [LevelerApp.m](LevelerApp.m): contiene le proprietà, il costruttore,
la chiusura dell'app e l'elenco dei metodi raggruppati per responsabilità.
Ogni metodo dichiarato ha un file omonimo nella stessa cartella. È il formato
MATLAB delle classi con metodi esterni: i metodi privati restano privati e
continuano ad accedere allo stesso oggetto `app`.

Il bootstrap del progetto aggiunge `src/ui` al path. Non aggiungere direttamente
la cartella `@LevelerApp` al path e non avviare questi metodi come funzioni isolate.

## Dove intervenire

- **Aggiungere un controllo nella schermata principale:**
  [createComponents.m](createComponents.m). Se rappresenta un input di macchina,
  seguirne il passaggio in [readParameters.m](readParameters.m); considerare anche
  [saveSession.m](saveSession.m) e [loadSession.m](loadSession.m).
- **Modificare Simulation Settings:** [prepareAnalysis.m](prepareAnalysis.m).
  Qui i controlli producono la struttura `options` passata all'ottimizzatore.
- **Modificare avvio, avanzamento o annullamento del run:**
  [runOptimization.m](runOptimization.m), [finishCalculation.m](finishCalculation.m)
  e [closeProgress.m](closeProgress.m).
- **Modificare il collegamento Live:** [ConnectLiveSheet.m](ConnectLiveSheet.m),
  [refreshLiveSheet.m](refreshLiveSheet.m) e
  [onLiveSheetChanged.m](onLiveSheetChanged.m).
- **Modificare frequenza e costo degli aggiornamenti:**
  [publishResultViews.m](publishResultViews.m) e `../viewRefreshDue.m`.
  Mappe/Pareto e dettagli hanno due ritmi separati.
- **Modificare la selezione e la sincronizzazione di un punto:**
  [selectIntermesh.m](selectIntermesh.m) e [displayPoint.m](displayPoint.m).
- **Modificare l'aspetto dei grafici:**
  [drawObjectiveMaps.m](drawObjectiveMaps.m), [drawDetailPlots.m](drawDetailPlots.m),
  [refreshStressWindow.m](refreshStressWindow.m) o
  [drawHysteresisFiber.m](drawHysteresisFiber.m).
- **Modificare registrazione e consultazione dei calcoli:**
  [openLoggingSettings.m](openLoggingSettings.m),
  [pointLogManifest.m](pointLogManifest.m) e [replayPoint.m](replayPoint.m).

## Flusso dei dati

1. `setSheet` oppure `refreshLiveSheet` acquisisce una copia valida della lamiera.
2. `readParameters` combina quella copia con geometria e intermesh della macchina.
3. `selectIntermesh` chiama il kernel per un punto; `runOptimization` coordina
   l'ottimizzatore e conserva i dati pubblicati dalle sue callback.
4. `GridResults` conserva l'insieme dei punti, mentre `CurrentDetailData` conserva
   il punto effettivamente visualizzato. `PendingDetailData` è il candidato più
   recente che potrà sostituirlo quando è attivo “Follow latest evaluated point”.
5. `publishResultViews` decide quando aggiornare le viste. `displayPoint`
   mantiene coerenti controlli IN/OUT, selezione Pareto e grafici di dettaglio.
6. `finishCalculation` riabilita i controlli e applica un eventuale cambiamento
   Live arrivato mentre il run usava lo snapshot iniziale.

Le callback annidate di `runOptimization`, `prepareAnalysis`,
`openLoggingSettings` e `createComponents` restano dentro i rispettivi file:
condividono variabili locali e durata della finestra o del run. Spostarle richiede
una revisione esplicita di quelle dipendenze.

## Indice completo dei metodi

### API pubblica

- `LevelerApp.m`: costruttore, proprietà, accessi e distruttore `delete`.
- `ConnectLiveSheet.m`: connessione a SheetSpecApp e ascolto degli eventi.
- `disconnectLiveSheet.m`: disconnessione con conservazione dell'ultima copia valida.
- `setSheet.m`: validazione e applicazione di una lamiera caricata.
- `runOptimization.m`: run completo, progresso, callback, log e annullamento.
- `selectIntermesh.m`: calcolo o riuso di un punto scelto.
- `openPareto.m`: apertura e aggiornamento della finestra Pareto.
- `saveSession.m`: scrittura di input, risultati e log portabili.
- `exportExitSheet.m`: esportazione della lamiera residua in uscita.
- `loadSession.m`: lettura, validazione e ripristino della sessione.

### Input e Live

- `readParameters.m`: conversione degli input UI nei parametri del kernel.
- `loadSheet.m`: scelta e caricamento di un file `.sheet`.
- `reviewLegacySheet.m`: revisione degli stati iniziali dei file precedenti.
- `requireFreeSheet.m`: verifica del riferimento libero della lamiera iniziale.
- `applySheetSnapshot.m`: applicazione di una copia e invalidazione dei risultati.
- `toggleLiveSheet.m`: gestione della spunta Live.
- `detachLiveListeners.m`: rilascio degli ascoltatori dell'editor.
- `onLiveSheetChanged.m`: gestione dei cambiamenti, anche durante il run.
- `onLiveSheetClosed.m`: gestione della chiusura dell'editor.
- `refreshLiveSheet.m`: lettura e validazione dei dati correnti dell'editor.
- `ensureLiveSheet.m`: controllo Live prima di un comando di calcolo.
- `markLiveUnavailable.m`: segnalazione di input Live inutilizzabili.
- `setLiveIndicator.m`: colore e descrizione dell'indicatore Live.

### Finestra e ciclo di esecuzione

- `createComponents.m`: layout principale, controlli e collegamenti delle callback.
- `prepareAnalysis.m`: finestra Simulation Settings.
- `runSafely.m`: presentazione degli errori delle azioni UI.
- `setControlsEnabled.m`: abilitazione degli input in base allo stato dell'app.
- `updateViewButtons.m`: disponibilità dei pulsanti delle viste.
- `finishCalculation.m`: ripristino dopo fine, errore o annullamento del calcolo.
- `closeProgress.m`: chiusura della finestra di avanzamento.
- `requestClose.m`: richiesta di chiusura della finestra principale.

### Risultati e selezione

- `viewResult.m`: risultato corrente o contenitore vuoto per le viste.
- `publishResultViews.m`: pubblicazione progressiva con due ritmi di aggiornamento.
- `displayPoint.m`: sincronizzazione del punto visualizzato nelle viste.
- `followLatestPoint.m`: applicazione del dettaglio più recente.
- `updateResultLabel.m`: riepilogo del punto e avanzamento del run.
- `invalidateResults.m`: invalidazione dei dati e delle cache grafiche.
- `closePareto.m`: rilascio della finestra Pareto.

### Grafici e dettagli

- `drawObjectiveMaps.m`: mappe di RMS e curvatura, marker e punto scelto.
- `toggleParetoMarkers.m`: visibilità dei cerchi Pareto.
- `onMapClick.m`: selezione di un punto dalle mappe.
- `drawDetailPlots.m`: macchina, contatti, curvatura e penetrazione plastica.
- `openStressWindow.m`: apertura della vista delle tensioni per rullo.
- `refreshDetailWindows.m`: aggiornamento delle viste di dettaglio aperte.
- `refreshStressWindow.m`: profili caricati, residui e fibre plasticizzate.
- `openHysteresisWindow.m`: apertura della vista del ciclo materiale.
- `refreshHysteresisWindow.m`: aggiornamento dei dati e dei controlli del ciclo.
- `drawHysteresisFiber.m`: ciclo sforzo-deformazione della fibra selezionata.

### Log e persistenza

- `openLoggingSettings.m`: configurazione di destinazione e verbosità.
- `mergeLogManifest.m`: integrazione dei nuovi riferimenti nel registro dei log.
- `portableLogManifest.m`: copia delle tracce accanto alla sessione salvata.
- `isAbsoluteLogPath.m`: riconoscimento dei percorsi assoluti.
- `resolveLogFile.m`: risoluzione del percorso di una traccia.
- `pointLogManifest.m`: registro dei punti disponibili per la consultazione.
- `openPointLog.m`: apertura della finestra Log del punto.
- `refreshPointLogWindow.m`: aggiornamento di quella finestra durante il run.
- `replayPoint.m`: ricalcolo esplicito di un punto con dettaglio acquisito.
- `compareReplay.m`: confronto con le metriche del punto originale.
- `validateSavedResults.m`: verifica della coerenza dei risultati caricati.

## Regole da preservare negli interventi

- I range vengono validati prima di invalidare i risultati e bloccare i controlli.
  Gli errori successivi devono chiudere il progresso e ripristinare l'app.
- Un run usa un'unica copia degli input; modifiche Live durante il run vengono
  applicate alla sua conclusione.
- Un aggiornamento grafico non deve avviare una nuova simulazione. Il ricalcolo
  di un punto nel log deve mantenere la sua provenienza distinta.
- Le finestre di dettaglio già aperte vengono aggiornate, anche progressivamente.
- I risultati salvati mantengono la compatibilità del formato sessione v2.
- Aggiungendo un metodo esterno, dichiararlo nel blocco con il corretto accesso
  in `LevelerApp.m` e usare lo stesso nome per il file.

Il refactoring conserva gli accessi e i corpi dei metodi della v2. L'unica
variazione visibile è il suffisso “Refactored” nel titolo della finestra.
