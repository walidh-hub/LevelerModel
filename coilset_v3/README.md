# Leveler — versione coilset v3

La v3 aggiunge il lavoro plastico in J/m come terzo obiettivo, con una terza
mappa e il Pareto colorato per energia. La v2 con due obiettivi resta
autonoma nella cartella `../coilset_v2`. Entrambe le versioni sono nello
stesso repository Git; lo sviluppo della v3 usa il branch `codex/coilset-v3`.

Questa cartella contiene una versione autonoma del software. Gli originali nella
cartella superiore restano separati. Richiede MATLAB con `uifigure`; sviluppata
per R2025b. Non richiede Optimization Toolbox, Global Optimization Toolbox o
Statistics and Machine Learning Toolbox.

## Avvio

In una nuova sessione MATLAB:

```matlab
cd('D:/Leveler analytical model/coilset_v3')
startCoilset
```

Le classi hanno gli stessi nomi delle versioni precedenti. Aprire ciascuna
versione in una sessione MATLAB separata e non aggiungere ricorsivamente tutte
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
   il file `.sheet` oppure usare il collegamento **Live**.
2. Nel simulatore caricare il file o attivare **Live** e impostare numero,
   passo, raggio dei rulli e lunghezze prima/dopo la macchina.
   **SIMULATE POINT** calcola gli intermesh scritti nei campi IN e OUT.
3. Definire minimo e massimo di ciascun intermesh e premere **RUN OPTIMIZATION**.
   La griglia alimenta le tre mappe. La spunta **Enable gradient refinement**
   attiva quattro discese locali dopo la griglia; gli eventuali giri Pareto
   aggiungono poi campioni vicino alla frontiera. Il budget e complessivo.
4. **OPEN PARETO FRONT** apre il diagramma tensione RMS / curvatura assoluta.
   Cliccare un campione, oppure sceglierlo nell'elenco quando piu punti si
   sovrappongono. Il colore rappresenta il lavoro plastico in J/m. Il pannello
   riporta gli intermesh e i tre risultati;
   la macchina e le mappe si aggiornano subito allo stesso campione.
   Un solo cerchio nero identifica la selezione corrente. Anche selezionando
   un campione sulle mappe principali si aggiorna la finestra Pareto.
5. Attivare i limiti massimi desiderati. Le soglie di RMS e curvatura oscurano
   le regioni geometriche escluse; la soglia energetica rende grigi i singoli
   campioni esclusi, perche' l'energia non e' un asse del diagramma.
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
tre mappe degli obiettivi a destra. I cerchi bianchi con bordo verde indicano
campioni del Pareto; la X indica solo il superamento di `Rm`, il triangolo
arancione indica mancata convergenza e la O viola gli altri motivi di
esclusione. I nodi non ancora
calcolati non hanno un simbolo di esclusione. La casella **Show Pareto circles
on maps** nasconde o mostra i cerchi bianchi nelle tre mappe senza
modificare i risultati. Un clic sulle mappe seleziona il
campione ammissibile piu vicino. **Roll Stress** e **Hardening Cycle** aprono
i dettagli. Il menu **Session** salva e riapre input e risultati della v3.
**Export exit sheet...** esporta una nuova lamiera con curvatura, tensioni e
memoria plastica del punto ammissibile visualizzato. Le sessioni salvate con
la precedente fisica vengono riaperte come soli input: mappe e Pareto devono
essere ricalcolati.
Le sessioni della v2 in formato 6 con lo stesso modello incastrato conservano
invece mappe e Pareto a due obiettivi. L'energia non misurata resta assente:
un nuovo run genera tutti e tre gli obiettivi. Il dettaglio selezionato viene
ricalcolato e ne dichiara separatamente il lavoro plastico.

Un calcolo annullato conserva i campioni gia valutati e lo dichiara a video.
I punti con errore, mancata convergenza, risultati non finiti o tensione
massima superiore a `Rm` sono esclusi dal Pareto. Questo confronto con `Rm`
e un criterio di esclusione del modello, non una simulazione del danno.

## Collegamento Live alla pagina Sheet

