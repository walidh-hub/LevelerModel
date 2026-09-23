# Acciaio laminato a caldo: fonti e limiti del modello iniziale

Ricerca verificata il 23 settembre 2026. Obiettivo: tensione longitudinale `sigma_x(z)` nello spessore di una lamiera svolta, libera e a temperatura ambiente, prima della spianatura. Le distribuzioni lungo la larghezza e quelle nel raggio di un coil intero non sono automaticamente questo dato.

## Evidenza industriale di un profilo nello spessore

**Chang, Kuo, Yu, Cheng, Pan — The Improvement of Residual Stress for Laser Cutting Coil**, China Steel Corporation, SEAISI Steel Mega Event 2022.

- [Articolo degli autori, PDF SEAISI](https://www.seaisi.org/storage/event_agendas/DEkk3QGGA90vmAvr1o7MpNSfUEBy3DkzlawdItmf.pdf)
- [Programma ufficiale dell'evento 2022, che conferma titolo e autore](https://admin.seaisi.org/uploads/ckupload/ckupload_20221013122208_49.pdf)

Su campioni da coil decapato e oliato, §3.2/Fig. 6 riportano slitting nello spessore: superfici compresse e andamento interno a N, attribuito anche all'avvolgimento. Sono confrontate le facce con un sensore magnetostrittivo.

**Limiti:** grado, spessore, orientamento della componente e sequenza completa di svolgimento/liberazione non risultano sufficientemente specificati. Nessun valore è stato digitalizzato: il caso sostiene la possibilità di un profilo complesso, non un preset quantitativo longitudinale.

## Modelli termomeccanici che risolvono anche lo spessore

**Milenin et al. (2015) — Model of relaxation of residual stresses in hot-rolled strips**, Archives of Metallurgy and Materials 60, 1935–1940, DOI 10.1515/amm-2015-0329.

[PDF integrale dell'istituto editore](https://www.imim.pl/files/archiwum/Vol3A_2015/56.pdf)

Il modello riduce il tensore alle tensioni longitudinali, ma distribuisce le fibre nella sezione: ciò **non** significa uniformità nello spessore. Nella sezione 6, il caso S235 da 1,48 mm presenta differenze sia lungo la larghezza sia nello spessore. Il modello prevede, nel caso esaminato, compressione superficiale bilanciata da trazione interna; rilassamento ad alta temperatura e trasformazioni di fase modificano il risultato. La validazione materiale usa prove Gleeble e dilatometria; una prova termica con estremità bloccate non equivale alla misura del profilo di una lamiera libera.

**Utilità:** supporta la possibilità di un contributo superficie/cuore; dimostra che trascurare lo spessore può perdere informazioni. **Limite:** risultati di uno specifico modello/processo, non un profilo sperimentale universale né una taratura del nostro stato iniziale.

**Milenin et al. (2016) — Numerical modeling and experimental identification of residual stresses in hot-rolled strips**, Archives of Civil and Mechanical Engineering 16, 125–134, DOI 10.1016/j.acme.2015.08.002.

- [Pagina dell'editore](https://link.springer.com/article/10.1016/j.acme.2015.08.002)
- [Testo integrale caricato dall'autore](https://www.researchgate.net/publication/284069407_Numerical_modeling_and_experimental_identification_of_residual_stresses_in_hot-rolled_strips)

Il modello include raffreddamento laminare, avvolgimento, raffreddamento in coil e deformazione di svolgimento. La coordinata della fibra attraversa lo spessore; l'effetto di flessione cambia le tensioni sulle due facce. La validazione industriale usa diffrazione X, dunque non dimostra da sola l'intero profilo interno. Il caso modellato mostra compressione alle superfici, trazione nel volume centrale e differenze tra faccia superiore e inferiore dopo la storia di avvolgimento/svolgimento.

**Limite per il trasferimento:** prima di importare un suo risultato serve verificare la configurazione finale imposta, la liberazione del momento e la componente longitudinale nel punto scelto della larghezza. Lo stato termomeccanico durante il processo non coincide automaticamente con la nostra lamiera libera.

## Raffreddamento nel coil: cosa sappiamo e cosa non trasferire

**Witek e Milenin (2018) — Numerical analysis of temperature and residual stresses in hot-rolled steel strip during cooling in coils**, Archives of Civil and Mechanical Engineering 18, 659–668, DOI 10.1016/j.acme.2017.11.002.

- [Pagina dell'editore](https://link.springer.com/article/10.1016/j.acme.2017.11.002)
- [Anteprima con sezioni](https://www.sciencedirect.com/science/article/pii/S1644966517301760)

Studio del raffreddamento in coil: la conducibilità radiale efficace dipende dal contatto fra spire, influenzato dalle tensioni radiali. Le trasformazioni di fase durante il raffreddamento e il loro calore/dilatazione influiscono sulle tensioni finali. Sono considerate strategie di raffreddamento e acciai S235/S355; la validazione industriale citata riguarda S235 da 4 mm. La parte meccanica riprende il modello a fibre longitudinali del lavoro 2016.

**Limite della consultazione:** sono verificati abstract, introduzione e frammenti delle sezioni, non il testo integrale del 2018. Non è corretto classificarlo come esclusivamente lungo la larghezza: i modelli precedenti degli stessi autori risolvono anche lo spessore. Non è stato verificato un profilo completo `sigma_x(z)` dopo liberazione di forza e momento. Il raggio del coil intero non va confuso con lo spessore della singola lamiera.

## Misure superficiali: utili, ma insufficienti per ricostruire il profilo

**Hidvéghy, Micheľ, Buršák (2003) — Residual Stress in Microalloyed Steel Sheet**, Metalurgija 42(2), 103–106.

- [Pagina ufficiale della rivista](https://hrcak.srce.hr/en/128462)
- [PDF](https://hrcak.srce.hr/file/189702)

Acciai KODUR E460 TS, E550 TS, E700 TS. Gli autori discutono le tensioni lasciate da raffreddamento, avvolgimento e svolgimento. Le tecniche comprendono deformazione di strisce tagliate ed estensimetria con foratura incrementale RS200; non sono misure XRD. Il testo descrive fori di 2 mm incrementati di 0,5 mm, e una tabella di tensioni a profondità 0,5 mm. Riporta differenze tra facce e posizioni nel coil, anche differenze di segno tra campioni.

**Utilità:** conferma che la sola dicitura “laminato a caldo” non determina lo stato alla consegna. **Limite:** non è una misura completa di `sigma_x(z)` nella configurazione richiesta; il solo valore superficiale non consente di dedurre RMS, forma interna o curvatura libera.

## Esempio da non interpretare come profilo nello spessore

**Zhou, Thomson, Lam, Yuen (2003) — Numerical analysis of residual stress in hot-rolled steel strip on the run-out table**, Journal of Materials Processing Technology 132, 184–197, DOI 10.1016/S0924-0136(02)00850-6.

[Pagina dell'editore](https://www.sciencedirect.com/science/article/pii/S0924013602008506)

Lo studio tratta l'effetto dei gradienti termici lungo il nastro e soprattutto trasversalmente alla sua larghezza durante il raffreddamento. La formulazione è semplificata per nastro sottile. I risultati bordi/centro non definiscono un profilo superficie/cuore. La dicitura “tensione longitudinale” indica la direzione della componente di tensione, non la direzione sulla quale cambia il suo valore.

## Conseguenze per la proposta software

Queste sono deduzioni progettuali, non prescrizioni estratte dalle pubblicazioni:

1. Registrare “laminato a caldo” come provenienza, insieme a raffreddamento, avvolgimento, svolgimento ed eventuali trattamenti successivi; non associargli automaticamente un unico profilo o un valore MPa.
2. Consentire un profilo ipotizzato nello spessore con componente simmetrica superficie/cuore e componente asimmetrica da flessione, chiaramente distinto da dati misurati/importati. Nessuna di queste componenti identifica da sola un processo.
3. Mantenere separata la curvatura misurata a lamiera libera. Nel modello 1D uniforme lungo la larghezza, il profilo residuo iniziale libero deve avere risultante assiale e momento nulli. Una misura locale su una lamiera con tensioni variabili lungo la larghezza può non soddisfare questa condizione da sola: non correggerla silenziosamente.
4. Per tarare `sigma_x(z)` servono misura nello spessore, orientamento, posizione nel coil e nella larghezza, facce identificate e condizioni di vincolo/taglio del campione. La misura delle sole due superfici non basta.
5. Per ricostruire anche incrudimento e backstress serve una storia coerente o una scelta esplicita dello stato materiale di riferimento; il solo profilo residuo non identifica queste variabili.

Il modello di spianatura a temperatura ambiente può importare uno stato finale di questa storia senza diventare un simulatore completo di laminazione termometallurgica.
