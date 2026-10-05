# Coilset v2 — codice organizzato per la manutenzione

Questa distribuzione autonoma deriva dalla `coilset_v2` presente nel progetto
il 5 ottobre 2026, inclusa la correzione della finestra di avanzamento dopo un
errore di input. Il modello resta quello della v2: ottimizzazione di **tensione
residua RMS** e **curvatura finale assoluta**, con leggi lineare e Hollomon/Swift,
incastri, Live, sessioni e log. La riorganizzazione riguarda i sorgenti.

## Avviare

In una nuova sessione MATLAB:

```matlab
cd('D:/Leveler analytical model/coilset_v2_refactored')
startCoilset
```

Per usare il modello da uno script, senza aprire la Suite:

```matlab
cd('D:/Leveler analytical model/coilset_v2_refactored')
setupCoilset
sheet = normalizeSheet();
machine = struct('N',7,'P',90,'R',80,'I_in',2,'I_out',0.6);
p = sheetToParameters(sheet,machine);
[metrics,data] = Leveler_Kernel(p);
```

`setupCoilset` configura i cinque moduli e porta la cartella corrente alla
radice di questa distribuzione. Il controllo iniziale segnala classi gia
caricate da un'altra versione. Non usare `addpath(genpath(...))` sull'intero
repository: le versioni condividono volutamente i nomi pubblici.

Sviluppato e verificato con MATLAB R2025b; non richiede toolbox di ottimizzazione.

## Dove mettere le mani

- **Interfaccia e flussi utente:** `src/ui/`. Le quattro classi grandi sono
  cartelle `@NomeClasse`; aprire prima `NomeClasse.m` per vedere proprieta,
  costruttore e indice dei metodi raggruppati. Ogni metodo ha poi il suo file.
- **Lamiera e stato iniziale:** `src/sheet/`. Qui si validano i `.sheet`, si
  preparano i profili residui e si convertono gli input nel contratto del kernel.
- **Contatto, materiale e scarico:** `src/physics/`. Il kernel coordina il
  processo. Il package `+rollcontact` contiene le parti del solutore di contatto.
- **Ricerca degli intermesh:** `src/optimization/`. Il driver gestisce griglia,
  budget, cache e avanzamento; `evaluateIntermeshPoint.m` calcola un campione e
  ne determina l'esito. `+intermesh` raccoglie gli helper della ricerca.
- **Acquisizione del log:** `src/logging/`. La scrittura delle tracce e distinta
  dalla loro visualizzazione in `src/ui/@PointLogViewer/`.

La guida [MAINTENANCE.md](docs/MAINTENANCE.md) associa gli interventi piu comuni
ai file da modificare. I README delle classi e della fisica danno un indice
piu dettagliato. [DATA_CONTRACTS.md](docs/DATA_CONTRACTS.md) descrive le strutture
che passano da un modulo all'altro.

## Struttura della cartella

```text
coilset_v2_refactored/
  startCoilset.m             Avvio della Suite
  setupCoilset.m             Configurazione esplicita dei moduli
  coilsetRoot.m              Posizione delle risorse del progetto
  src/
    ui/                     Finestre, callback e disegno
      @LevelerApp/           Simulatore: un file per operazione
      @SheetSpecApp/         Editor della lamiera
      @ParetoExplorer/       Frontiera e selezione
      @PointLogViewer/       Consultazione delle tracce
      LevelerSuite.m         Presentazione e apertura delle pagine
      viewRefreshDue.m       Cadenza degli aggiornamenti grafici
    sheet/                  Lamiera, tensioni iniziali, conversione parametri
    physics/                Kernel, materiale, scarico, +rollcontact
    optimization/           Griglia, gradiente, Pareto, +intermesh
    logging/                Logger e opzioni
  docs/                     Guide, contratti e verifica del refactoring
  tests/                    Test, confronto numerico e benchmark
  figures/                  Script della figura per il paper
  research/                 Studi di supporto sulle tensioni iniziali
```

`logs/`, `tests/output/` e `figures/output/` vengono creati quando necessari e
sono esclusi da Git. I file personali `.mat` e `.sheet` della vecchia cartella
non sono stati duplicati: possono essere aperti dal menu della nuova app.

## Compatibilita e verifica

Le firme pubbliche, lo schema lamiera 3 e il formato sessione 6 restano gli
stessi. `linearMaterialStep` e mantenuto come inoltro per gli script esistenti;
la sua implementazione, comune alle due leggi, ora si chiama `materialStep`.
Interfaccia, ordine dei calcoli, formule, soglie e due obiettivi sono conservati.

Per i test:

```matlab
setupCoilset
addpath('tests')
run_all_tests
```

Il confronto con la v2 si ripete con `captureReferenceBehavior` in due sessioni
separate e `compareReferenceBehavior`. Procedura ed esito sono descritti in
[VALIDATION.md](docs/VALIDATION.md). La guida delle funzioni utente e in
[USER_GUIDE.md](docs/USER_GUIDE.md).