La spunta **Live**, accanto a **Load Sheet**, legge direttamente le caselle
di SheetSpecApp attraverso `getSheet()`, senza creare o caricare un file.
Il pallino e verde quando la pagina e aperta e definisce una lamiera libera
valida; e rosso con Live spento, pagina chiusa o input invalidi. Il tooltip
e il riepilogo spiegano il motivo. In Live il pulsante di caricamento file
e disabilitato.

La Suite riusa una pagina Sheet e un simulatore, quindi la sorgente e
esplicita anche quando altre finestre MATLAB sono aperte. Attivando Live
dal simulatore autonomo si apre un editor con la lamiera corrente. Da script
si puo invece collegare un editor gia aperto:

```matlab
sheetApp = SheetSpecApp;
processApp = LevelerApp;
processApp.ConnectLiveSheet(sheetApp);
```

Ogni modifica aggiorna il foglio corrente e invalida curve, mappe e Pareto
precedenti. Non avvia calcoli: si usano sempre **SIMULATE POINT** o **RUN
OPTIMIZATION**. Tensioni iniziali, memoria plastica e backstress seguono le
stesse regole dell'esportazione `.sheet`; Live non azzera lo stato interno.
Se il foglio non e valido, i comandi di calcolo sono bloccati.

Un'ottimizzazione conserva una copia immutabile degli input iniziali.
Le modifiche fatte nella pagina Sheet durante il run vengono applicate alla
fine e rendono obsoleti i risultati appena calcolati. Spegnendo Live resta
l'ultima copia valida; le modifiche successive dell'editor non la cambiano.
Una sessione salva questa copia e si riapre con Live spento, senza dipendere
dalla presenza della finestra originale.

## Viste progressive durante il calcolo

Con **Live** attivo, **OPEN PARETO FRONT**, **LOG DEL PUNTO**, **Roll Stress**
e **Hardening Cycle** si possono aprire prima del run: mostrano uno stato di
attesa, senza avviare il kernel. Le finestre restano aperte quando parte un
nuovo calcolo o cambiano gli input; i dati precedenti vengono rimossi e gli
stessi pannelli ricevono quelli nuovi.

L'ottimizzatore pubblica una snapshot dopo ogni valutazione completata.
Mappe e Pareto mostrano soltanto punti gia calcolati, con l'indicazione
**risultati parziali** finche il run prosegue. Il log rende consultabile il
punto appena concluso, comprese le iterazioni se acquisite secondo le
impostazioni del log. Il progresso e una finestra normale: i pulsanti e le
viste restano utilizzabili. Annullare conserva i punti gia calcolati.

**Follow latest evaluated point** aggiorna la macchina, le tensioni per rullo
e il ciclo materiale con l'ultimo punto convergente. Selezionare un campione
nel Pareto o nelle mappe disattiva questa spunta e mantiene quel dettaglio;
riattivarla riprende l'aggiornamento automatico. Il log ha una propria spunta
**Segui ultimo punto**, cosi si possono ispezionare filtri e iterazioni di un
punto mentre il run continua. Il ricalcolo diagnostico dal log e disponibile
quando il run termina.

Le viste automatiche riusano i dati del kernel appena eseguito, senza ulteriori
valutazioni. Solo la selezione di un altro campione puo richiedere una
simulazione per ricostruirne il dettaglio materiale; questo calcolo di
visualizzazione resta distinto dal budget dell'ottimizzatore. I grafici
riusano gli oggetti esistenti e accorpano gli aggiornamenti secondo il costo
effettivo del rendering. Mappe e Pareto attendono **0.15--1 s** tra i frame;
macchina, tensioni per rullo, ciclo materiale e log **0.75--2 s**, con orologi
indipendenti. Il primo punto, una selezione manuale e il risultato finale
vengono mostrati subito. Ogni risultato intermedio viene comunque conservato.
Il campione visualizzato resta lo stesso nei campi IN/OUT, nella stella delle
mappe e nella selezione del Pareto finche' il dettaglio successivo e' pronto.
Gli intervalli sono attese tra i ridisegni: un kernel ancora in calcolo deve
concludersi prima che il suo risultato possa essere pubblicato.
Durante il run le mappe mostrano celle colorate con i campioni della griglia
gia' calcolati; celle future ed escluse restano trasparenti. Al termine si
ripristina la vista contour, quando i campioni disponibili lo permettono.
La vista campionata evita di ricostruire
le curve di livello a ogni aggiornamento, conservando gli stessi valori.
Lo scarico per ciascun rullo viene calcolato dai suoi stati materiali salvati
solo quando la vista **Roll Stress** ne ha bisogno. Il log carica le tabelle
delle iterazioni soltanto nella scheda richiesta; durante il run il riepilogo
e la curvatura usano i dati appena calcolati. Non si conserva una copia dell'intera storia
materiale per ogni punto: restano l'ultimo dettaglio, quello selezionato,
le metriche e gli array di curvatura.

