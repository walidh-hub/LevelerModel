# Acquisizione delle tracce

- `normalizeLoggingOptions.m`: default, livelli, categorie e frequenza del
  campionamento. `coilsetRoot()` fornisce la cartella predefinita dei nuovi log.
- `LevelerRunLogger.m`: ciclo di vita del run e del singolo punto, eventi
  JSONL, dettagli MAT e manifest. Le opzioni di log non cambiano la fisica.

Le callback vengono collegate da `src/ui/@LevelerApp/runOptimization.m` e
`selectIntermesh.m`. Il visualizzatore vive in `src/ui/@PointLogViewer`;
portabilita delle tracce e ricalcolo diagnostico sono gestiti dai metodi
`portableLogManifest.m`, `resolveLogFile.m` e `replayPoint.m` di LevelerApp.

Conservare la distinzione fra errore di calcolo ed errore di scrittura del log.
I primi escludono un campione; i secondi devono essere visibili al chiamante.
La traccia successiva al run e sempre marcata come ricalcolo.

Test pertinenti: `test_logging.m`, `test_streaming_views.m` e
`test_optimization_cleanup.m`.
