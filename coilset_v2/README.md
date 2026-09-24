# Leveler — versione coilset

Questa cartella contiene una versione autonoma del software. Gli originali nella
cartella superiore restano separati. Richiede MATLAB con `uifigure`; sviluppata
per R2025b. Non richiede Optimization Toolbox, Global Optimization Toolbox o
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

1. Nel generatore impostare materiale, spessore, larghezza e coilset libero.
   Scegliere un profilo residuo nullo, parametrico oppure importato; controllare
   grafico, RMS ed equilibrio. Dichiarare provenienza e memoria, poi salvare
   il file `.sheet`.
2. Nel simulatore caricare il file e impostare numero, passo e raggio dei rulli.
   **SIMULATE POINT** calcola gli intermesh scritti nei campi IN e OUT.
3. Definire minimo e massimo di ciascun intermesh e premere **RUN OPTIMIZATION**.
   La griglia alimenta le due mappe. La spunta **Enable gradient refinement**
   attiva tre discese locali dopo la griglia; gli eventuali giri Pareto
   aggiungono poi campioni vicino alla frontiera. Il budget e complessivo.
4. **OPEN PARETO FRONT** apre il diagramma tensione RMS / curvatura assoluta.
   Cliccare un campione, oppure sceglierlo nell'elenco quando piu punti si
   sovrappongono. Il pannello riporta gli intermesh e i due risultati;
   la macchina e le mappe si aggiornano subito allo stesso campione.
   Un solo cerchio nero identifica la selezione corrente. Anche selezionando
   un campione sulle mappe principali si aggiorna la finestra Pareto.
5. Attivare uno o entrambi i limiti massimi: la regione esclusa diventa grigia.
   Un punto sulla soglia e ammesso. Si possono ispezionare anche i campioni
   oltre i limiti: il dettaglio li indica come esclusi e la macchina mostra
   comunque lo stesso punto. **Aggiorna vista macchina** ripete l'aggiornamento
   della vista; non cambia i limiti o l'ammissibilita del campione.

Le soglie filtrano i campioni esistenti; non lanciano una nuova ricerca.
La frontiera e un'approssimazione sui punti valutati, non una garanzia di ottimo
globale. Aumentare griglia, affinamenti e budget per verificarne la stabilita.
La scelta iniziale mostrata nel simulatore e l'estremo con RMS minima;
il compromesso fra obiettivi viene scelto dall'utente.

Il layout mantiene macchina, curvatura e plasticizzazione a sinistra, e le
due mappe degli obiettivi a destra. I cerchi bianchi con bordo verde indicano
campioni del Pareto; la X indica solo il superamento di `Rm`, il triangolo
arancione indica mancata convergenza e la O viola gli altri motivi di
esclusione. I nodi non ancora
calcolati non hanno un simbolo di esclusione. La casella **Show Pareto circles
on maps** nasconde o mostra i cerchi bianchi in entrambe le mappe senza
modificare i risultati. Un clic sulle mappe seleziona il
campione ammissibile piu vicino. **Roll Stress** e **Hardening Cycle** aprono
i dettagli. Il menu **Session** salva e riapre input e risultati della v2.
**Export exit sheet...** esporta una nuova lamiera con curvatura, tensioni e
memoria plastica del punto ammissibile visualizzato. Le sessioni salvate con
la precedente fisica vengono riaperte come soli input: mappe e Pareto devono
essere ricalcolati.

Un calcolo annullato conserva i campioni gia valutati e lo dichiara a video.
I punti con errore, mancata convergenza, risultati non finiti o tensione
massima superiore a `Rm` sono esclusi dal Pareto. Questo confronto con `Rm`
e un criterio di esclusione del modello, non una simulazione del danno.

## Gradiente opzionale

La spunta e inizialmente disattivata: la ricerca precedente resta disponibile.
Per provare **soltanto griglia + gradiente**, attivarla e impostare
**Pareto refinement rounds = 0**. I controlli del gradiente sono:

- **Maximum iterations per gradient search**, predefinito `30`: massimo
  numero di iterazioni per ciascuna delle tre discese. Un'iterazione puo
  richiedere diverse simulazioni per le derivate e per ridurre il passo.
- **Minimum normalized improvement**, predefinito `1e-6`: dopo un passo
  migliorativo, la discesa si arresta se il guadagno e al massimo questa
  soglia. Il costo e adimensionale; non e un limite fisico in MPa o in 1/m.
- **Initial step [% of intermesh range]**, predefinito `10`: il maggior
  spostamento iniziale fra IN e OUT e il 10% del rispettivo intervallo.
  La direzione dipende dal gradiente; i limiti del dominio sono rispettati.
- **Minimum step [% of intermesh range]**, predefinito `0.01`: durante i
  tentativi il passo viene dimezzato; sotto questa soglia la discesa termina.
  Per un intervallo IN di 12 mm, 0.01% corrisponde a 0.0012 mm.