`tests/benchmark_live_rendering.m` misura separatamente kernel, ottimizzatore,
vista principale e quattro viste aperte. Per una griglia di 64 punti usare
`benchmark_live_rendering('tempi.mat',8)` dalla cartella della versione da
misurare, dopo `addpath('tests')`. Il report indica il file `LevelerApp`
effettivamente usato e controlla che le viste non cambino obiettivi o diagnosi.
L'apertura delle finestre precede il timer; il rendering finale e incluso.
`MainViewFrames` e `AllViewFrames` riportano anche a quali valutazioni sono
stati pubblicati i grafici e il dettaglio, per confrontare la fluidita'.

## Lavoro plastico della spianatura

Il terzo obiettivo e' il lavoro plastico aggiunto dal passaggio, in **J/m**
di lamiera lavorata: si integra `sigma_x * d(epsilon_pl)` lungo la storia
di ciascuna fibra, poi lungo lo spessore e per la larghezza. Le due variabili
della ricerca restano `I_in` e `I_out`. Gli incrementi firmati conservano le
inversioni di flessione e il contributo del backstress. Per lineare e
Hollomon/Swift si integra analiticamente il ramo plastico della legge in uso;
un incremento interamente elastico aggiunge lavoro plastico zero.

Il conteggio include il carico lungo la traiettoria e il solo scarico finale
accettato. Non include la laminazione precedente, l'equilibrazione iniziale,
i tentativi di Newton, il costo elastico del solver di contatto o gli scarichi
ipotetici dei singoli rulli usati nelle viste. La memoria iniziale influenza
la risposta materiale ma non aggiunge il lavoro della storia precedente.
`Data.x` e' gia' la storia di una sezione in transito: non si integra una
seconda volta lungo la lunghezza della macchina o degli incastri.

`Metrics.Plastic_Work_Per_Length` e' in J/m;
`Metrics.Plastic_Work_Density` e' la media nello spessore in MJ/m^3.
Con larghezza e coordinate `z` in mm e tensioni in MPa,
`W * trapz(z, workDensity)` restituisce numericamente J/m.
`Data.Plastic_Work_History_Per_Length` segue il carico in macchina;
`Plastic_Work_Loading_Per_Length` e `Plastic_Work_Unloading_Per_Length`
separano le fasi e `Plastic_Work_Final_Per_Length` e' la loro somma.
`Data.Plastic_Work_Density_Profile` conserva il risultato per fibra.

Il lavoro plastico comprende dissipazione e variazione dell'energia
immagazzinata nell'incrudimento; non e' il consumo elettrico della macchina.
La memoria cinematica puo' rilasciare energia: i valori firmati non vengono
convertiti in valori assoluti. Nel Pareto la dominanza usa tutti e tre gli
obiettivi; la proiezione RMS-curvatura mostra campioni colorati senza
connetterli in una curva artificiale. I limiti filtrano i campioni gia'
disponibili, senza modificare l'ottimizzatore o avviare nuovi calcoli.

## Gradiente opzionale

La spunta e inizialmente disattivata: la ricerca precedente resta disponibile.
Per provare **soltanto griglia + gradiente**, attivarla e impostare
**Pareto refinement rounds = 0**. I controlli del gradiente sono:

- **Maximum iterations per gradient search**, predefinito `30`: massimo
  numero di iterazioni per ciascuna delle quattro discese. Un'iterazione puo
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

Le quattro ricerche minimizzano rispettivamente RMS, curvatura assoluta,
lavoro plastico e la combinazione dei tre a pesi uguali. Per ciascuna si
parte dal migliore campione disponibile.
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
e ripartito fra le quattro discese; i giri Pareto usano quanto rimane. Per esempio,
griglia `10` e budget `300` significano 100 campioni iniziali e al massimo 200
nuove simulazioni successive, non 300 iterazioni di gradiente.

