# Leveler — versione coilset

Questa cartella contiene una versione autonoma del software. Gli originali nella
cartella superiore restano separati. Richiede MATLAB con `uifigure`; verificata
con R2025b. Non richiede Optimization Toolbox, Global Optimization Toolbox o
Statistics and Machine Learning Toolbox.

## Avvio

In una nuova sessione MATLAB:

```matlab
cd('D:/Leveler analytical model/coilset_v2')
startCoilset
```

Le classi hanno gli stessi nomi della versione precedente. Non aprire le due
versioni nella stessa sessione MATLAB e non aggiungere ricorsivamente entrambe
le cartelle al path. `startCoilset` controlla le classi gia caricate.

La schermata iniziale mantiene i pulsanti **SHEET GENERATOR** e **LEVELER
SIMULATOR**. Per una prova senza creare un file:

```matlab
app = LevelerApp;
app.setSheet(normalizeSheet());
```

## Utilizzo

1. Nel generatore impostare materiale, spessore, larghezza, coilset e tensione
   longitudinale iniziale. Salvare il file `.sheet`.
2. Nel simulatore caricare il file e impostare numero, passo e raggio dei rulli.
   **SIMULATE POINT** calcola gli intermesh scritti nei campi IN e OUT.
3. Definire minimo e massimo di ciascun intermesh e premere **RUN OPTIMIZATION**.
   La griglia alimenta le due mappe; i giri successivi aggiungono campioni vicino
   alla frontiera. Il budget massimo comprende anche la griglia iniziale.
4. **OPEN PARETO FRONT** apre il diagramma tensione RMS / curvatura assoluta.
   Cliccare un campione, oppure sceglierlo nell'elenco quando piu punti si
   sovrappongono. Il pannello riporta gli intermesh e i due risultati.
5. Attivare uno o entrambi i limiti massimi: la regione esclusa diventa grigia.
   Un punto sulla soglia e ammesso. **Applica intermesh** aggiorna i dettagli
   della macchina solo se il campione selezionato rispetta i limiti.

Le soglie filtrano i campioni esistenti; non lanciano una nuova ricerca.
La frontiera e un'approssimazione sui punti valutati, non una garanzia di ottimo
globale. Aumentare griglia, affinamenti e budget per verificarne la stabilita.
La scelta iniziale mostrata nel simulatore e l'estremo con RMS minima;
il compromesso fra obiettivi viene scelto dall'utente.

Il layout mantiene macchina, curvatura e plasticizzazione a sinistra, e le
due mappe degli obiettivi a destra. I cerchi sulle mappe indicano campioni del
Pareto; le croci indicano punti esclusi. Un clic sulle mappe seleziona il
campione ammissibile piu vicino. **Roll Stress** e **Hardening Cycle** aprono
i dettagli. Il menu **Session** salva e riapre input e risultati della v2.

Un calcolo annullato conserva i campioni gia valutati e lo dichiara a video.
I punti con errore, mancata convergenza, risultati non finiti o tensione
massima superiore a `Rm` sono esclusi dal Pareto. Questo confronto con `Rm`
e un criterio di esclusione del modello, non una simulazione del danno.

## Organizzazione del codice

- `LevelerSuite.m`: sola presentazione e apertura delle due applicazioni.
- `LevelerApp.m`: input macchina, gestione sessioni, grafici e callback.
- `Leveler_Kernel.m`: geometria longitudinale, storia costitutiva, scarico.
- `SheetSpecApp.m`: preparazione della lamiera e anteprima longitudinale 2D.
- `linearMaterialStep.m`: unico return mapping per incrudimenti lineari.
- `validateLevelerParameters.m`: validazione degli ingressi del kernel.
- `normalizeSheet.m`: validazione e conversione dei file `.sheet`.
- `sheetToParameters.m`: unico mapping da lamiera/macchina ai parametri fisici.
- `formatSheetSummary.m`: testo informativo della lamiera.
- `optimizeIntermesh.m`: griglia e affinamento locale con budget finito.
- `paretoMask.m`: dominanza fra obiettivi, indipendente dal modello fisico.
- `ParetoExplorer.m`: selezione dei campioni e visualizzazione dei vincoli.

Per modificare la fisica intervenire nel kernel o nel passo costitutivo; per
modificare la ricerca intervenire nell'ottimizzatore. I grafici non ricostruiscono
una seconda soluzione: usano i dati restituiti dal kernel. Non sono presenti
solutori trasversali, superfici 3D o leggi di incrudimento non lineari.

## Materiale, unita e file

Il modello ammette `H_iso >= 0` e `H_kin >= 0`: isotropo puro, cinematico puro,
misto e perfettamente plastico. La legge uniaxiale e:

```text
f = |sigma - alpha| - (Sy + H_iso * eps_pl_cumulata)
delta_lambda = max(f_trial, 0) / (E + H_iso + H_kin)
```

Il kernel lavora in **mm, MPa e 1/mm**. L'interfaccia mostra le curvature in
**1/m**, moltiplicando per 1000. Gli obiettivi sono:

```text
RMS = sqrt(integrale(sigma_res(z)^2 dz) / spessore)  [MPa]
curvatura = abs(kappa_finale) * 1000                [1/m]
```

Il file `.sheet` e un file MAT contenente la variabile `Sheet`:

```matlab
Sheet.Mat     % E, Sy, Rm, Model='Linear', H_iso, H_kin
Sheet.Geo     % t, W [mm]
Sheet.Defects % K0_Geo [1/mm], Sig_Long [MPa]
Sheet.State   % Sigma_Res, Alpha_Final, Eps_Pl_Final: 51x1
```

`Sig_Long` definisce un profilo iniziale lineare lungo lo spessore quando
lo stato e vergine. Un profilo lineare non nullo porta un momento iniziale:
non rappresenta una tensione residua autoequilibrata di una lamiera libera.
Gli stati plastici gia presenti nei file sono conservati. Nel generatore,
modificare un input crea una nuova lamiera iniziale e azzera la memoria;
aprire e risalvare senza modifiche la conserva.

I vecchi file lineari sono accettati (`P1` viene convertito in `H_iso`);
se `Rm` manca viene usato `1.5*Sy`, come nella versione precedente. Modelli
non lineari e difetti trasversali attivi vengono rifiutati con un messaggio.
I vecchi campi trasversali nulli vengono rimossi. Non avvengono conversioni
silenziose di leggi materiali o difetti attivi.

## Ipotesi e correzioni numeriche

Rimangono la curvatura lineare fra le sezioni dei rulli, la correzione verticale
del contatto circolare a coordinata longitudinale fissata, le tavole lunghe un
passo e l'intermesh interpolato linearmente fra ingresso e uscita. Il contatto
e semplificato: non vengono risolte reazioni unilaterali o deformazioni dei rulli.
La soglia legacy di inattivazione resta `intermesh locale < -0.1 mm`.

Sono corretti alcuni problemi del kernel precedente, quindi **i risultati
numerici non sono identici a quelli della versione originale**:

- E imposto il vincolo di pendenza nulla all'uscita, gia dichiarato nei vecchi
  commenti ma assente dal sistema di equazioni.
- La curvatura lineare viene integrata esattamente nella geometria; lo spessore
  viene integrato con `trapz`. Non si contano due volte gli estremi.
- Con `epsilon = -z*(kappa-K0)` lo scarico elastico ha segno
  `kappa_finale = kappa_caricata + M/(E*I)`.
- Lo scarico libero impone forza assiale e momento nulli e aggiorna lo stato
  quando si verifica plasticizzazione inversa.
- La RMS e integrata nello spessore anziche essere una media non pesata dei
  51 nodi. `Residual_Stress_Surface` rimane solo un alias compatibile della RMS.
- L'allungamento del percorso e separato dalla deformazione plastica cumulata,
  che non rappresenta un allungamento assiale con segno.

Il test elastico deve recuperare il coilset iniziale senza tensioni residue.
I test plastici verificano equilibrio e ammissibilita dello stato finale.
Questi controlli verificano la coerenza del modello; il confronto con misure
sperimentali della macchina resta una validazione distinta.

## Uso da script e test

```matlab
sheet = normalizeSheet();
machine = struct('N',11,'P',90,'R',80,'I_in',4,'I_out',0.5);
p = sheetToParameters(sheet,machine);
[metrics,data] = Leveler_Kernel(p);

options = struct('GridSize',10,'RefinementRounds',2,'MaxEvaluations',300);
results = optimizeIntermesh(p,[0 6; 0 2],options);
viewer = ParetoExplorer(results);

addpath('tests');
run_all_tests();
```

`results.Points` contiene gli intermesh, `Objectives` i due obiettivi,
`Feasible` la maschera di ammissibilita e `ParetoIndices` gli indici della
frontiera. `Status` e `Messages` spiegano le esclusioni. `X,Y,S,C,Fail` sono
le mappe della griglia iniziale; **C mantiene segno e unita 1/mm**.
`ProgressFcn(state)` puo restituire `false` per interrompere la ricerca.
I callback non vengono serializzati nei risultati salvati.

Per un passaggio successivo usare `metrics.Curvature` come nuovo `K0_Geo`
e i tre vettori `data.Sigma_Res`, `data.Alpha_Final`, `data.Eps_Pl_Final`
come nuovo stato. Il kernel accetta anche `Initial_Kappa`, normalmente
uguale a `K0`, per specificare il riferimento dello stato iniziale.
