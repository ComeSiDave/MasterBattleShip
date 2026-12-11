# Radar vs missili: opzioni per riequilibrarli

> Stato: 0.1 — 2026-12-11. **Documento di opzioni, non di decisioni.**
> Contesto: `01-roadmap-M0-M7.md` §2, `game/core/ai.gd`, studio psicologico `02-studio-psicologia-engagement.md` (citato come "studio §x").

---

## 0. Diagnosi

### Il problema in un numero
Su 40 partite simulate, l'IA difficile (livello 2) affonda la flotta in **45,6 turni senza radar** e in **43,5 turni con 8 radar**. Il radar fa quindi risparmiare circa **0,26 turni per radar sparato**. Ma ogni radar **costa un turno**: per andare almeno in pari dovrebbe farne risparmiare **≥ 1**, e per essere una scelta interessante **circa 1,5 o più**.

Propongo di usare questa metrica in tutto il documento: **valore del radar = turni risparmiati / radar sparati**. Pareggio = 1,0.

### Attenzione: il numero sottostima il radar
Leggendo `game/core/ai.gd`, l'IA sfrutta il radar solo in parte:
- **Raggio rimandato indietro** (nave ortogonale, cioè circa metà delle navi): `observe_ray` non ricava nessuna informazione. Eppure "c'è almeno una nave su questa linea" è un'informazione forte.
- **Raggio deviato:** l'IA ipotizza un solo specchio, all'incrocio tra la linea d'ingresso e quella d'uscita. I rimbalzi multipli vengono ignorati.
- **Raggio dritto:** i casi di andata e ritorno "a 4 specchi" sono ignorati (c'è un `ponytail` dichiarato nel codice).
- **Soglia d'uso:** il radar si spara solo se una linea vale 5 volte la cella migliore (`RADAR_RATIO`). È una soglia fissa e non tarata.

Quindi il dato misura **"il radar usato da questa IA"**, non "il radar". Prima di cambiare le regole conviene ripetere la misura con un'IA che sfrutta anche i ritorni (§7, esperimento 0). Il valore potrebbe salire, ma è improbabile che superi 1 da solo: il raggio senza danno resta strutturalmente in svantaggio contro un missile ben piazzato, che dà informazione **e** danno nello stesso turno.

### Il nodo di design
La roadmap (§2.2) fonda la strategia sulla scelta **"capire (radar) o colpire (missile)"**. Perché quella scelta sia interessante, nessuna delle due opzioni deve dominare l'altra. Oggi domina il missile. Le opzioni che seguono agiscono su quattro leve diverse:

| Leva | Opzioni |
|---|---|
| Ridurre il **costo** del radar | C |
| Aumentare l'**informazione** del radar | D, E |
| Trasformare l'informazione in **danno** | F |
| Cambiare **cosa conta** per vincere | G, H |
| Cambiare il **gioco** attorno al radar | A, B |

---

## 1. Riepilogo delle opzioni

| # | Opzione | Costo | Effetto sul valore del radar | Prob. stimata* |
|---|---|---|---|---|
| A | Navi in movimento + radar che traccia (idea utente) | L | alto, ma cambia il gioco | 35% ora / 60% in M6 |
| B | Radar come carta, deck builder (idea utente) | L | indiretto | 30% come core / 50% come modalità |
| C | Il radar costa mezzo turno (o è un'azione bonus) | S | alto e diretto | 65% |
| D | "Tempo di volo": il radar dice anche quanto ha viaggiato | S | alto sui ritorni | 70% |
| E | Il radar marca la prima nave toccata | S | molto alto | 50% |
| F | Missile guidato lungo l'ultima traccia radar | M | alto | 60% |
| G | Stelle e punteggio che premiano la deduzione | S | alto in campagna, nullo nel duello | 60% |
| H | Ritaratura del budget (meno missili) | S | medio | 45% |

\* **Probabilità stimate da me (LLM), non misurate.** Sono un giudizio qualitativo su quanto è probabile che l'opzione renda il gioco *migliore*. "Migliore" vuol dire due cose insieme: nella simulazione il valore del radar supera 1, e nei playtest la scelta radar/missile viene percepita come interessante. Servono a ordinare le priorità, non a decidere.

---

## 2. Le idee dell'utente

### A. Navi che si spostano e radar che le traccia
**Come funziona.** Alcune navi (o tutte) si spostano di una cella ogni N turni, lungo una rotta. Due varianti per il radar:
- **A1, eco tracciante:** un raggio che rimbalza su una nave in movimento la "aggancia". Per i 2–3 turni successivi il giocatore vede la cella d'uscita aggiornarsi a ogni spostamento della nave.
- **A2, radar che si ripete:** lo stesso raggio, rilanciato, mostra come si è spostata l'uscita, e quindi direzione e velocità della nave.

**Come si concilia con i turni.** Il movimento avviene a fine turno, in modo deterministico: niente tempo reale. Il gioco resta a turni e il server autoritativo (M5) muove le navi come qualsiasi altro comando.

**Collegamento con la M6.** Le navi in movimento in 2D sono **esattamente la M6 vista "a fette"**. Una nave che si muove è una diagonale nel piano (spazio, tempo) (roadmap §2.4), e un radar ripetuto nel tempo campiona proprio quella diagonale. Introdurre il movimento prima della M6 vorrebbe dire anticipare la M6 senza il suo modello unificato, con il rischio di dover fare il lavoro due volte. La versione pulita è la M6: il tempo è un asse, il movimento è geometria e il radar si generalizza da solo.

**Effetto sul bilanciamento.** Il valore del radar sale molto: l'informazione dei missili "invecchia" (una nave colpita si sposta), quella del radar si rinnova. È un ribaltamento forte, forse troppo, perché i missili perdono valore deduttivo.

**Costo:** L (movimento, rotte, collisioni con la regola "navi che non si toccano", vista, IA che ragiona su ipotesi che cambiano nel tempo).

**Rischi:**
- carico cognitivo (roadmap: "carico cognitivo moltiplicato");
- frustrazione quando la deduzione accumulata diventa inutile;
- conflitto con il budget stretto: se le navi scappano, quante munizioni servono?

**Psicologia (studio):**
- **competenza** (§2.1): rischio alto, perché il giocatore sente che la deduzione "non tiene";
- **ricompensa variabile** (§2.3): più sorpresa;
- **flow** (§2.2): rischio che la sfida superi l'abilità.

**Probabilità stimata:** 35% come rimedio ora, in M2–M3; 60% come contenuto della M6, dove è la naturale "versione 2D" del tempo.

### B. Il radar come carta (deck builder)
**Come funziona.** Le azioni diventano carte: Missile, Radar e, più avanti, Sonar, Missile guidato, ecc. Due livelli di profondità:
- **B1, mano senza deck building:** ogni turno peschi da un mazzo fisso e scegli 1 carta da giocare tra 3. Il budget di munizioni diventa la composizione del mazzo (45 Missile + 8 Radar).
- **B2, deck builder vero (stile roguelite):** tra un livello e l'altro aggiungi, togli o potenzi carte. La campagna diventa una "corsa" con un mazzo che cresce.

**Effetto sul bilanciamento.** Il problema "radar contro missile nello stesso turno" scompare in parte: giochi ciò che peschi. Il radar può valere di più come combinazione (es. "Radar + Missile guidato" pescati insieme), e le carte permettono di dare al radar effetti nuovi (D, E, F) senza toccare la regola base. Il prezzo è la **varianza**: con una pesca sfortunata il livello non si chiude per caso, non per abilità.

**Costo:** L (B1 è M, B2 è L con progressione, bilanciamento e UI delle carte).

**Rischi:**
- **cambia l'identità del gioco**, da puzzle deduttivo a gestione della mano;
- la pesca casuale contraddice il "budget preciso" (roadmap §2.2-bis) e le stelle per munizioni avanzate;
- **rischio etico e normativo alto se un giorno si vendono carte:** pacchetti casuali = oggetti casuali a pagamento → PEGI 16 dal 2026 e divieto per i minori nella proposta di Digital Fairness Act (studio §4.2–4.3). Le carte vanno ottenute solo giocando, in modo deterministico.

**Psicologia:**
- **autonomia** (§2.1): molta, perché costruisci il tuo stile;
- **ricompensa variabile** (§2.3): forte, con la pesca;
- **goal-gradient / collezione** (§2.5): il mazzo che cresce si lega bene all'idea di collezioni e traguardi;
- **competenza**: a rischio per la varianza.

**Probabilità stimata:** 30% come sistema centrale; 50% come **modalità separata** (es. "Spedizione" roguelite in M8), dove la varianza è parte dell'attrattiva e non disturba la campagna a puzzle.

---

## 3. Ridurre il costo del radar

### C. Il radar costa mezzo turno (o è un'azione bonus)
**Come funziona.** Tre varianti, in ordine di intensità:
- **C1:** 2 radar = 1 turno, cioè puoi sparare due raggi prima di passare il turno;
- **C2:** in ogni turno puoi sparare **1 radar e poi 1 missile**, e il radar non chiude il turno;
- **C3:** il radar è gratis, ma solo una volta ogni K turni (ricarica).

Le munizioni radar (8) restano il limite.

**Effetto sul bilanciamento.** Diretto e misurabile: con C2 il costo in turni del radar è zero, quindi il valore è sempre ≥ 0 e la domanda diventa "**dove** sparo", non "**se** lo sparo". C1 è più moderato: per andare in pari basta che il radar faccia risparmiare 0,5 turni (oggi 0,26).

**Costo:** S (cambia il flusso del turno nel match e nell'arbitro; l'IA deve sapere che dopo un radar può ancora sparare).

**Rischi:**
- **C2 cancella il dilemma "capire o colpire"**, cioè il cuore della roadmap §2.2. C1 e C3 lo conservano in parte;
- in multiplayer allunga un po' il turno.

**Psicologia:**
- **flow** (§2.2): ritmo più fluido, con ogni turno che "fa qualcosa";
- **competenza:** l'informazione arriva subito prima del colpo, quindi causa ed effetto sono evidenti;
- **juice** (§2.8): la sequenza raggio → missile è uno spettacolo naturale.

**Probabilità stimata:** 65% (C1/C3); C2 è più efficace ma toglie il dilemma.

---

## 4. Aumentare l'informazione del radar

### D. "Tempo di volo": il radar dice anche quanto ha viaggiato
**Come funziona.** Oltre al punto di uscita, il radar restituisce la **lunghezza del percorso** in celle, come un vero radar misura il tempo dell'eco.
- **Ritorno (muro):** dalla lunghezza ricavi **la distanza esatta** della nave, cioè la cella precisa da colpire. Oggi questo caso, metà delle navi, dà pochissimo.
- **Rimbalzo singolo:** nulla di nuovo (l'incrocio è già determinato), ma il dato conferma che il rimbalzo era uno solo.
- **Rimbalzi multipli:** la lunghezza vincola fortemente le posizioni degli specchi. Diventa un puzzle più ricco, non più facile.

**Effetto sul bilanciamento.** Alto e concentrato dove oggi il radar è più debole, i ritorni. Un ritorno con distanza nota ≈ un colpo sicuro al turno successivo: radar + missile = 2 turni per un colpo garantito.

**Costo:** S (la traccia c'è già in `board.gd`: basta esporre il numero di passi; vista: un numero o una barra accanto all'uscita; IA: usa la distanza).

**Rischi:**
- potrebbe rendere il radar **troppo** forte sui ritorni: si calibra con il budget radar;
- un'informazione in più da leggere, comunque semplice (un numero).

**Psicologia:**
- **competenza** (§2.1): il giocatore deduce di più e lo sente;
- **flow:** il puzzle resta, ma con più leve.

È coerente con la fiction del radar, quindi si spiega in una frase.

**Probabilità stimata:** 70%. È l'opzione con il miglior rapporto tra effetto, costo e coerenza con la regola unica di §2.4.

### E. Il radar marca la prima nave toccata
**Come funziona.** La prima cella di nave che il raggio tocca (specchio o muro) viene **marcata** sulla griglia ("qui c'è qualcosa"), senza danno. Il percorso successivo resta nascosto: si vede solo l'uscita.

**Effetto sul bilanciamento.** Molto alto: ogni radar che tocca una nave trova una cella certa. Il valore del radar supera 1 quasi sicuramente.

**Costo:** S.

**Rischi:**
- il radar diventa un "cerca-navi" e **i rimbalzi contano meno**, proprio la meccanica che rende unico il gioco;
- deduzione appiattita.

Variante più morbida: marca solo con navi ortogonali (rinforza i ritorni), oppure marca solo la **riga o colonna** della prima nave.

**Psicologia:** competenza alta ma "regalata"; rischio di noia per i giocatori esperti (flow, sfida sotto l'abilità).

**Probabilità stimata:** 50%.

---

## 5. Convertire informazione in danno

### F. Missile guidato lungo l'ultima traccia
**Come funziona.** Dopo un radar, il turno successivo puoi sparare un **missile guidato** che percorre **lo stesso cammino del raggio** e colpisce la prima nave incontrata. Costa un missile normale; è disponibile solo subito dopo il radar.

**Effetto sul bilanciamento.** Radar + missile guidato = un colpo garantito in 2 turni, ogni volta che il raggio ha toccato una nave. Se il raggio è passato dritto, il missile guidato non serve, ma l'informazione "linea vuota" resta. Il radar non fa danno da solo, quindi la regola §2.5 è salva.

**Costo:** M (nuova arma come dato, riusa la traccia; UI per "ultima traccia attiva"; IA).

**Rischi:**
- "radar, poi guidato" può diventare una routine meccanica: sempre la stessa coppia di mosse;
- in un duello, la coppia può risultare troppo forte rispetto ai missili liberi.

Si calibra limitandolo, per esempio solo se il raggio ha rimbalzato almeno una volta: così premia proprio la meccanica firma.

**Psicologia:**
- **competenza** + **juice**: il missile che segue il raggio e rimbalza è molto soddisfacente da vedere;
- **goal-gradient** (§2.5): due passi visibili verso un colpo certo.

**Probabilità stimata:** 60%.

---

## 6. Cambiare cosa conta per vincere

### G. Stelle e punteggio che premiano la deduzione (campagna)
**Come funziona.** Nella campagna single player le stelle contano solo i **missili avanzati**, oppure la **precisione** (colpi a segno / missili sparati). I radar non contano, o contano poco. Varianti:
- traguardi del tipo "affonda una nave con 0 missili a vuoto" (collegati all'idea di collezioni e traguardi);
- livelli puzzle "trova la flotta con N raggi" (già previsti in M3), dove il radar è l'unica arma per la parte di ricerca.

**Effetto sul bilanciamento.** In campagna i turni contano poco se non c'è un avversario che corre: conta l'efficienza. Lì il radar vale quanto il missile che ti fa risparmiare, e il budget stretto (§2.2-bis) lo rende indispensabile. **Nel duello non cambia nulla**: vince chi affonda prima.

**Costo:** S (formula delle stelle, già prevista in M3).

**Rischi:**
- risolve la campagna ma non il duello e il multiplayer;
- se le stelle penalizzano troppo i missili, il gioco diventa ansiogeno.

**Psicologia:**
- **goal-gradient / endowed progress** (§2.5): stelle come obiettivo di padronanza;
- **competenza:** la precisione è una misura chiara della bravura;
- **Ovsiankina** (§2.6): il livello "a 2 stelle" resta un compito aperto da riprendere.

**Probabilità stimata:** 60% per la campagna; da combinare con un'altra opzione per il duello.

### H. Ritaratura del budget: meno missili
**Come funziona.** Si abbassano i missili, per esempio da 45 a 30–35 (la flotta occupa 17 celle), lasciando 8 radar. Senza radar non si chiude la partita: l'IA difficile ne usa 45,6.

**Effetto sul bilanciamento.** Il radar diventa **necessario**, ma non più **efficiente**: costa sempre un turno. Nel duello alla pari cambia poco (entrambi hanno meno munizioni); diventa rilevante quando le munizioni finiscono prima della flotta.

**Costo:** S (è un dato in `match_rules.gd`).

**Rischi:**
- obbliga invece di invogliare;
- più sconfitte "per munizioni finite", che sembrano punizioni più che sfide (studio §2.2, flow).

**Psicologia:** avversione alla perdita (§2.7) e near-miss (§2.4) più frequenti: aumentano la tensione, ma vanno usati per insegnare, non per frustrare.

**Probabilità stimata:** 45% da sola. È utile **come complemento** di C, D o F, perché è la leva di difficoltà prevista per la M3.

---

## 7. Cosa bisogna e conviene fare

### Bisogna (prerequisito): misurare bene
**Esperimento 0: IA che sfrutta il radar.** In `ai.gd`:
1. usare l'informazione dei **ritorni**: la densità di tutta la linea cresce, perché "c'è una nave";
2. trattare `RADAR_RATIO` come parametro e provarne 3–4 valori.

Poi si rifanno le 40 partite, meglio 200, con e senza radar.
- **Metrica:** valore del radar = (turni senza radar − turni con radar) / radar sparati.
- **Esito:** se supera 1, il problema era in parte l'IA. Se resta sotto 1, il problema è la regola, e allora servono le opzioni qui sotto.

Costo S. Va fatto comunque, perché la M3 taglia i budget con l'IA deduttiva.

### Conviene: 3 opzioni da prototipare per prime

| Ordine | Opzione | Perché questa | Esperimento | Criterio di successo |
|---|---|---|---|---|
| 1 | **D. Tempo di volo** | colpisce il punto debole (i ritorni), costa poco, resta fedele alla regola unica | aggiungere la lunghezza del percorso alla traccia; l'IA usa la distanza sui ritorni; simulazione 200 partite | valore del radar ≥ 1,2 senza altre modifiche |
| 2 | **C1/C3. Radar a mezzo turno o a ricarica** | leva diretta sul costo, conserva in parte il dilemma | flag in `match_rules` (`radar_turn_cost`); simulazione di duello IA-con-radar contro IA-senza-radar, 200 partite, entrambe con D attivo e senza | l'IA che usa il radar vince ≥ 60% dei duelli, ma non ≥ 85% (altrimenti è obbligatorio) |
| 3 | **G. Stelle per la deduzione** | sistema la campagna, che è il cuore del single player | formula stelle a missili avanzati; 5 livelli di prova; playtest con 3–5 persone | i tester usano il radar spontaneamente e descrivono la scelta come "interessante" |

Note sugli esperimenti:
- Tutte le simulazioni a **seed fisso**, così i confronti tra varianti sono equi.
- Oltre alla media dei turni, registrare la **distribuzione** (varianza) e la **percentuale di partite vinte per munizioni finite**: un radar che migliora la media ma aumenta le sconfitte frustranti non è un miglioramento.
- La simulazione dice se il radar *vale*. Solo il playtest dice se è *divertente*: per D e C basta un playtest hot-seat in M2.

### In quale milestone

| Milestone | Cosa |
|---|---|
| **M2 (ora, prima della M3)** | esperimento 0; prototipi D e C come flag nelle regole. Motivo: la M3 taglia i budget di munizioni sul valore reale del radar, quindi va saputo prima |
| **M3** | G (stelle), H come leva di difficoltà per livello; F come eventuale "arma nuova" introdotta in un capitolo, se D+C non bastano |
| **M3–M4** (su carta) | A come mockup del movimento, insieme al prototipo su carta del 4D che la roadmap già chiede |
| **M6** | A nella forma piena: navi in movimento = specchi nel tempo |
| **M8** | B come modalità separata "deck builder"; E come carta o arma speciale invece che come regola base |

### Da evitare per ora
- Implementare A o B prima di sapere se il radar base funziona: sono cambi d'identità, e conviene valutarli quando il nucleo è solido.
- Mettere insieme troppe opzioni subito (es. D + E + F): il radar diventerebbe dominante e si rovescerebbe il problema. Meglio una leva alla volta, misurata.