Tutti i campioni ammissibili possono contribuire al Pareto, anche quando non
sono accettati come passi della discesa. Le mappe colorate restano quelle della
griglia, con i marcatori dei punti Pareto affinati. Parametri e risultati delle
discese vengono salvati nella sessione; il dialogo ripropone le ultime opzioni
usate nei risultati correnti.

## Log dei calcoli

Il log e inizialmente disattivato. Si configura con **LOG SETTINGS...** in
**Simulation Settings** oppure con **Session > Logging settings...**; la seconda
via vale anche per **SIMULATE POINT**, senza avviare un'ottimizzazione. La
configurazione comprende cartella, livello, campionamento **Every N optimization
evaluations**, limite per i dettagli e, nel livello `custom`, le categorie
contatto, materiale, scarico e gradiente.

- `results`: conserva input, esito e file MAT di ogni punto, oltre agli eventi
  generali e agli errori nel registro; non salva le iterazioni numeriche.
- `evaluations`: aggiunge al registro l'esito di ogni N-esima valutazione
  dell'ottimizzazione; non salva le iterazioni numeriche.
- `diagnostics`: aggiunge le iterazioni di contatto, return mapping e scarico
  ai punti campionati. Le simulazioni manuali e i punti aperti dal Pareto sono
  sempre dettagliati.
- `full`: registra i dettagli di tutte le valutazioni; equivale a `Every N = 1`.
- `custom`: usa il campionamento di `diagnostics`, con le categorie selezionate.

**Every N** conta solo nuove chiamate al kernel durante l'ottimizzazione
(per esempio, con `N = 10`: valutazioni 1, 11, 21, ...), non riusi dalla cache.
Ogni simulazione manuale e registrata; errori e punti esclusi restano indicizzati
anche se non campionati. La ricostruzione della vista macchina dopo il run e
distinta dalle valutazioni dell'ottimizzatore. Quando il kernel completa il
calcolo, il file del punto contiene anche gli array `X` e `Kappa` della strip.
I passaggi del gradiente, se abilitati, sono eventi della ricerca e non seguono
il campionamento **Every N** dei dettagli per punto.

Dopo un calcolo, **LOG DEL PUNTO** apre una finestra con selezione del campione,
riepilogo delle metriche, iterazioni di ricerca dei contatti e QP, passi di
return mapping lineare o Hollomon e scarico, e grafico/tabella `x`-curvatura.
Si possono filtrare ciclo di contatto, stazione e fibra, ispezionare i campi
di ciascun evento ed esportare la curvatura in CSV o la traccia in MAT. Le
tabelle di contatto e materiale danno una colonna a ogni valore scalare;
selezionando una riga, gli array compaiono elemento per elemento con indice
e unita. Il filtro per tipo di evento limita le colonne ai campi pertinenti.
La finestra distingue **traccia originale** e **ricalcolo successivo**. Se il
dettaglio non fu acquisito, **Ricalcola e acquisisci dettaglio** esegue un
nuovo calcolo completo e confronta le metriche disponibili; non lo presenta
come una registrazione retroattiva. Il visualizzatore resta utilizzabile anche
se il log era disattivato, usando i risultati salvati e il ricalcolo esplicito.

Ogni calcolo con log attivo crea una cartella univoca `leveler_...` contenente
`input.mat` (ingressi), `events.jsonl` (indice leggibile), `manifest.mat` e
`point_000001.mat`, ecc. (metriche, curvatura ed eventuali eventi dettagliati).
**Maximum detailed trace [MB]** limita una stima della memoria degli eventi
dettagliati dell'intero run, non la dimensione finale dei file: al limite
compare `detail_truncated` e si fermano i dettagli successivi, mentre esiti e
array di curvatura continuano a essere salvati quando disponibili. Il livello
`full`, soprattutto con molte fibre e iterazioni, puo produrre file grandi.

