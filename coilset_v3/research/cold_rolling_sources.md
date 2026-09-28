# Evidenze: acciaio laminato a freddo

Ricerca del 23 settembre 2026. Obiettivo: tensione longitudinale attraverso lo spessore della lamiera, svolta e libera a temperatura ambiente. Queste note distinguono misure, simulazioni e limiti di trasferimento al modello 1D di spianatura.

## Yonetani, Imai e Notoya (1990): prova sperimentale diretta

**Residual Stress in Cold-Rolled Steel Sheet**, Journal of the Japan Institute of Metals and Materials 54(10), 1120–1130. [Articolo primario e abstract](https://www.jstage.jst.go.jp/article/jinstmet1952/54/10/54_10_1120/_article/-char/en), DOI [10.2320/jinstmet1952.54.10_1120](https://doi.org/10.2320/jinstmet1952.54.10_1120).

Consultato l'abstract dell'editore, non il PDF giapponese integrale. Acciaio inizialmente di 5,0/3,2 mm, rulli da 250/75 mm, riduzioni 20–67%. Le regioni esterne risultano tese e quelle interne compresse; con rulli grandi la superficie stessa è compressa. Sono considerate le componenti longitudinali e trasversali. L'abstract non dettaglia rilascio, metrologia, composizione e avvolgimento: non consente una taratura quantitativa del nostro coil.

## Flanagan et al. (2024): risoluzione numerica dello spessore

**Careful finite element simulations of cold rolling with accurate through-thickness resolution and prediction of residual stress**, preprint arXiv 2408.03242, versione 2. [PDF primario completo](https://arxiv.org/pdf/2408.03242), [scheda](https://arxiv.org/abs/2408.03242).

Letti modello (§3), risultati (§5.2–5.3) e conclusioni. Acciaio DC04 elastoplastico con incrudimento, modello piano, spessore iniziale 4 mm e riduzione nominale 25%. Nel caso simmetrico con raggio rullo 32 mm, lontano dal contatto si trovano compressione longitudinale al centro e trazione nelle zone esterne. Non è una misura su una lamiera industriale dopo svolgimento: non include la successiva storia del coil. Il lavoro dimostra anche che le oscillazioni degli sforzi nel contatto richiedono una discretizzazione fine per essere risolte. La soglia di elementi trovata per quel problema FE non prescrive il numero di fibre del nostro modello di flessione. Il risultato utile è la dipendenza del profilo dalla meccanica della passata, non un valore universale di tensione.

## Amado e Gurova (2025): campioni industriali svolti

**Prediction of residual stress after cold rolling and coiling processes**, Journal of Strain Analysis for Engineering Design 60(1), 49–58; pubblicato online nel 2024. [Testo primario completo](https://journals.sagepub.com/doi/full/10.1177/03093247241273805), DOI [10.1177/03093247241273805](https://doi.org/10.1177/03093247241273805).

Letto il testo completo, incluse tabelle 1–4 e 9–10. Due lamiere industriali di acciaio, finali 0,528 e 0,700 mm, dopo cinque passate e avvolgimento/svolgimento; riferimento termico 298 K. Le tabelle riportano misure XRD dalla superficie a metà spessore: superficie compressa e valori interni variabili, con centro positivo nei due campioni. Il modello attribuisce poca influenza al gradiente termico e nessuna plasticizzazione all'avvolgimento nei casi studiati. Queste conclusioni sono specifiche di quei cicli. La descrizione metrologica consultata non esplicita sufficientemente come sia stato reso accessibile lo spessore e corretto l'eventuale rilassamento; non adottiamo i dati come profilo iniziale già calibrato. La somma di contributi proposta dagli autori non autorizza una sovrapposizione indiscriminata quando le fasi successive causano nuova plasticità.

## Mehner et al. (2018): storia di lavorazione e ricottura

**Residual-stress evolution of cold-rolled DC04 steel sheets for different initial stress states**, Finite Elements in Analysis and Design 144, 76–83. [Anteprima primaria](https://www.sciencedirect.com/science/article/pii/S0168874X17304225), DOI [10.1016/j.finel.2017.11.006](https://doi.org/10.1016/j.finel.2017.11.006).

Consultati abstract, introduzione e sezioni disponibili nell'anteprima, non l'intero articolo. Confronto FE/XRD su DC04, con differenti stati iniziali. Nei casi esaminati due passate eliminano l'influenza dello stato residuo iniziale anche con deformazioni relativamente basse. I campioni commerciali iniziali erano già laminati e ricotti; la ricottura non li aveva resi perfettamente privi di tensioni. Le informazioni accessibili non bastano a ricostruire una curva completa attraverso lo spessore. La fonte sostiene l'importanza della sequenza di produzione e non fornisce un preset per la nostra lamiera.

## Conseguenza per la proposta software

Questa è una sintesi progettuale: l'etichetta “laminato a freddo” descrive la provenienza, non determina una funzione univoca. Occorre memorizzare anche ricottura, skin-pass, avvolgimento/svolgimento e spianature precedenti, quando noti. Una parabola autoequilibrata è utile come ipotesi iniziale semplice; una componente simmetrica di ordine superiore può descrivere una superficie con segno differente dalla sottosuperficie. Una componente antisimmetrica rappresenta un ulteriore grado di libertà compatibile con asimmetrie o preflessione. Le ampiezze devono provenire da misure, da una simulazione della storia precedente, oppure essere esplicitamente dichiarate come ipotesi da esplorare. Non trasferire valori da alluminio o leghe di nichel all'acciaio e non scambiare distribuzioni sulla larghezza con distribuzioni nello spessore.