Le tre ricerche minimizzano rispettivamente RMS, curvatura assoluta e la loro
combinazione 50/50. Per ciascuna si parte dal migliore campione disponibile.
Offset e scale degli obiettivi sono fissati dalla griglia iniziale ammissibile:
si sottrae il minimo e si divide per l'intervallo osservato. Gli obiettivi
costanti o quasi nulli usano una scala protetta per evitare di amplificare il
rumore numerico. Anche IN e OUT sono normalizzati nei propri intervalli.

Il solver stima le derivate con piccole perturbazioni (0.1% dell'intervallo,
modificabile da script con `GradientDifferenceStep`). Prova un passo nella
direzione di discesa, lo proietta entro i limiti e lo dimezza se non migliora.
Non usa toolbox di ottimizzazione e non attiva una ricerca alternativa senza
derivate. In presenza di uno spigolo puo arrestarsi senza trovare un minimo:
le motivazioni sono registrate in `results.Gradient.Runs`.

Ogni nuova simulazione, inclusi i tentativi rifiutati e le perturbazioni per
il gradiente, consuma il budget **Maximum kernel evaluations** ed entra nei
risultati. I punti gia calcolati sono riutilizzati. Il residuo dopo la griglia
e ripartito fra le tre discese; i giri Pareto usano quanto rimane. Per esempio,
griglia `10` e budget `300` significano 100 campioni iniziali e al massimo 200
nuove simulazioni successive, non 300 iterazioni di gradiente.

Tutti i campioni ammissibili possono contribuire al Pareto, anche quando non
sono accettati come passi della discesa. Le mappe colorate restano quelle della
griglia, con i marcatori dei punti Pareto affinati. Parametri e risultati delle
discese vengono salvati nella sessione; il dialogo ripropone le ultime opzioni
usate nei risultati correnti.

## Organizzazione del codice

- `LevelerSuite.m`: sola presentazione e apertura delle due applicazioni.
- `LevelerApp.m`: input macchina, gestione sessioni, grafici e callback.
- `Leveler_Kernel.m`: geometria longitudinale, storia costitutiva, scarico.
- `solveRollerContact.m`: percorso elastico con ostacoli circolari, reazioni
  unilaterali e verifica della distanza minima lungo i tratti.
- `SheetSpecApp.m`: preparazione della lamiera e anteprima longitudinale 2D.
- `linearMaterialStep.m`: return mapping condiviso per leggi lineare e di potenza.
- `hardeningRadius.m`: raggio isotropo e tangente dei due modelli.
- `validateLevelerParameters.m`: validazione degli ingressi del kernel.
- `normalizeSheet.m`: validazione e conversione dei file `.sheet`.
- `sheetToParameters.m`: unico mapping da lamiera/macchina ai parametri fisici.
- `formatSheetSummary.m`: testo informativo della lamiera.
- `initialStressProfile.m`: modi P2/P3/P4 autoequilibrati su 51 nodi.
- `diagnoseInitialStress.m`: RMS e risultanti del profilo.
- `importStressProfile.m`: validazione e ricampionamento di un profilo misurato.
- `releaseSheetState.m`: conversione esplicita di uno stato caricato in libero.
- `unloadSection.m`: scarico elastoplastico condiviso da kernel e conversione.
- `optimizeIntermesh.m`: griglia e affinamento locale con budget finito.
- `refineIntermeshGradient.m`: una discesa proiettata con differenze finite e
  riduzione del passo; cache, budget e annullo sono gestiti dall'ottimizzatore.
- `paretoMask.m`: dominanza fra obiettivi, indipendente dal modello fisico.
- `ParetoExplorer.m`: selezione dei campioni e visualizzazione dei vincoli.

Per modificare la fisica intervenire nel kernel o nel passo costitutivo; per
modificare la ricerca intervenire nell'ottimizzatore. I grafici non ricostruiscono
una seconda soluzione: usano i dati restituiti dal kernel. Non sono presenti
solutori trasversali o superfici 3D.

## Materiale, unita e file

Il modello lineare ammette `H_iso >= 0` e `H_kin >= 0`: isotropo puro,
cinematico puro, misto e perfettamente plastico. La legge uniaxiale e:

```text
f = |sigma - alpha| - (Sy + H_iso * eps_pl_cumulata)
delta_lambda = max(f_trial, 0) / (E + H_iso + H_kin)
```

Il modello selezionabile **Hollomon (shifted / Swift)** usa la legge di potenza
isotropa seguente, con `K_hol > 0`, `0 < n_hol <= 1` e `H_iso = 0`:

```text
eps0 = (Sy / K_hol)^(1 / n_hol)
R(eps_pl) = K_hol * (eps0 + eps_pl)^n_hol
f = |sigma - alpha| - R(eps_pl)
```

