# Contratti dati e unita

## Lamiera: Sheet

Prodotta dall'editor o letta da un `.sheet` MAT, contiene:

- `SchemaVersion = 3`.
- `Mat`: `E`, `Sy`, `Rm`, `Model`, `H_iso`, `H_kin`; per Hollomon anche
  `K_hol`, `n_hol`. Tensioni e moduli sono in MPa.
- `Geo`: spessore `t` e larghezza `W`, in mm.
- `Defects.K0_Geo`: coilset libero firmato in 1/mm.
- `State.Sigma_Res`, `State.Alpha_Final`, `State.Eps_Pl_Final`: vettori 51x1,
  ordinati da `z=-t/2` a `z=+t/2`. L'ultimo e plasticita accumulata non negativa.
- `Initial`: tipo/provenienza del profilo, processo, memoria e riferimento.

`normalizeSheet` e il punto unico di normalizzazione. Una lamiera libera
richiede risultante e momento del profilo nulli entro tolleranza; il coilset
non si ricava dal solo profilo residuo. I dati moderni di `State` prevalgono
sui metadati. `releaseSheetState` converte esplicitamente un vecchio stato
caricato; non modifica silenziosamente il file di origine.

## Parametri del kernel: p

`sheetToParameters(Sheet,machine)` produce il contratto condiviso da simulazioni
manuali, ottimizzazione e ricalcoli del log. `validateLevelerParameters` ne
verifica la consistenza fisica e applica i default compatibili.

`N`, `P`, `R`, `I_in`, `I_out`, `L_before`, `L_after` descrivono la macchina;
tutte le lunghezze sono in mm. Gli incastri impongono quota e pendenza nulle
prima e dopo i rulli; non viene bloccato lo spostamento longitudinale.

Il kernel usa mm, MPa e 1/mm; l'interfaccia converte la curvatura in 1/m.
Il materiale riceve `Initial_Sigma`, `Initial_Alpha`, `Initial_Eps_Pl`.
La conversione del foglio in `p` non deve ricostruire la memoria materiale.

## Risultato fisico: Metrics e Data

`Leveler_Kernel` restituisce `Metrics` anche nelle chiamate che non richiedono
il dettaglio. Le grandezze principali sono:

- `Residual_Stress_RMS`: RMS integrata lungo lo spessore, in MPa.
- `Curvature`: curvatura finale libera firmata, in 1/mm.
- `Max_Total_Stress`: picco assoluto di tensione, in MPa.
- `Converged`, `Feasible`, `Contact_Feasible`, `FailureReason`: convergenza,
  ammissibilita e diagnosi; non sono sinonimi.

`Data` contiene geometria della macchina, array `x` e `Kappa`, storia delle
fibre, stato residuo e dati per i grafici. La curva nella macchina e vincolata;
la curvatura finale libera nasce dallo scarico dopo l'uscita.

Con `detailOptions.RollStress=false` si rinvia solo il completamento dei
diagrammi per rullo. `completeRollStressData` usa gli stati gia salvati.

## Risultato dell'ottimizzatore

- `Points`: Nx2, `[I_in I_out]` in mm.
- `Objectives`: Nx2, `[RMS in MPa, abs(curvatura) in 1/m]`.
- `SignedCurvature`: Nx1 in 1/mm, conserva il segno fisico.
- `Feasible`, `Status`, `Messages`: esito di ogni valutazione completata.
- `ParetoIndices`: indici dei campioni non dominati e ammissibili.
- `X`, `Y`, `S`, `C`, `Fail`: sola griglia iniziale; `C` e firmata in 1/mm.
- `IsPartial`, `Phase`, `EvaluationCount`, `Cancelled`, `StopReason`: stato
  della ricerca. Una snapshot contiene solo risultati conclusi.

Le perturbazioni del gradiente consumano lo stesso budget della griglia.
Le chiamate recuperate dalla cache non sono nuove valutazioni. Il dettaglio
ricostruito per visualizzare un campione e distinto dal budget di ricerca.

## Log e sessione

La sessione e un MAT con variabile `Session`, formato 6. Il `.sheet` e un MAT
con variabile `Sheet`, schema 3. Questi numeri identificano formati diversi.

Un run registrato contiene `input.mat`, `events.jsonl`, `manifest.mat` e
`point_XXXXXX.mat`. Le tracce originali possono essere campionate secondo le
opzioni. Il visualizzatore distingue sempre un ricalcolo da una registrazione
acquisita durante il run. Per spostare una sessione con tracce, spostare anche
la cartella `<nome_sessione>_logs` salvata accanto al file.
