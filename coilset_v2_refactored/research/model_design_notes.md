# Proposta per lo stato iniziale della lamiera libera

Studio riferito ad acciaio, lamiera svolta e libera, a temperatura ambiente. Il codice operativo non viene modificato da questo studio. La ricerca bibliografica separata deve stabilire quali forme siano plausibili per il prodotto considerato; i polinomi proposti qui sono una rappresentazione matematica, non un'identificazione del processo a caldo o a freddo.

## 1. Cosa rappresenta il modello

Nel modello longitudinale 1D si assegna la tensione longitudinale `sigma_x(z)` lungo lo spessore, uniforme nella direzione longitudinale e lungo la larghezza. Per una sezione libera lontana dagli estremi si richiedono:

`N = W * integral(sigma_x dz) = 0`

`M = W * integral(z * sigma_x dz) = 0`

Queste condizioni non impongono `sigma_x(z)=0`. Un profilo non lineare autoequilibrato puo' coesistere con curvatura libera `K0` non nulla. I requisiti sono quelli del modello di trave: una tensione che si equilibra attraverso la larghezza di una piastra reale non e' rappresentabile semplicemente come profilo uniforme di questa sezione.

La curvatura libera va misurata e assegnata separatamente dal profilo autoequilibrato. Non si deve ricalcolarla dalla sola tensione residua, il cui momento e' nullo. Nel linguaggio delle deformazioni proprie, per modulo elastico uniforme le parti costante e lineare nello spessore determinano estensione e curvatura libere; la parte rimanente puo' lasciare tensioni autoequilibrate.

## 2. Stato del codice esistente

- `normalizeSheet.m` genera `linspace(-1,1,51)' * Sig_Long` se tutti i tre vettori di stato sono nulli e `Sig_Long` e' diverso da zero. Il profilo lineare generato ha forza nulla ma momento generalmente non nullo. Non e' uno stato residuo libero autoequilibrato.
- `sheetToParameters.m` trasferisce effettivamente tensione, backstress e deformazione plastica cumulata al kernel. La tensione iniziale non viene ignorata.
- `Leveler_Kernel.m` esegue uno scarico libero finale a forza e momento nulli. Un profilo puramente lineare elastico si annulla durante lo scarico e modifica la curvatura. E' la ragione dell'RMS quasi nullo osservato, non un motivo per sommare artificialmente un RMS iniziale al risultato.
- Per intermesh inferiore a -0.1 mm, il kernel impone curvatura nulla alle sezioni inattive; anche le tavole hanno vincoli di passline e pendenza. Rulli aperti non significa quindi traiettoria libera. Un coilset elevato potrebbe essere plasticizzato da questa spianatura imposta. Il contatto va studiato separatamente prima di assumere che qualsiasi punto a rulli aperti sia un controllo fisico di non intervento.
- `normalizeSheet.m` ricostruisce una struttura canonica e scarta eventuali nuovi campi non gestiti. Metadati di origine e nuova parametrizzazione richiedono modifiche esplicite di schema, salvataggio e caricamento.

## 3. Rappresentazione proposta

Si mantiene `State.Sigma_Res` come dato canonico utilizzato dal kernel. Il generatore, i coefficienti e la provenienza descrivono come e' stato prodotto il vettore. L'RMS e' un risultato derivato, non un sostituto del profilo.

Prima versione consigliata:

1. **Tensioni residue non assegnate**: profilo nullo come ipotesi dichiarata, con coilset libero indipendente. Non equivale ad affermare che il prodotto reale sia privo di tensioni.
2. **Profilo parametrico ipotizzato**: combinazione di un modo simmetrico P2 e un modo antisimmetrico P3. P4 e' un'estensione utile per ulteriori inversioni di segno nello spessore, da esporre solo se necessaria ai dati.
3. **Profilo misurato/importato**: coordinate e tensioni, con faccia superiore identificata e controllo di equilibrio dopo interpolazione sui 51 strati.
4. **Stato da storia precedente**: tensione, curvatura, backstress e deformazione plastica cumulata coerenti, ottenuti da una simulazione o da una preistoria calibrata. Lo scarico precedente del kernel gia' fornisce questo insieme di dati.

L'origine a caldo/freddo deve essere un metadato, non un selettore che imposta automaticamente un segno o un'ampiezza universale.

### Modi autoequilibrati

Con `xi=2*z/t`, tra -1 e +1:

- `P2 = (3*xi^2-1)/2`: simmetrico; facce dello stesso segno, nucleo di segno opposto.
- `P3 = (5*xi^3-3*xi)/2`: antisimmetrico; piu' inversioni di segno, utile come modo regolare per una forma a doppia Z. Non riproduce necessariamente i tratti rettilinei di una vera storia elastoplastica.
- `P4 = (35*xi^4-30*xi^2+3)/8`: simmetrico; consente facce e nucleo dello stesso segno con bande intermedie opposte.

Nell'integrale continuo questi modi sono ortogonali a `1` e `z`. La quadratura `trapz` su 51 punti non conserva esattamente tale proprieta'. Per ogni modo sintetico si sottrae `a+b*z`, risolvendo:

`[integral(1) integral(z); integral(z) integral(z^2)] * [a;b] = [integral(P); integral(z*P)]`

Tutti gli integrali si calcolano con la medesima quadratura del kernel. Si normalizza poi il modo al valore 1 sulla faccia superiore. Una combinazione dei modi resta equilibrata. I coefficienti sono ampiezze modali firmate in MPa: per il modo puro coincidono con la tensione della faccia superiore; per la combinazione e' la loro somma a dare la tensione di quella faccia. Il grafico deve mostrare anche la tensione della faccia inferiore e l'RMS.