Lo spostamento `eps0` mantiene `R(0) = Sy`; e' quindi la forma traslata
della legge di Hollomon, spesso chiamata Swift. `H_kin` puo' aggiungere
incrudimento cinematico lineare. Il moltiplicatore plastico viene risolto
numericamente a ogni incremento; lo scarico usa la stessa legge. Per `n_hol=1`
il ramo isotropo equivale a quello lineare con `H_iso=K_hol`.

Il kernel lavora in **mm, MPa e 1/mm**. L'interfaccia mostra le curvature in
**1/m**, moltiplicando per 1000. Gli obiettivi sono:

```text
RMS = sqrt(integrale(sigma_res(z)^2 dz) / spessore)  [MPa]
curvatura = abs(kappa_finale) * 1000                [1/m]
```

Il file `.sheet` e un file MAT contenente la variabile `Sheet`:

```matlab
Sheet.Mat     % E, Sy, Rm, Model='Linear' o 'Hollomon', H_iso, H_kin
              % Per Hollomon: K_hol [MPa], n_hol [-]
Sheet.Geo     % t, W [mm]
Sheet.Defects % K0_Geo libero [1/mm], Sig_Long derivato [MPa]
Sheet.State   % Sigma_Res, Alpha_Final, Eps_Pl_Final: 51x1
Sheet.SchemaVersion % 3
Sheet.Initial % ProfileType, Coefficients, Source, Process, Memory, Reference, Notes
```

Il dato fisico autorevole e `State.Sigma_Res`, ordinato da `z=-t/2` a `z=+t/2`.
I metadati non ricostruiscono o sostituiscono un vettore di stato gia fornito.
`Sig_Long` riporta la tensione dell'ultima fibra per compatibilita: non e piu
l'ingresso con cui creare una retta nei file nuovi. Il default assume profilo
nullo, senza pretendere che il prodotto reale sia privo di tensioni.

Il profilo parametrico combina P2, P3 e P4; i coefficienti sono in MPa e ciascun
modo vale uno sulla faccia superiore. I modi vengono equilibrati con la stessa
quadratura `trapz` usata dal kernel. P2 e P4 sono simmetrici, P3 antisimmetrico;
sono forme ipotizzate, non preset quantitativi di laminazione a caldo/freddo.
Il coilset libero resta indipendente dal profilo. Una funzione non lineare
nello spessore e compatibile con entrambe le leggi di incrudimento.

L'importazione CSV/TXT usa le intestazioni obbligatorie `z_mm` e `sigma_MPa`, con
coordinate crescenti, uniche e comprendenti le due facce `-t/2` e `+t/2`.
Il profilo e interpolato linearmente sui 51 nodi e verificato dopo
l'interpolazione: non vengono sottratte silenziosamente forza o momento.
Nella lamiera libera uniforme lungo la larghezza si richiedono risultante e
momento nulli entro tolleranza; il controllo locale di snervamento include
backstress e incrudimento accumulato. Un import non valido lascia intatto lo
stato precedente.

`Memory='as-received'` dichiara parametri riferiti al materiale ricevuto e
memoria iniziale nulla per gli incrementi successivi; non significa materiale
mai deformato. `Memory='preserved'` conserva i vettori importati, compresa la
memoria di un passaggio precedente. Modificare materiale, coilset o profilo
non azzera automaticamente `Alpha_Final` o `Eps_Pl_Final`: il reset e
un'azione esplicita. Non si puo identificare la memoria dal solo profilo di
tensione, ne aggiungere di nuovo una storia di incrudimento gia inclusa in Sy.

I vecchi ingressi `Sig_Long` vengono interpretati con la loro semantica
originale. Se producono forza o momento non nulli, restano marcati
`Reference='legacy-loaded'` e non possono alimentare la simulazione libera.
Il generatore offre **Release to free state**: esegue lo scarico completo e
aggiorna curvatura, tensioni, backstress e deformazione plastica. In alternativa
si puo usare **REPLACE LEGACY STRESS WITH ASSUMPTION** o importare un profilo:
queste scelte mantengono il coilset assegnato e la memoria, sostituendo la
tensione con un nuovo dato. Il simulatore mostra una proposta
di conversione con i valori prima/dopo; nessun vecchio file viene sovrascritto
automaticamente e nessun valore superficiale viene reinterpretato come P2.

I vecchi file lineari sono accettati (`P1` viene convertito in `H_iso`);
se `Rm` manca viene usato `1.5*Sy`, come nella versione precedente. La sola
legge non lineare supportata e' Hollomon traslata; altri modelli materiali e
difetti trasversali attivi vengono rifiutati con un messaggio.
I vecchi campi trasversali nulli vengono rimossi. Non avvengono conversioni
silenziose di leggi materiali o difetti attivi.

