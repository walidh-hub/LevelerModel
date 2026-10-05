# Ricerca degli intermesh

`optimizeIntermesh(base,bounds,options)` coordina il run. I limiti sono una
matrice 2x2 `[inMin inMax; outMin outMax]`, in mm; gli obiettivi sono RMS in MPa
e valore assoluto della curvatura finale in 1/m.

- `optimizeIntermesh.m`: validazione delle opzioni, griglia, tre eventuali
  discese locali, affinamento Pareto, cache, budget e snapshot progressive.
- `evaluateIntermeshPoint.m`: esegue il kernel e classifica il campione;
  questa e l'unica lista dei motivi di esclusione del driver.
- `refineIntermeshGradient.m`: una discesa proiettata, senza dipendenze dalla UI.
- `emptyIntermeshResult.m`: struttura coerente anche senza campioni conclusi.
- `paretoMask.m`: dominanza fra campioni.
- `+intermesh/gradientOptions.m`: opzioni/default del gradiente.
- `+intermesh/metric.m`: lettura e validazione di una metrica scalare.
- `+intermesh/option.m`: lettura di una opzione con default.
- `+intermesh/spreadOrder.m`: ordine di affinamento distribuito sul Pareto.

Le funzioni annidate rimaste nel driver condividono deliberatamente lo stato
del run: contatori, cache e matrici dei campioni. Le callback possono osservare
inizio/fine di un punto, eventi, progresso e snapshot; la loro gestione resta
nel driver. Un errore del kernel esclude il singolo punto; un errore della UI
o della scrittura del log viene propagato.

Test pertinenti: `test_optimizer.m`, `test_gradient.m`, `test_pareto.m`,
`test_optimization_cleanup.m`. `captureReferenceBehavior.m` permette il
confronto con la v2 prima del refactoring.
