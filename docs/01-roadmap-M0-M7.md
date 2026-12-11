# MasterBattleShip — Roadmap M0–M7, armi e griglia N-D

> Stato: bozza 0.1 — 2026-12-10
> Aggiorna il §7 di `00-whitepaper-livello0.md`. Novità: **il multiplayer è confermato**, il single player ha una **campagna a livelli** e il **raggio riflesso** è la meccanica centrale.

---

## 1. Il modello N-dimensionale (la base di tutto)

Tutto il gioco ragiona su vettori di interi. Che la griglia sia 2D, 3D o 4D è solo un parametro.

| Concetto | Definizione | Esempio 2D |
|---|---|---|
| **Board** | `dims`: lunghezza di ogni asse | `[10, 10]` |
| **Cella** | vettore di N interi | `[1, 4]` = B5 |
| **Direzione** | ±1 su **un solo** asse | `[0, +1]` = "sale lungo la colonna" |
| **Nave** | lista di celle + id + punti vita | 3 celle in fila |
| **Orientamento nave** | *ortogonale* (lungo un asse) oppure *diagonale* (in un piano formato da due assi `a`, `b`) | diagonale nel piano (x, y) |

Il cambio di dimensione è un parametro: passare da `[10,10]` a `[8,8,8]` o a `[6,6,6,6]` non cambia una riga della logica. Cambia solo la **vista**.

---

## 2. Le armi come sistema unico

### 2.1 Principio
Un'arma **non** è "colpisci la cella X". Un'arma è:

```
spara(board, origine, direzione) → Traccia
Traccia = lista di eventi:  ENTRA · ATTRAVERSA · RIFLETTE · RIMBALZA_INDIETRO · COLPISCE · ESCE
```

Ogni colpo produce una **traccia completa** (la verità, nota solo al server o alla logica). Poi un **filtro di visibilità** decide cosa vede chi ha sparato. Questa separazione è obbligatoria per il multiplayer: chi gioca non deve mai ricevere informazioni che non gli spettano.

### 2.2 Le prime armi

| Arma | Origine | Comportamento | Cosa rivela | Danno |
|---|---|---|---|---|
| **Missile** | una cella | cade sulla cella | colpito / acqua | sì |
| **Raggio radar** | un bordo (es. "colonna B dal basso") | viaggia in linea retta e **rimbalza a 90°** sulle navi diagonali | **solo il punto di uscita** | **no** |
L'idea di fondo: il **radar dà informazioni**, il **missile fa danno**. Ogni turno scegli tra capire e colpire, ed è da questa scelta che nasce la strategia.

**Versione base (M1–M6): solo missile e radar.** Tutte le altre armi arrivano con la personalizzazione (M8).

### 2.2-bis Munizioni: la chiave del gioco
- Ogni livello assegna un **budget preciso**: X missili + Y radar.
- **Si perde se le munizioni finiscono** prima di aver affondato la flotta.
- Il budget è **stretto per design**: il giocatore medio ha poco margine, e superare un livello richiede di usare bene i radar per non sprecare missili.
- La difficoltà della campagna si regola soprattutto qui, insieme a dimensioni della griglia, flotta e numero di navi diagonali.
- Il bilanciamento si fa con l'IA "deduttiva" (M2): il budget di un livello si tara su quante munizioni le servono per risolverlo, più un margine piccolo.

### 2.2-ter Parentesi aperta: idee per il futuro (non vincolanti)
Da sviluppare con calma. Il sistema a traccia (§2.1) è pensato per accoglierle senza riscrivere il core.
- **Proiettili:** laser (danneggia la prima nave che rimanda indietro il raggio), croce, sonar ad area, raggio che attraversa una nave, raggio a rimbalzi limitati, bomba a tempo (4D)…
- **Navi:** navi con poteri speciali, ad esempio una nave assorbente che fa sparire il raggio, una nave stealth invisibile al radar, una nave che si sposta di una cella…
- **Trappole:** celle che deviano, duplicano o rispediscono indietro i colpi, mine.

### 2.3 Regole del raggio riflesso (proposta)