## Ipotesi e correzioni numeriche

L'intermesh interpola linearmente le quote dei rulli superiori; quelli
inferiori restano fissi. Nessun rullo viene escluso in base al segno
dell'intermesh. Il percorso cerca l'equilibrio di una trave elastica con
curvatura naturale pari al coilset libero, vincolata unilateralmente dalle
superfici dei rulli. Un rullo puo spingere la lamiera, ma non attirarla.
Le estremita sono libere in quota e pendenza: le estensioni coprono almeno
un passo e l'intero raggio di esclusione dei rulli estremi, senza imporre
tavole di appiattimento.

La deformata e cubica per tratto, con controllo della distanza minima dai
cerchi lungo l'intero tratto. Il raggio di esclusione comprende il
semispessore. Il calcolo aggiunge i contatti necessari e rimuove quelli che
richiederebbero una reazione di trazione. I marcatori rossi sono collocati
nei punti di contatto calcolati, anche quando non coincidono con il centro
longitudinale del rullo.

Se il percorso libero passa fra tutti i rulli, lo stato iniziale viene
conservato. Se incontra un rullo, il calcolo cerca il percorso deviato:
l'interferenza della sola traiettoria libera non esclude piu il campione.
`Metrics.No_Contact` indica un passaggio libero;
`Metrics.Contact_Feasible` indica la compatibilita geometrica del percorso.

Resta un modello sequenziale: la geometria usa la rigidezza elastica e il
materiale segue poi la storia di curvatura con la legge scelta e scarico
libero. La plasticita non aggiorna la rigidezza del problema di contatto.
Le reazioni restituite descrivono questo problema geometrico elastico e non
sono una previsione validata delle forze reali di spianatura. Il materiale
viene scaricato all'ultimo contatto e la coda prosegue con la curvatura libera
calcolata. Anche questa coda viene verificata rispetto a tutti i rulli;
un'interferenza richiede un nuovo calcolo dei contatti, non l'accettazione
di un percorso che attraversa un rullo.
Non sono modellati attrito, tiro assiale o deformazione dei rulli.

Sono corretti alcuni problemi del kernel precedente, quindi **i risultati
numerici non sono identici a quelli della versione originale**:

- Il contatto dipende dal percorso e dal verso della reazione; non da una
  soglia locale sull'intermesh o da vincoli sulle tavole virtuali.
- La curvatura del percorso viene integrata nella geometria; lo spessore
  viene integrato con `trapz`. Non si contano due volte gli estremi.
- Con `epsilon = -z*(kappa-K0)` lo scarico elastico ha segno
  `kappa_finale = kappa_caricata + M/(E*I)`.
- Lo scarico libero impone forza assiale e momento nulli e aggiorna lo stato
  quando si verifica plasticizzazione inversa.
- La RMS e integrata nello spessore anziche essere una media non pesata dei
  51 nodi. `Residual_Stress_Surface` rimane solo un alias compatibile della RMS.
- L'allungamento del percorso e separato dalla deformazione plastica cumulata,
  che non rappresenta un allungamento assiale con segno.

Il test elastico deve recuperare coilset e profilo residuo iniziali. In questo
regime, uno stato iniziale privo di tensioni deve restituire RMS nulla.
I test plastici verificano equilibrio e ammissibilita dello stato finale.
Questi controlli verificano la coerenza del modello; il confronto con misure
sperimentali della macchina resta una validazione distinta.

## Uso da script e test

```matlab
sheet = normalizeSheet();
% Esempio ipotizzato: entrambe le superfici a -100 MPa, nucleo teso.
sheet.Initial.ProfileType = 'legendre';
sheet.Initial.Coefficients = [-100 0 0];
sheet.State.Sigma_Res = initialStressProfile(sheet.Geo.t,[-100 0 0]);
sheet = normalizeSheet(sheet);
machine = struct('N',11,'P',90,'R',80,'I_in',4,'I_out',0.5);
p = sheetToParameters(sheet,machine);
[metrics,data] = Leveler_Kernel(p);

options = struct('GridSize',10,'RefinementRounds',2,'MaxEvaluations',300);
results = optimizeIntermesh(p,[0 6; 0 2],options);
viewer = ParetoExplorer(results);

% Prova griglia + gradiente semplice, senza giri di affinamento Pareto.
options.RefinementRounds = 0;
options.GradientEnabled = true;
options.GradientMaxIterations = 30;
options.GradientTolerance = 1e-6;
options.GradientInitialStep = 0.1;    % 10% del dominio, non mm
options.GradientStepTolerance = 1e-4; % 0.01% del dominio
results = optimizeIntermesh(p,[0 6; 0 2],options);
disp(results.Gradient.Runs); % semi, punti finali, iterazioni e motivi d'arresto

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
