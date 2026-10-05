# Guida agli interventi umani

## Come leggere il progetto

Il percorso ordinario e:

```text
SheetSpecApp / file .sheet
    -> normalizeSheet -> sheetToParameters
    -> LevelerApp -> Leveler_Kernel
         -> solveRollerContact -> rollcontact.*
         -> materialStep -> hardeningRadius
         -> unloadSection
    -> Metrics + Data -> grafici e dettagli

RUN OPTIMIZATION -> optimizeIntermesh -> evaluateIntermeshPoint -> kernel
                   -> campioni / snapshot -> mappe / Pareto / log
```

I moduli numerici non creano finestre. L'interfaccia raccoglie gli input,
sceglie quando calcolare e disegna i dati restituiti. Il log riceve eventi e
stati del calcolo; il visualizzatore non ricostruisce una traccia originale
che non sia stata acquisita.

## Le cartelle MATLAB @ e +

`@LevelerApp` e una sola classe MATLAB distribuita su piu file. Il file
`LevelerApp.m` dichiara stato, visibilita dei metodi, costruttore e distruttore.
`runOptimization.m`, per esempio, contiene il metodo
`app.runOptimization(...)` e mantiene accesso alle proprieta private.
La stessa struttura e usata per editor, Pareto e visualizzatore del log.

Per aggiungere un metodo: scrivere il file nella cartella della classe e
aggiungere la firma nel blocco `methods` appropriato. Usare `Access=private`
quando il metodo serve solo alla classe. I costruttori e i distruttori rimangono
nel file principale per rendere visibile la gestione delle risorse.

`+rollcontact` e `+intermesh` sono package: si chiamano con
`rollcontact.basisAt(...)` e `intermesh.gradientOptions(...)`. Permettono nomi
brevi senza spargere funzioni generiche nel path globale. Non aggiungere
direttamente cartelle `@` o `+` al path: lo fa MATLAB dal modulo padre.

## Interventi sull'interfaccia

- **Aggiungere o spostare un controllo del simulatore:**
  `src/ui/@LevelerApp/createComponents.m`; dichiarare l'handle nella classe.
- **Cambiare la lettura dei parametri macchina:**
  `@LevelerApp/readParameters.m` e `src/sheet/sheetToParameters.m`; la
  validazione fisica resta in `src/physics/validateLevelerParameters.m`.
- **Cambiare Simulation Settings:** `@LevelerApp/prepareAnalysis.m`.
- **Cambiare l'avvio, l'annullamento o l'errore di un run:**
  `@LevelerApp/runOptimization.m`, `finishCalculation.m`,
  `setControlsEnabled.m`. La chiusura della finestra di progresso e esplicita
  anche nel `catch`: le callback annidate possono trattenere il workspace e
  ritardare `onCleanup`. Non eliminare quel ripristino.
- **Cambiare la sincronizzazione Live:** `ConnectLiveSheet.m`,
  `onLiveSheetChanged.m`, `refreshLiveSheet.m`, `ensureLiveSheet.m`.
  Un nuovo input invalida i vecchi risultati; il calcolo parte su comando.
- **Cambiare la fluidita delle viste:** `publishResultViews.m` e
  `src/ui/viewRefreshDue.m`. Le snapshot arrivano a ogni valutazione; il
  disegno le accorpa nel tempo. Il dettaglio e le mappe hanno orologi distinti.
- **Cambiare i contour o i simboli di esclusione:** `drawObjectiveMaps.m`.
- **Cambiare geometria, curvatura e plasticizzazione:** `drawDetailPlots.m`.
- **Cambiare Roll Stress o Hardening Cycle:** `refreshStressWindow.m`,
  `refreshHysteresisWindow.m`, `drawHysteresisFiber.m`. Lo scarico per rullo
  viene completato su richiesta da `completeRollStressData.m`.
- **Cambiare selezione e vincoli Pareto:** partire dall'indice di
  `src/ui/@ParetoExplorer/README.md`. La selezione chiama
  `@LevelerApp/selectIntermesh.m` per allineare macchina, campi e mappe.

I percorsi abbreviati di questa sezione sono relativi a `src/ui/`.

## Interventi sulla lamiera e sul materiale