La proiezione riguarda la costruzione dei modi matematici. **Non va applicata silenziosamente a dati misurati o legacy**: eliminerebbe componenti reali o errori di misura senza renderlo visibile. Per quei dati bisogna mostrare forza e momento, origine del riferimento (libero o vincolato), incertezza e scelta esplicita fra correzione dei dati o simulazione di rilascio. Un rilascio fisico puo' modificare curvatura e memoria plastica, non solo sottrarre una retta.

## 4. Incrudimento e memoria iniziale

Una distribuzione di tensione non lineare nello spessore e' compatibile con leggi di incrudimento lineari: sono due significati diversi di linearita'. Il modello costitutivo conserva `H_iso` e `H_kin` lineari.

I soli `K0` e `sigma_x(z)` non identificano univocamente la deformazione plastica cumulata `q` e il backstress `alpha`. Molte storie termiche, di laminazione e di flessione possono produrre lo stesso stato macroscopico. In particolare `q` e' cumulata e non ha segno; non va ricostruita come `-sigma/E` o come una deformazione plastica firmata. L'ammissibilita' locale resta:

`abs(sigma-alpha) <= Sy + H_iso*q`, con `q >= 0`.

Occorre distinguere due convenzioni materiali:

- **Riferimento materiale ricevuto**: `Sy`, `H_iso`, `H_kin` sono calibrati sul prodotto allo stato ricevuto. In assenza di dati di preistoria si puo' assumere `q0=0` e `alpha0=0` per gli incrementi successivi, dichiarando che si trascura la memoria iniziale direzionale. Lo zero non significa acciaio mai deformato. L'eventuale effetto Bauschinger gia' presente richiede dati ciclici e non e' determinato dal solo campo residuo.
- **Riferimento materiale vergine/preistoria**: i parametri di riferimento precedono i processi rappresentati e la storia determina `q0`, `alpha0`, `sigma0`, `K0`. Non si deve aggiungere di nuovo l'incrudimento della stessa storia a una `Sy` gia' misurata sul materiale incrudito ricevuto.

La memoria gia' fornita in un file o restituita dal kernel va preservata. Nessun reset automatico quando si modifica il coilset o si carica un nuovo profilo.

## 5. Interfaccia e contratto dati da implementare dopo lo studio

In `SheetSpecApp` il campo unico ambiguo di tensione superficiale dovrebbe diventare un selettore del tipo di profilo, con coefficienti oppure importazione. Un grafico `sigma_x` in ascissa e `z/t` in ordinata mostra il profilo, l'RMS, le tensioni sulle due facce e gli scarti da forza/momento nulli. Un campo separato conserva la curvatura libera misurata. Processo di provenienza e assunzione sulla memoria devono essere visibili e salvati.

Nel backend conviene isolare un piccolo helper per costruzione e diagnostica del profilo, mantenendo il kernel indipendente dal generatore. Serve una versione dello schema `.sheet` e una migrazione esplicita del vecchio `Sig_Long`: il suo numero non puo' diventare automaticamente un coefficiente P2 o P3, perche' cambierebbe il significato fisico del file.

L'ottimizzazione continua a minimizzare RMS residuo finale e valore assoluto della curvatura libera finale. Nei risultati sono utili anche RMS e curvatura iniziali per confrontare il trattamento. Non si sommano RMS iniziale e finale.

## 6. Verifica riproducibile

`studyInitialStressProfiles.m` genera profili P2, P3, P4, una combinazione e il precedente profilo lineare. Controlla equilibrio con la quadratura del kernel, assenza di plasticita' e conservazione dei profili autoequilibrati durante un ciclo elastico di raddrizzamento e scarico libero. Il caso lineare dimostra invece che il suo momento modifica la curvatura libera e che il suo RMS puo' annullarsi.

Passando un percorso alla funzione si esporta anche il grafico scientifico dei tre modi, ad esempio `studyInitialStressProfiles('research/initial-stress-profiles.png')`. I tre pannelli hanno scale identiche e riportano gli RMS effettivamente calcolati. Il grafico contiene profili sintetici dichiarati, non curve riprodotte dalle pubblicazioni.

Parametri del dimostratore: spessore 6 mm, E=210000 MPa, Sy=300 MPa, K0=-0.2 1/m, intermesh -6/-2 mm, 51 strati. Le ampiezze di -100 MPa sono esempi scelti per il confronto con il caso dell'utente, non valori ricavati da una pubblicazione. Il ciclo e' elastico per questi parametri; questo test non valida il modello di contatto a rulli aperti e non sostituisce la calibrazione sperimentale.

Esecuzione verificata in MATLAB R2025b il 23 settembre 2026: tutti gli assert superati e Code Analyzer senza segnalazioni. Per ampiezza -100 MPa sulla faccia superiore, l'RMS iniziale e finale vale 44.828605 MPa per P2, 38.113516 MPa per P3 e 33.774186 MPa per P4. La massima variazione del profilo fra ingresso e rilascio e' inferiore a 1.5e-13 MPa nei casi autoequilibrati; la curvatura resta -0.2 1/m. Il caso lineare legacy parte da RMS 57.758116 MPa, ha momento per unita' di larghezza -600.48 N e termina con RMS circa 2.5e-14 MPa e curvatura -0.358730 1/m.

I valori discreti differiscono lievemente dagli integrali continui: per i modi puri di ampiezza 100 MPa, i corrispondenti RMS continui sarebbero `100/sqrt(5)`, `100/sqrt(7)` e `100/3`. La differenza deriva dalla quadratura e dalla normalizzazione discreta esplicitamente adottate, non da un effetto materiale.
