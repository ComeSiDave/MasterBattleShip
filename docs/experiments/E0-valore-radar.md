# E0 — Quanto vale davvero il radar?

> Stato: concluso — 2026-12-11. Contesto: `docs/04-opzioni-radar-missili.md`, `docs/05-metodo-sviluppo.md` §3.3.

## Domanda
Il radar sembrava debole: 8 radar facevano risparmiare circa 2 turni su 45 (≈0,26 turni per radar, mentre ogni radar costa 1 turno). È il radar a essere debole, o era l'IA a usarlo male?

## Cosa è cambiato nell'IA difficile
- **Prima**, dai raggi ricavava solo due cose: "linea vuota" se il raggio era passato dritto, e "specchio all'incrocio" se aveva fatto una sola svolta. Ignorava i raggi tornati indietro e quelli con più rimbalzi.
- **Ora**, quando ci sono osservazioni radar, la scelta del colpo funziona così:
  1. genera 120 flotte casuali compatibili con tutto ciò che sa (acqua, relitti, celle vietate);
  2. su ciascuna rigioca **tutti** i raggi sparati;
  3. pesa le celle in base a quanto quelle flotte spiegano le uscite osservate.

  Così entrano nel calcolo anche i ritorni e i rimbalzi multipli.
- La soglia che decide quando sparare il radar ora è regolabile (`radar_ratio`).

## Metodo
`godot --headless --path game -s res://tools/simulate.gd`
- 20 partite per configurazione, con le stesse flotte (seed fisso) in tutte le varianti.
- L'IA gioca da sola fino ad affondare la flotta, con 8 radar e missili illimitati.
- **Valore del radar = turni risparmiati ÷ radar usati.** Sopra 1 il radar ripaga il turno che costa.

## Risultati

| Configurazione | Senza radar | Soglia 3 | Soglia 5 | Soglia 8 |
|---|---|---|---|---|
| Classica 10×10, 5 navi | 46,0 turni | 43,3 (7,9 radar) → **0,34** | 40,5 (6,3 radar) → **0,86** | 44,0 (0,5 radar) → 3,90* |
| 12×12, 7 navi | 66,8 | 58,3 (8,0) → **1,06** | 58,1 (7,5) → **1,15** | 63,9 (3,3) → 0,89 |
| 3D 6×6×6, 4 navi | 81,0 | 64,1 (8,0) → **2,13** | 88,0 (1,1) → −6,67* | 81,0 (0) → — |

\* Questi valori si basano su meno di un radar o un radar per partita, quindi sono dominati dal rumore. Con 20 partite l'errore sulla media dei turni è di circa ±2.

## Lettura
1. **Il vecchio numero sottostimava il radar di circa 3 volte.** Nel 10×10 il radar passa da 0,26 a **0,86 turni per radar**: quasi in pari, ma non ancora conveniente.
2. **Il valore del radar cresce con griglia, flotta e dimensioni**, come avevi intuito:
   - **0,86 nel 10×10;**
   - **1,1 nel 12×12** con più navi;
   - **2,1 nel 3D:** 8 radar fanno risparmiare 17 turni su 81.

   Il radar è debole soprattutto nel 2D piccolo, cioè all'inizio della campagna.
3. **Attenzione al 3D con soglia 5:** con un solo radar l'IA è andata peggio che senza radar. Il motivo è che, appena esiste un raggio, l'IA passa dal calcolo esatto delle posizioni al campionamento, che con 120 flotte su 216 celle è più impreciso. È un limite dell'IA, non del radar. Si corregge combinando i due metodi oppure aumentando i campioni.
4. **La soglia giusta dipende dalla configurazione:** 5 nel 2D, 3 nel 3D. Nei livelli della campagna andrà tarata livello per livello con lo script.

## E0b — Meno navi, oppure griglia più grande?
Domanda dell'utente: togliere navi nel 10×10 dà lo stesso effetto che ingrandire la griglia? Finora avevamo sempre tenuto 5 navi. Stesso metodo; la percentuale indica quante celle sono occupate da navi.

| Configurazione | Densità | Senza radar | Valore radar (soglia 3 / 5) |
|---|---|---|---|
| 8×8, 5 navi | 27% | 32,3 turni | **−0,27 / −0,28** |
| 10×10, 5 navi (classica) | 17% | 46,0 | 0,34 / **0,86** |
| 12×12, 7 navi | 16% | 66,8 | 1,06 / **1,15** |
| 10×10, 3 navi (5,4,3) | 12% | 34,4 | 0,86 / **1,42** |
| 12×12, 5 navi | 12% | 58,5 | 1,76 / **2,24** |
| 10×10, 3 navi piccole (4,3,2) | 9% | 38,6 | 2,34 / **2,56** |

**Lettura:**
- **La leva principale è la densità di navi, e l'utente aveva ragione.** Con meno navi nello stesso 10×10 il radar passa da 0,86 a 1,4–2,6 turni per radar.
- **In una griglia affollata (27%) il radar è inutile:** il raggio sbatte subito contro qualcosa e non dice niente.
- **Anche la grandezza della griglia conta un po'**, a parità di densità: con il 12% vale 1,42 nel 10×10 e 2,24 nel 12×12.
- **Leva pratica per la campagna:** la densità regola da sola il peso del radar rispetto ai missili. Pochi navi e sparse rendono il radar forte; flotta fitta rende forti i missili.

## Implicazioni (da discutere, non decise)
- **La densità di navi è la manopola principale del bilanciamento radar/missili**, prima ancora delle regole (E0b). Livelli con flotte rade = livelli "da radar".
- Il problema da risolvere è più stretto di quanto sembrava: **il radar nel 2D piccolo**. Nel 3D funziona già.
- **Strade possibili per il 2D:**
  - la campagna 2D introduce il radar quando le griglie sono già più grandi;
  - un'opzione "economica" di `docs/04`, come C (mezzo turno) o una forma **non troppo semplificata** di D. Per esempio "vicino/lontano", oppure la distanza **solo** per i raggi che tornano indietro, invece della distanza esatta.
- **E2 (navi in movimento) ed E3 (deck builder):** l'utente non è convinto che abbiano senso. Restano sospesi, nessun lavoro previsto.

## Limiti
- 20 partite per cella della tabella: va bene per le tendenze, non per le differenze piccole.
- È l'IA a giocare, non una persona: un giocatore umano deduce meglio da pochi raggi, ma sfrutta peggio molti raggi incrociati.
- Il campionamento ha un tetto (vedi punto 3 della Lettura); è segnato nel codice.