- **Aggiungere un dato della lamiera:** controllo in `@SheetSpecApp`, lettura
  in `getSheet.m`, validazione/canonicalizzazione in `src/sheet/normalizeSheet.m`,
  conversione in `sheetToParameters.m`. Valutare esplicitamente compatibilita e
  versione dello schema prima di cambiare i file salvati.
- **Cambiare i profili iniziali:** `initialStressProfile.m`,
  `diagnoseInitialStress.m`, `importStressProfile.m`. Lo stato autorevole e il
  vettore `Sheet.State.Sigma_Res`; i metadati descrivono la sua provenienza.
- **Cambiare la legge costitutiva:** `src/physics/materialStep.m` per il
  ritorno plastico, `hardeningRadius.m` per raggio e derivata. Lo scarico usa
  la stessa legge. `linearMaterialStep.m` resta un wrapper di compatibilita.
- **Cambiare contatti/incastri:** partire da `src/physics/README.md`.
  `solveRollerContact.m` coordina; basi, vincoli, QP e verifica continua hanno
  file separati in `+rollcontact`.
- **Cambiare lo scarico finale:** `unloadSection.m`. Deve imporre forza e
  momento nulli; ogni tentativo Newton riparte dallo stesso stato caricato.

## Interventi sull'ottimizzazione

- `optimizeIntermesh.m`: sequenza griglia/gradiente/affinamento, cache, budget,
  cancellazione e pubblicazione delle snapshot.
- `evaluateIntermeshPoint.m`: contratto delle metriche e classificazione di
  un punto. Il superamento di Rm, la mancata convergenza e gli errori restano
  distinti. Le callback del logger/interfaccia sono gestite dal driver.
- `refineIntermeshGradient.m`: una discesa locale, proiezione nei limiti,
  differenze finite e riduzione del passo.
- `+intermesh/gradientOptions.m`: valori predefiniti e controlli del gradiente.
- `emptyIntermeshResult.m`: struttura del risultato vuoto/parziale.
- `paretoMask.m`: sola dominanza, indipendente dal materiale.

Questa distribuzione conserva due colonne negli obiettivi. Aggiungere un
obiettivo coinvolgerebbe anche mappe, Pareto, sessioni e test di contratto;
non basta aggiungere una metrica nel kernel.

## Sessioni e log

Salvataggio/caricamento della sessione: `@LevelerApp/saveSession.m`,
`loadSession.m`, `validateSavedResults.m`. Il formato 6 conserva i risultati
del modello incastrato; i formati precedenti recuperano soltanto gli input.
Il formato lamiera e distinto dalla versione dell'applicazione.

Scrittura delle tracce: `src/logging/LevelerRunLogger.m` e
`normalizeLoggingOptions.m`. Le opzioni di log sono preferenze dell'app,
non parametri fisici. `coilsetRoot.m` determina il percorso predefinito dei
nuovi log; i percorsi scelti dall'utente restano espliciti.

Consultazione: `src/ui/@PointLogViewer/`. I metodi sono divisi fra manifest,
selezione del punto, tabelle, grafici ed esportazione. Per il ricalcolo
diagnostico la callback termina in `@LevelerApp/replayPoint.m`; il risultato
resta marcato come ricalcolo e confrontato con le metriche disponibili.

## Regole pratiche

1. Prima di cambiare un comportamento, individuare il modulo che possiede
   quel dato. Non introdurre una seconda formula nei grafici.
2. Documentare unita, forma degli array e convenzioni di segno vicino agli
   ingressi; il contratto comune e in `DATA_CONTRACTS.md`.
3. Preservare gli identificatori degli errori usati da interfaccia e test.
4. Preferire funzioni esplicite e dati come argomenti; evitare `global`,
   `eval`, accessi al workspace base e ricerche di finestre per titolo.
5. Usare i test del modulo modificato, poi la suite completa per interventi
   che attraversano UI, solver o formati salvati. I test con kernel sintetici
   verificano la ricerca; quelli fisici verificano il modello.
6. Confrontare separatamente comportamento e velocita. Il benchmark Live e
   disponibile, ma un runtime piu breve non dimostra equivalenza numerica.