Il salvataggio della sessione (formato 7) conserva le opzioni e copia i file
di log disponibili in una cartella `<nome_sessione>_logs` accanto al file MAT;
spostare **entrambi** per riaprire le tracce su un altro computer. Se un file
originale manca al momento del salvataggio, il suo dettaglio non diventa
portabile. La cartella configurata per i *nuovi* log resta il percorso
originale: dopo aver spostato la sessione, sceglierne una valida sul nuovo
computer. Le sessioni delle versioni 2-5 recuperano gli input, con
`L_before = L_after = P`, ma scartano mappe, punto calcolato e log del
precedente modello a estremi liberi: occorre eseguire nuovamente il calcolo.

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
- `normalizeLoggingOptions.m`: impostazioni e validazione del log.
- `LevelerRunLogger.m`: file del run, eventi e tracce per punto.
- `PointLogViewer.m`: consultazione, filtri ed esportazione delle tracce.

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
Le estremita del tracciato 2D sono incastrate alla quota nominale: quota e
pendenza sono nulle a `x = -L_before` e a
`x = (N-1)P + L_after`. Le due lunghezze sono parametri della macchina
impostabili in LevelerApp e misurano la distanza longitudinale tra ciascun
incastro e il centro del primo o dell'ultimo rullo. Nelle sessioni precedenti
il loro valore iniziale e' un passo `P` per lato. Restano fisse durante
l'ottimizzazione. Lo spostamento longitudinale non e' vincolato.

La deformata e cubica per tratto, con controllo della distanza minima dai
cerchi lungo l'intero tratto. Il raggio di esclusione comprende il
semispessore. Il calcolo aggiunge i contatti necessari e rimuove quelli che
richiederebbero una reazione di trazione. I marcatori rossi sono collocati
nei punti di contatto calcolati, anche quando non coincidono con il centro
longitudinale del rullo.

Anche quando nessun rullo tocca la lamiera, gli incastri possono piegarla:
il percorso senza contatti e' il minimo elastico soggetto ai quattro vincoli
terminali, non la parabola naturale traslata. Se incontra un rullo, il QP
cerca il percorso deviato con vincoli unilaterali.
`Metrics.No_Contact` indica solo l'assenza di contatti con i rulli;
`Metrics.Contact_Feasible` indica la compatibilita geometrica del percorso.

Resta un modello sequenziale: la geometria usa la rigidezza elastica e il
materiale segue poi la storia di curvatura con la legge scelta e scarico
libero. La plasticita non aggiorna la rigidezza del problema di contatto.
Le reazioni restituite descrivono questo problema geometrico elastico e non
sono una previsione validata delle forze reali di spianatura. Il materiale
attraversa tutta la macchina fino al secondo incastro. Solo dopo l'uscita
si scarica a forza e momento nulli per ottenere tensione residua e curvatura
finale della lamiera libera. La curva disegnata nella macchina resta quella
vincolata: non viene sovrascritta con la curvatura finale libera.
La distanza dai rulli ammette `0.001 mm` di tolleranza geometrica. Il QP
usa separatamente `1e-6` per il residuo KKT: una soglia KKT piu larga puo
lasciare piccoli distacchi sui contatti deboli e classificarli erroneamente
come rulli inattivi anche se il QP dichiara convergenza.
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

`results.Points` contiene gli intermesh (N righe, due colonne), `Objectives`
i tre obiettivi (N righe, tre colonne): RMS [MPa], |curvatura| [1/m],
lavoro plastico [J/m]. `Options.ObjectiveCount=2` conserva esplicitamente
il problema precedente per script e kernel personalizzati senza energia.
In modalita' predefinita a tre obiettivi una metrica energetica mancante e'
`invalid_metrics`, mai uno zero inventato.
`Feasible` e' la maschera di ammissibilita e `ParetoIndices` contiene gli indici della
frontiera. `Status` e `Messages` spiegano le esclusioni. `X,Y,S,C,E,Fail` sono
le mappe della griglia iniziale; **C mantiene segno e unita 1/mm**;
**E conserva il lavoro firmato in J/m**.
`ProgressFcn(state)` puo restituire `false` per interrompere la ricerca.
I callback non vengono serializzati nei risultati salvati.

Per un passaggio successivo usare `metrics.Curvature` come nuovo `K0_Geo`
e i tre vettori `data.Sigma_Res`, `data.Alpha_Final`, `data.Eps_Pl_Final`
come nuovo stato. Il kernel accetta anche `Initial_Kappa`, normalmente
uguale a `K0`, per specificare il riferimento dello stato iniziale.
