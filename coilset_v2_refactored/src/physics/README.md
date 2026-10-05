# Modello fisico: dove intervenire

Il punto di ingresso e `Leveler_Kernel(p, trace, detailOptions)`. Questa cartella
mantiene il modello e i contratti della `coilset_v2`: il refactoring separa
responsabilita e documenta il flusso, senza cambiare formule, ordine dei calcoli,
soglie o discretizzazione.

## Percorso di un calcolo

1. `validateLevelerParameters.m` controlla i parametri, applica i valori
   predefiniti e verifica lo stato iniziale sulle 51 fibre.
2. `unloadSection.m` rilascia l'eventuale stato iniziale vincolato.
3. `solveRollerContact.m` costruisce la traiettoria incastrata, individua i
   contatti e restituisce la geometria completa della lamiera.
4. `materialStep.m` avanza la stessa sezione lungo la storia di curvatura;
   aggiorna tensione, backstress e deformazione plastica accumulata.
5. `unloadSection.m` calcola il rilascio finale a forza e momento nulli.
6. `Leveler_Kernel.m` prepara metriche, esito e dati per i grafici.
7. `completeRollStressData.m`, se richiesto, completa gli scarichi indipendenti
   delle sezioni ai rulli usando gli stati gia salvati.

La curvatura finale libera appartiene allo scarico del punto 5. La curvatura
lungo la macchina appartiene alla geometria del punto 3: sono grandezze diverse.

## File pubblici e responsabilita

- `Leveler_Kernel.m`: coordinamento delle sei fasi, campionamento della storia,
  calcolo degli obiettivi, `Metrics` e `Data`. Qui si aggiunge una nuova uscita
  fisica dopo aver deciso in quale fase nasce.
- `solveRollerContact.m`: ordine delle operazioni di contatto e raffinamento
  dei vincoli. I dettagli numerici sono nel package `+rollcontact`.
- `materialStep.m`: return mapping uniaxiale. Formula diretta per il lineare;
  Newton salvaguardato per Hollomon/Swift; cinematico lineare in entrambi i casi.
- `linearMaterialStep.m`: inoltro di compatibilita per gli script della v2.
  Per modificare il materiale si interviene in `materialStep.m`.
- `hardeningRadius.m`: raggio isotropo e sua derivata. Contiene la scelta della
  legge lineare oppure della legge di potenza traslata, con raggio iniziale `Sy`.
- `unloadSection.m`: equilibrio della sezione scaricata con due incognite,
  incremento assiale e incremento di curvatura. Contiene Newton e backtracking.
- `completeRollStressData.m`: completamento differito dei dati di Roll Stress;
  non ripete contatto, storia di carico o ottimizzazione.
- `validateLevelerParameters.m`: controlli e valori predefiniti dell'ingresso
  del kernel. Le strutture della lamiera e la loro conversione vivono in `src/sheet`.
- `contactToleranceMm.m`: unica soglia di penetrazione geometrica, `0.001 mm`.

## Il package di contatto

MATLAB vede `+rollcontact` come package: per esempio
`rollcontact.checkClearance(...)`. Non aggiungere direttamente la cartella
che inizia con `+` al path. Il setup del progetto aggiunge `src/physics`.

- `integrationMesh.m`: matrici di integrazione della curvatura nodale.
- `basisAt.m`: basi di quota, pendenza e curvatura della cubica.
- `evaluateCurve.m`: ricostruzione della curva, incluso l'eventuale raccordo
  descritto da `release`; il kernel corrente usa `release.X = Inf`.
- `clampReducedProblem.m`: imposizione esatta di quota e rotazione ai due capi
  tramite eliminazione dei gradi di liberta vincolati.
- `contactConstraints.m`: disuguaglianze della lamiera rispetto agli archi dei
  rulli, nel verso corretto per il banco superiore o inferiore.
- `contactQuadraticProgram.m`: problema quadratico con punto interno
  primal-dual. Include i suoi piccoli helper per il passo positivo e il log.
- `checkClearance.m`: distanza minima continua da ogni cerchio; trova i punti
  critici fra i campioni che richiedono un nuovo vincolo.
- `makeResult.m`: contatti attivi, reazioni geometriche, campionamento finale
  e residui degli incastri.

Per cambiare un vincolo geometrico partire da `contactConstraints.m`; per una
diversa condizione agli estremi partire da `clampReducedProblem.m`. Una modifica
delle basi coinvolge insieme `integrationMesh.m`, `basisAt.m` e
`checkClearance.m`, per mantenere coerente la verifica continua del contatto.

## Unita e forme degli array

- Lunghezze: `mm`. Tensioni, moduli e backstress: `MPa = N/mm^2`.
- Curvatura interna firmata: `1/mm`; l'interfaccia la mostra in `1/m`.
- Deformazioni e pendenza della curva: adimensionali.
- Stato materiale: 51 fibre equispaziate lungo lo spessore. `plasticStrain`
  e una deformazione plastica **accumulata non negativa**, non la deformazione
  assiale plastica con segno.
- Coordinate geometriche del solver:
  `q = [y_in; P*theta_in; P^2*kappa_nodale]`; tutti gli elementi hanno unita `mm`.
- `Data.Stress_History`: stazioni per righe, fibre per colonne.
  `Data.Roll_Loaded_Stress`, `Roll_Alpha` e `Roll_Eps_Pl`: fibre per righe,
  rulli per colonne.
- `Metrics.Curvature`: curvatura finale libera firmata in `1/mm`.
  `Metrics.Residual_Stress_RMS`: RMS nello spessore, in `MPa`.

Cambiare il numero di fibre richiede un intervento coordinato su kernel,
validazione, definizione della lamiera, completamento Roll Stress e test: non
basta sostituire un solo `51`.

## Convergenza, tracciamento e limiti

La fattibilita rispetto a `Rm` e distinta dalla convergenza numerica.
`Metrics.FailureReason` conserva le cause; contatto, materiale, rilascio iniziale
e scarico finale espongono anche flag separati.

La tolleranza geometrica in millimetri e il residuo KKT del QP hanno significati
diversi. La soglia KKT resta locale al QP; non sostituirla con
`contactToleranceMm()`. Le soglie del return mapping e dello scarico sono
riferite alle rispettive equazioni in tensione.

Gli osservatori opzionali `traceFcn` ricevono eventi e array numerici. Ogni
solver decide quali passi emettere; selezione delle fibre, frequenza di
registrazione e scrittura su disco appartengono al logger. La struttura degli
eventi fa parte della compatibilita con il visualizzatore del log.

Il contatto minimizza un'energia **elastica**; la storia elastoplastica viene
integrata successivamente sul tracciato. Le reazioni dei rulli e degli incastri
sono quindi diagnostiche della geometria, non forze di un problema di contatto
completamente accoppiato al materiale. Gli estremi sono bloccati in quota e
rotazione; il modello non impone un vincolo di spostamento longitudinale.

Per verificare una modifica usare i test del kernel e del logging e il confronto
numerico con la v2 predisposto nella cartella `tests` del progetto refactored.
