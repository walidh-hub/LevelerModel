# Tensioni iniziali nella lamiera libera: ricerca e proposta

Studio del 23 settembre 2026 per **acciaio, svolto e libero a temperatura
ambiente**, prima della spianatura. Questa cartella contiene ricerca,
dimostratore e proposta progettuale; non modifica la fisica delle applicazioni.

**Aggiornamento dopo l'integrazione:** questa nota conserva la diagnosi del
modello precedente. La proposta e ora integrata; comportamento corrente,
migrazione e limiti del contatto sono descritti nel [README della suite](../README.md).
Il dimostratore puo essere rieseguito sul nuovo kernel, ma un profilo materiale
conservato non implica che la traiettoria libera entri nel varco fra i rulli:
verificare anche `Metrics.Contact_Feasible`.

## Risposta al dubbio iniziale

Una lamiera libera, anche curva, **può avere tensioni residue nello spessore**.
Nel nostro modello longitudinale, uniforme lungo la larghezza e lontano dagli
estremi, devono essere nulle la forza e il momento della sezione:

```text
N = W * integrale(sigma_x(z) dz) = 0
M = W * integrale(z * sigma_x(z) dz) = 0
```

Questo non richiede che ogni fibra sia scarica. Le deformazioni permanenti
incompatibili fra gli strati lasciano tensioni che si compensano internamente.
La curvatura libera e il profilo residuo descrivono aspetti diversi dello stesso
stato: conoscere il coilset non permette di ricostruire il profilo. Anche una
superficie libera può avere tensione longitudinale, parallela alla superficie.
Il classico esempio di flessione plastica e scarico mostra insieme curvatura
permanente e tensioni residue con andamento a doppia Z
([MIT, elastic-plastic beam bending, pp. 13–15](https://ocw.mit.edu/courses/2-002-mechanics-and-materials-ii-spring-2004/00cf4c30d2a4c4573f78f2950809e765_2002_lab_sheet.pdf)).

Le condizioni sopra riguardano il modello a trave adottato. Una lamiera reale
può equilibrare parte delle tensioni anche attraverso la larghezza: una misura
locale su una piastra non è automaticamente un ingresso valido per una sezione
uniforme nella larghezza.

## Cosa emerge dalla ricerca

**Laminazione a freddo.** La deformazione attraverso lo spessore non è uniforme;
le condizioni delle passate possono cambiare anche la forma del profilo.
Le prove di Yonetani su acciaio documentano, con rulli grandi, anche la
successione superficie compressa / sottosuperficie tesa / centro compresso
([1990, fonte primaria](https://doi.org/10.2320/jinstmet1952.54.10_1120)).
Questo richiede più libertà di una semplice parabola.

**Laminazione a caldo.** Lo stato alla consegna include raffreddamento,
trasformazioni e storia del coil. Il modello di Milenin risolve anche lo
spessore e prevede, nel caso S235 esaminato, superfici compresse e interno teso
([2015, testo completo](https://www.imim.pl/files/archiwum/Vol3A_2015/56.pdf)).
Un caso industriale CSC su coil decapato e oliato mostra mediante slitting
compressione alle superfici e andamento interno a N; gli autori lo collegano
anche alla flessione da avvolgimento. La documentazione non basta per
trasferire quantitativamente quel profilo al nostro modello longitudinale
([Chang et al., SEAISI 2022, §3.2 e Fig. 6](https://www.seaisi.org/storage/event_agendas/DEkk3QGGA90vmAvr1o7MpNSfUEBy3DkzlawdItmf.pdf)).

**Avvolgimento e svolgimento.** La doppia Z è una possibilità, non un requisito
di ogni coil. In due casi industriali di laminazione a freddo studiati da Amado
e Gurova, il ciclo di avvolgimento non causava ulteriore plasticità
([2025, testo completo](https://doi.org/10.1177/03093247241273805)).
Un modello analitico specifico per acciaio tratta invece la plasticità da
avvolgimento/svolgimento e calcola anche la deformazione plastica equivalente;
assume una lamiera inizialmente ricotta e priva di tensioni. Non è quindi una
legge generale per ricostruire qualunque prodotto laminato
([Quach, Teng e Chung 2004](https://research.polyu.edu.hk/en/publications/residual-stresses-in-steel-sheets-due-to-coiling-and-uncoiling-a-/)).

**Conclusione progettuale:** “caldo” o “freddo” deve descrivere la provenienza,
non scegliere automaticamente una curva e un numero in MPa. Le fonti
supportano famiglie di forme; non forniscono una taratura universale. Le note
[sul freddo](cold_rolling_sources.md) e [sul caldo](hot_rolling_sources.md)
specificano per ogni fonte cosa è stato effettivamente consultato e quali
limiti impediscono di trasferire i risultati.

## Come rappresentarlo nel software

La proposta conserva l'architettura e gli incrudimenti lineari richiesti.
Un profilo non lineare nello spessore non richiede un incrudimento non lineare.

1. **Curvatura libera `K0` separata**, misurata nella stessa configurazione
   svolta e libera in cui si assegna lo stato di tensione.
2. **Profilo longitudinale `sigma0(z)` esplicito**: nullo per ipotesi,
   parametrico ipotizzato, misurato/importato, oppure derivato da una storia
   precedente. Salvare origine, facce e riferimento dello stato.
3. **Anteprima in SheetSpecApp** con profilo, RMS, valori sulle due facce e
   controllo di forza e momento. Un solo “stress superficiale” non basta.
4. **Memoria materiale dichiarata**: preservare backstress e deformazione
   plastica cumulata disponibili. Se mancano, usare eventualmente un
   riferimento al materiale ricevuto con memoria iniziale assunta nulla,
   dichiarando la semplificazione. Non ricavare queste variabili da `sigma0`.
5. **Ottimizzazione invariata negli obiettivi**: RMS finale del profilo completo
   e valore assoluto della curvatura libera finale. Mostrare anche i valori
   iniziali per il confronto; non sommare RMS iniziale e finale.

Per i profili ipotizzati propongo una base compatta:

```text
xi = 2*z/t,     -1 <= xi <= 1
P2 = (3*xi^2 - 1)/2
P3 = (5*xi^3 - 3*xi)/2
P4 = (35*xi^4 - 30*xi^2 + 3)/8
sigma0 = A2*P2 + A3*P3 + A4*P4
```

P2 descrive superfici e nucleo di segno opposto; P3 è un modo antisimmetrico
regolare, utile per un andamento a doppia Z; P4 aggiunge inversioni di segno
simmetriche. P2 e P3 possono essere la prima interfaccia semplice; P4 una
opzione avanzata. Sono coefficienti della **forma**, non contributi di processi
da sommare ignorando la plasticità. Una doppia Z a tratti rettilinei ottenuta da
una storia costitutiva non è necessariamente identica al cubico P3.

L'espansione di Legendre a partire dall'ordine 2 ha un precedente nella
ricostruzione di tensioni tramite slitting: si escludono i modi costante e
lineare perché non rispettano l'equilibrio
([Prime 2010, §2.1](https://www2.lanl.gov/residual/docs/slit_yield_preprint.pdf)).
Nel dimostratore i modi sono corretti rispetto alla quadratura trapezoidale
effettiva sui 51 nodi e normalizzati a 1 sulla faccia superiore. La correzione
è applicata ai modi sintetici, mai silenziosamente a misure o vecchi file.

Un import deve controllare equilibrio, unità e ammissibilità costitutiva
`abs(sigma-alpha) <= Sy + H_iso*q`. Se il profilo non rappresenta una sezione
libera, occorre identificarne il riferimento o simulare il rilascio: eliminare
una retta può alterare il dato e non sostituisce uno scarico elastoplastico.
I dettagli di schema, migrazione del vecchio `Sig_Long` e memoria sono in
[model_design_notes.md](model_design_notes.md).

## Il caso −100 MPa: dimostrazione sul kernel attuale

Il precedente ingresso genera `sigma = -100*xi`: faccia superiore −100 MPa,
inferiore +100 MPa, momento non nullo. Il kernel legge questo stato e lo
rilascia. Nel caso elastico considerato, scompare il profilo lineare e cambia
la curvatura: l'RMS quasi nullo non dimostra che l'ingresso sia stato ignorato.

Con spessore 6 mm, E = 210000 MPa, Sy = 300 MPa e coilset −0,2 1/m:

- P2 con **entrambe le superfici a −100 MPa**: centro circa +50,06 MPa,
  RMS iniziale e finale **44,8286 MPa**.
- P3 con faccia superiore −100 MPa e inferiore +100 MPa:
  RMS iniziale e finale **38,1135 MPa**.
- P4 con entrambe le superfici a −100 MPa, nucleo compresso e zone intermedie
  tese: RMS iniziale e finale **33,7742 MPa**.
- Profilo lineare precedente: RMS iniziale 57,7581 MPa, finale circa zero;
  curvatura finale −0,358730 1/m.

Nei tre profili autoequilibrati la curvatura finale rimane −0,2 1/m. I numeri
sono **calcoli dimostrativi**, non tensioni misurate né valori suggeriti dalla
letteratura. L'RMS non è determinato dal solo valore di superficie.

Nel kernel precedente il caso con intermesh −6/−2 mm era un ciclo elastico di
appiattimento e rilascio: le sezioni inattive imponevano `kappa=0`. Non era una
soluzione verificata del contatto libero. Con coilset più elevato potrebbe
introdurre plasticità artificiale. Prima di usare tutta la zona “rulli aperti”
come riferimento fisico occorre trattare separatamente questo aspetto.

## Materiale prodotto e verifica

- [Dimostratore MATLAB](studyInitialStressProfiles.m): equilibrio discreto,
  ammissibilità elastica dei casi e conservazione dei profili dopo scarico.
- [Canvas interattivo, sorgente versionato](tensioni-iniziali.canvas.tsx):
  combina i modi, confronta con il vecchio profilo lineare e mostra RMS e
  risultanti. La copia nella cartella Canvas dell'app non è installabile al termine dello studio: il disco C: è pieno. Il sorgente completo è conservato qui su D:.
- [Confronto grafico dei tre profili](initial-stress-profiles.png).

Riproduzione, dalla cartella `coilset_v2` in MATLAB:

```matlab
addpath('research');
results = studyInitialStressProfiles('research/initial-stress-profiles.png');
```

Verificato con MATLAB R2025b: controlli del dimostratore superati e Code
Analyzer senza segnalazioni. I profili autoequilibrati cambiano meno di
1,5e-13 MPa nel ciclo elastico. Questa è una verifica di coerenza numerica;
la calibrazione della lamiera reale richiede un profilo misurato e dati sul
materiale nello stato ricevuto, possibilmente anche prove cicliche.

Il passo implementativo successivo è il generatore/validatore dello stato
iniziale, con migrazione esplicita dei vecchi file e verifica del caso senza
contatto. Non serve ampliare Leveler in un simulatore termometallurgico di
laminazione per importare uno stato iniziale già definito.
