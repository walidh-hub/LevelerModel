# Verifica del refactoring

Verifica completata il **5 ottobre 2026**, con MATLAB R2025b su Windows.
Il riferimento e la cartella `coilset_v2` del workspace, inclusa la correzione
del ripristino dell'interfaccia dopo errori di input. Gli hash SHA-256 dei suoi
28 sorgenti MATLAB nella radice sono in `baseline-source-hashes.json`.
Il controllo finale degli hash conferma che questi originali non sono cambiati.

## Esiti

- **127 test superati, zero falliti e zero incompleti** nella distribuzione
  refactored. La suite copre kernel, materiale, lamiera, editor, ottimizzatore,
  gradiente, Pareto, sessioni, log, Live, aggiornamenti e gestione errori.
- **Confronto numerico esatto** con `isequaln` su quattro casi: lineare misto,
  profilo residuo iniziale, assenza di contatti e Hollomon/Swift. Sono confrontati
  parametri, metriche e tutti i campi di `Data`, comprese geometria e storie.
- **Confronto esatto delle ricerche**: ottimizzazione fisica con griglia e
  affinamento, piu ricerca a gradiente su una funzione sintetica. Si confrontano
  punti, obiettivi, Pareto, diagnosi, contatori e motivi d'arresto.
- **Sessione creata con la v2 originale**: caricata nella nuova app verificando
  identita di lamiera, risultati salvati e campione selezionato (formato 6).
- **Controllo statico delle estrazioni**: corpi dei metodi conservati a parte
  indentazione, commenti, titolo della finestra e rinomina locale di `events`
  in `eventList`, richiesta dalla sintassi delle dichiarazioni di classe.
  I helper fisici conservano ordine, formule e costanti.

Dal confronto sono esclusi soltanto il percorso del sorgente e il tempo di
esecuzione. Non e stata fatta una nuova validazione sperimentale del modello,
ne si deduce un miglioramento di velocita da queste prove. Restano le ipotesi
fisiche della v2 documentate nella guida utente.

## Ripetere la suite

In una sessione MATLAB nuova:

```matlab
cd('D:/Leveler analytical model/coilset_v2_refactored')
setupCoilset
addpath('tests')
results = run_all_tests();
```

Per il singolo modulo, dopo il setup:

```matlab
runtests('tests/test_kernel.m')
runtests('tests/test_logging.m')
runtests('tests/test_optimization_cleanup.m')
```

## Ripetere il confronto con la v2

Creare `tests/output` se non esiste. Poi, nella prima sessione MATLAB:

```matlab
cd('D:/Leveler analytical model/coilset_v2')
addpath(pwd)
addpath('../coilset_v2_refactored/tests')
captureReferenceBehavior('../coilset_v2_refactored/tests/output/baseline.mat');
```

Nella seconda sessione MATLAB:

```matlab
cd('D:/Leveler analytical model/coilset_v2_refactored')
setupCoilset
addpath('tests')
captureReferenceBehavior('tests/output/refactored.mat');
compareReferenceBehavior('tests/output/baseline.mat','tests/output/refactored.mat');
```

Le due sessioni evitano il riuso di classi gia caricate da un'altra cartella.
Il raccoglitore di riferimento non cambia il path: misura la versione scelta
dal chiamante e ne registra il percorso.

I file MAT di confronto, la sessione di prova e i log di esecuzione sono
output locali in `tests/output/`, esclusi da Git. Le prove sono ripetibili
tramite gli script versionati; i risultati generati non sono dipendenze runtime.