L'esempio, con la riga intesa come B (non V):
> Sparo il radar dalla **colonna B, dal basso**. Una nave diagonale da 1 cella si trova in **B5**. Il raggio sale lungo la colonna B, tocca B5, rimbalza di 90° e prosegue lungo la **riga 5**. La risposta è: "uscito sulla **riga 5**, lato destro".

Regole:
1. **Nave diagonale = specchio.** Ogni cella di una nave diagonale nel piano (a, b) scambia la direzione tra l'asse `a` e l'asse `b`. Con orientamento `/` il raggio che sale gira a destra, con `\` gira a sinistra.
2. **Nave ortogonale = muro riflettente.** Il raggio torna indietro (180°) e la risposta è **la stessa colonna/riga di partenza**. Non si sa a che distanza si trovava il muro.
3. **Rimbalzi multipli** consentiti: il raggio continua finché esce dalla griglia.
4. **Ambiguità voluta**:
   - dall'uscita **non** si capisce se lo specchio era una nave da 1 o una portaerei da 5 messa in diagonale;
   - "tornato alla stessa colonna" può voler dire un muro dritto, oppure una serie di rimbalzi su specchi che riporta il raggio al punto di partenza.

   In entrambi i casi bisogna dedurlo con altri colpi.
5. Un raggio entrato dal bordo **esce sempre**, perché il percorso è reversibile e non può andare in loop. Il codice avrà comunque un limite di passi come protezione.

### 2.4 Come si generalizza a 3D e 4D

Lo specchio è definito da **(asse a, asse b, segno)**:
- un raggio che viaggia lungo `a` → riparte lungo `b` (con il segno);
- un raggio che viaggia lungo `b` → riparte lungo `a`;
- un raggio che viaggia lungo **qualsiasi altro asse** → torna indietro (direzione invertita).

In generale: **ogni cella di nave che non fa da specchio per la direzione del raggio lo rimanda indietro.** Le navi ortogonali rientrano in questo caso.

Questa regola vale identica in 2D, 3D e 4D. In 4D, con l'asse `t` = tempo, succede qualcosa di elegante: **una nave che si muove nel tempo è, geometricamente, una nave diagonale nel piano (x, t)**. Le navi in movimento diventano quindi specchi temporali, senza bisogno di regole nuove.

### 2.5 Decisioni di regola aperte (proposte di default)
- [x] Il radar non fa danno → **deciso**.
- [x] Una nave ortogonale rimanda indietro il raggio, che esce dalla stessa colonna/riga → **deciso**.
- [x] Le navi non possono toccarsi → **deciso**.
- [x] Qualsiasi nave può essere piazzata in diagonale → **deciso**.
- [x] Munizioni limitate **sia per i missili sia per il radar**, con un budget stretto per livello → **deciso, meccanica centrale** (§2.2-bis).

---

## 3. Le fasi M0–M7

Ogni fase si chiude con **una build giocabile nel browser**.

### M0 — Setup
- **Obiettivo:** infrastruttura pronta, zero gameplay.
- **Contenuto:** repo GitHub, progetto Godot (`game/`), Git LFS, plugin di test, CI (test + export Web + deploy su GitHub Pages), board GitHub Projects con M0–M7.
- **Fatto quando:** un push su `main` aggiorna una pagina web apribile da telefono.

### M1 — Vertical slice 2D: missile + raggio radar
- **Obiettivo:** capire **subito** se la meccanica del raggio è divertente.
- **Contenuto:**
  - core N-D (board, celle, navi ortogonali e diagonali) con test;
  - sistema armi a traccia + filtro di visibilità (§2.1) e le prime due armi, missile e radar;
  - griglia 10×10, flotta classica, posizionamento casuale;
  - IA base che spara a caso;
  - vista 2D con l'animazione del percorso del raggio;
  - **architettura multiplayer-ready**: la partita è una sequenza di comandi (`spara(arma, origine, dir)`) applicati da un arbitro che conosce lo stato completo.
- **Fatto quando:** si gioca una partita completa contro l'IA usando missili e radar.
- **Rischio:** il raggio risulta confuso → si itera sulla visualizzazione prima di andare avanti.

### M2 — Munizioni, IA e multiplayer locale
- **Obiettivo:** profondità di gioco con le sole due armi base.
- **Contenuto:**
  - armi definite come **dati** (risorse), così le armi future (M8) si aggiungono senza toccare il core;
  - **economia delle munizioni**: budget di missili e radar, sconfitta quando finiscono (§2.2-bis);
  - IA a livelli: *casuale* → *caccia e affonda* → *densità di probabilità* → *deduttiva* (usa i rimbalzi per restringere le ipotesi);
  - **hot-seat**: due giocatori sullo stesso dispositivo, primo multiplayer a costo zero;
  - posizionamento manuale delle navi, anche in diagonale.
- **Fatto quando:** due persone giocano sullo stesso telefono e l'IA "difficile" batte un principiante.

### M3 — Campagna single player
> **Aggiornamento 2026-12-11:** M3 parte con **5 livelli**, non 20–30, e **solo dopo** che la fase "Anima del gioco" ha scelto identità e cicli di gioco (duello tattico con elementi roguelite e flotta da far crescere: in discussione). Il resto di questa sezione è la versione precedente.

- **Obiettivo:** la progressione a livelli che chiedi.
- **Contenuto:**
  - livelli definiti in un file di dati. Ogni livello ha: dimensioni griglia, flotta, **budget di missili e radar**, livello IA, regole speciali;
  - **curva di difficoltà** guidata soprattutto dal budget di munizioni, che si stringe livello dopo livello. Ogni 3–5 livelli si introduce **un solo** concetto nuovo: prima il missile, poi il radar, poi le navi diagonali multiple, poi i rimbalzi multipli;
  - stelle in base alle munizioni avanzate;
  - livelli puzzle "trova la flotta con N raggi" (single player senza IA);
  - valutazione a stelle, salvataggio locale, tutorial integrato nei primi livelli.
- **Fatto quando:** circa 20–30 livelli 2D giocabili in sequenza, con salvataggio.

### M4 — Griglia 3D
- **Obiettivo:** primo salto di dimensione.
- **Contenuto:**
  - N=3 nel core: nessuna modifica alla logica, solo nuovi test;
  - vista 3D con camera orbitale, selezione e isolamento dei layer, raggio visualizzato in 3D;
  - specchi su piani (x,y), (x,z), (y,z);
  - capitolo della campagna dedicato al 3D;
  - IA adattata.
- **Fatto quando:** una partita 3D 6×6×6 si gioca bene anche da telefono.
- **Rischio:** leggibilità su schermo piccolo → si prototipa la UX prima dell'arte.

### M5 — Multiplayer online
- **Obiettivo:** partite tra persone a distanza.
- **Architettura raccomandata:** **server autoritativo**. Il server conosce le flotte di entrambi e invia a ciascun giocatore solo la parte di traccia che gli spetta. Senza questa scelta, barare in una battaglia navale è banale.
- **Tecnologia raccomandata:** **Godot headless come server**, collegato via WebSocket (funziona anche dal browser). Riusa esattamente lo stesso core: la logica non viene duplicata in un altro linguaggio. Hosting su una VPS economica o su Fly.io, circa 5–10 €/mese all'inizio.
- **Contenuto (in ordine):**
  1. partita privata con codice stanza;
  2. account minimo (anonimo + nickname);
  3. matchmaking casuale;
  4. riconnessione;
  5. *(dopo)* partite **asincrone** stile scacchi per corrispondenza, perfette su mobile.
- **Alternative:** Nakama (server di gioco open source con client Godot) se servono subito account, classifiche e amici. Lo svantaggio è che la logica va riscritta lato server.
- **Fatto quando:** due telefoni su reti diverse giocano una partita completa e nessun client riceve le navi dell'avversario.

### M6 — 4D: il tempo
- **Obiettivo:** la dimensione "firma" del gioco.
- **Contenuto:**
  - asse `t`: la board è una sequenza di istanti;
  - le navi si muovono e diventano diagonali nel piano (spazio, tempo), cioè specchi temporali (§2.4);
  - vista "a fette", con uno slider temporale o una timeline;
  - armi che viaggiano nel tempo;
  - capitolo finale della campagna; modalità multiplayer 4D opzionale.
- **Fatto quando:** un giocatore nuovo capisce il 4D dopo il tutorial senza spiegazioni esterne. Va verificato con playtest reali.
- **Rischio:** il più alto del progetto. Si prototipa su carta o con un mockup **già durante M3–M4**.

### M7 — Mobile e lancio
> **Aggiornamento 2026-12-11:** rimandata, non ha senso ora. Si riprende quando il gioco ha un'anima e dei contenuti.

- **Obiettivo:** prodotto pubblicato.
- **Contenuto:**
  - rifinitura dei controlli touch (testati comunque dalla M1 nel browser del telefono);
  - **nome commerciale definitivo**;
  - grafica, audio, onboarding;
  - Android: test chiuso, poi produzione;
  - iOS se disponibile un Mac;
  - privacy policy, classificazione d'età, analytics minimi, scelta del modello di monetizzazione (premium, pubblicità o cosmetici).
- **Fatto quando:** il gioco è scaricabile da Google Play e giocabile su web (itch.io).

### M8 — Personalizzazione (pianificazione futura)
- **Obiettivo:** rendere il gioco più sofisticato, dopo il 4D.
- **Contenuto** (vedi la parentesi aperta del §2.2-ter):
  - flotta personalizzabile;
  - navi con poteri speciali;
  - trappole;
  - nuovi tipi di proiettile.
- **Da definire:** priorità, bilanciamento, e se arriva prima o dopo il lancio.

### Riepilogo

| Fase | Dimensioni | Modalità | Output |
|---|---|---|---|
| M0 | — | — | infrastruttura |
| M1 | 2D | vs IA | missile + radar riflesso |
| M2 | 2D | vs IA, hot-seat | munizioni, IA a livelli |
| — | — | — | **Anima del gioco** (identità e cicli, prima di M3) |
| M3 | 2D | campagna | 5 livelli |
| M4 | 3D | campagna + vs IA | vista 3D |
| M5 | 2D/3D | **online** | server autoritativo |
| M6 | 4D | campagna (+ online) | tempo |
| M7 | tutte | tutte | store (rimandata) |
| M8 | tutte | tutte | flotta custom, navi speciali, trappole |

---

## 4. Parere sulla complessità

**In sintesi: la meccanica del raggio è l'idea migliore del progetto, ed è la complessità *accumulata* che va gestita, non quella della singola meccanica.**

Cosa funziona:
- Il raggio riflesso trasforma la battaglia navale da gioco **di fortuna** a gioco **di deduzione**. Ogni risposta ("uscito a riga 5") è un indizio da incrociare con gli altri. È lo stesso piacere dei puzzle logici, e dà al gioco un'identità riconoscibile. Il principio è imparentato con giochi da tavolo di deduzione degli anni '70 basati su raggi deviati: una meccanica di per sé non è protetta, ma l'esecuzione e il contesto navale saranno originali.
- La regola è **una sola** e generalizza da sola a 3D e 4D. È il segno di un buon design: niente eccezioni da imparare.

Dove sta il rischio:
- **Carico cognitivo moltiplicato**: riflessioni × dimensioni × tempo × più armi. Ognuna di queste cose da sola è comprensibile, tutte insieme subito no.
- **La leggibilità visiva** conta più della regola. Se il giocatore non *vede* il percorso del raggio, la meccanica sembra arbitraria.
- **Su mobile le sessioni sono brevi**: le partite devono durare 5–10 minuti, non 40.
- **Multiplayer**: la deduzione richiede tempo per pensare, quindi le partite asincrone saranno probabilmente più adatte del tempo reale.

Come lo gestiamo:
1. **La campagna è il tutorial.** Si introduce un concetto alla volta, ed è la progressione a livelli che hai chiesto a renderlo naturale.
2. **Si valida presto**: M1 esiste proprio per verificare se il raggio diverte, prima di costruirci sopra 3D e 4D.
3. **Ogni livello di complessità è opzionale** in multiplayer: modalità classica 2D, modalità "specchi", modalità 3D…
4. **Il 4D è l'ultima fase**, e solo se i playtest di M4 dicono che il 3D è già chiaro.
