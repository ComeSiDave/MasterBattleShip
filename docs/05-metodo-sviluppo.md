# MasterBattleShip — Metodo di sviluppo: come gestire le scelte di design aperte

> Stato: 0.1 — 2026-12-11
> Domanda di partenza: «Come gestiamo lo sviluppo adesso? A spirale? Chiudiamo il prototipo e poi integriamo? O in un altro modo?»
> Contesto: M0, M1 e M2 chiusi in circa 2 giorni. Il radar è debole rispetto al missile: nella simulazione con l'IA, 8 radar fanno risparmiare circa 2 turni su circa 45. Sono sul tavolo cambi grossi: navi che si muovono con tracciamento radar in tempo reale, oppure il radar come carta di un deck-builder.

---

## 0. Sintesi in una pagina

1. **Sì alla spirale, ma in versione leggera e guidata dal rischio.** Ogni giro serve a eliminare **il rischio più grande che resta**. Non c'è una sequenza di feature da completare. Il primo rischio adesso è uno solo: **qual è il cuore divertente del gioco** (radar statico ribilanciato, navi in movimento o deck).
2. **"Chiudere il prototipo e poi integrare" solo a metà.** Va congelato **M2 come baseline giocabile** (tag `v0.2-classic`), che diventa il gruppo di controllo. Le varianti si costruiscono come **prototipi usa-e-getta** che vivono su `main`, separati in `game/proto/` e raggiungibili da un menu "Lab" nascosto. Quando una variante vince, la si **riscrive pulita nel core**, con i test. Non la si "promuove" così com'è.
3. **Gli esperimenti hanno un tempo fisso** (*appetite* stile Shape Up, 1–3 giorni ciascuno) e **criteri di stop scritti prima di iniziare**. Le prove sono due: la simulazione IA (valore di un radar, quota di turni in cui il radar è la scelta giusta) e 5 playtest su telefono.
4. **La roadmap va messa dietro dei cancelli (gate).** Si aggiunge una fase **M2.5 "Trovare il cuore"** prima della campagna. La M3 parte con 5 livelli, non con 30. Gli spike di leggibilità 3D e 4D arrivano **prima** dei contenuti. L'online (M5) dipende da una demo pubblica che dimostri interesse.
5. **Preferire il movimento a turni al tempo reale.** Le navi che si muovono un passo per turno sono esattamente l'asse `t` del §2.4 della roadmap. Il tempo reale invece romperebbe la deduzione, l'asincrono su mobile e il 4D. Il deck-builder si prova prima **su carta**, usando la build hot-seat.
6. **Le decisioni si registrano in ADR brevi** (`docs/decisions/`) e gli esperimenti in schede da mezza pagina (`docs/experiments/`). I documenti 00–03 restano la "verità corrente" e vanno aggiornati solo dopo una decisione.

---

## 1. Perché la domanda è giusta proprio adesso

Il progetto ha due caratteristiche che cambiano il calcolo rispetto a un team classico.

- **Scrivere codice costa pochissimo**: Claude scrive la maggior parte del codice e una milestone si chiude in mezza giornata. Le risorse scarse sono altre: **la tua attenzione**, **le ore di playtest** e **la coerenza della documentazione**. Buttare via codice costa poco, mentre costa molto costruire contenuti (livelli, arte, tutorial) sopra una meccanica che poi cambia.
- **Il cuore del gioco non è ancora confermato.** La simulazione dice che oggi il radar è quasi irrilevante: 8 radar valgono circa 2 turni, cioè circa **0,25 missili per radar**. Se il radar non regge, ogni milestone successiva (campagna "radar-centrica", 3D, 4D come specchi temporali) poggia su una premessa debole.

Per questo la domanda non è tanto "che metodologia scegliere", ma: **in che ordine eliminare i rischi, e come sperimentare senza rompere ciò che funziona.**

Una nota sulla simulazione. L'IA misura **quanto è efficiente una certa euristica**, non quanto il radar valga in assoluto. L'IA deduttiva attuale (`game/core/ai.gd`) sfrutta i raggi in modo grezzo: un raggio deviato aumenta il punteggio della cella-specchio presunta, uno dritto svuota la linea. Il valore del radar che misura è quindi un **limite inferiore**. Prima di dichiarare il radar "morto" serve capire se il limite sta nell'arma o nel risolutore (vedi §4.3).

---

## 2. Le opzioni

Per ogni modello: come funziona, pro e contro **per questo progetto**, e quanto è adatto.

### 2.1 Modello a spirale (Boehm, guidato dal rischio)
**Come funziona.** Ogni giro della spirale ha quattro passi: definire gli obiettivi, **analizzare e ridurre i rischi** (spesso con un prototipo), sviluppare e verificare, pianificare il giro successivo. Il contenuto di ogni giro lo decide il rischio principale del momento, non un piano fisso [Boehm 1988].
**Pro.** È esattamente il problema di oggi: c'è un rischio dominante (il divertimento del radar) e altri rischi in coda (leggibilità 3D/4D, UX mobile, online). La roadmap attuale è già, implicitamente, una spirale: M1 serviva a "capire subito se il raggio diverte".
**Contro.** La versione originale è pensata per grandi contratti, con revisioni formali e molta documentazione. Applicata alla lettera è burocrazia inutile per una persona sola.
**Adatto?** **Sì, come principio guida**: ogni ciclo dichiara quale rischio sta eliminando. Le cerimonie invece no.

### 2.2 "Chiudere il prototipo, poi integrare"
**Come funziona.** Si finisce la versione attuale, la si stabilizza, poi si aggiungono le novità sopra.
**Pro.** Mantiene `main` giocabile e dà una base di confronto stabile.
**Contro.** Se si "chiude" M2 rifinendolo (grafica, campagna), si investe proprio sulla parte che potrebbe cambiare. Se invece le meccaniche nuove si "integrano" direttamente nel core, il core si riempie di casi speciali (navi mobili, carte) prima di sapere se servono.
**Adatto?** **In parte**: va bene congelare M2 come *baseline* e controllo, senza rifinirlo. Va male integrare prima di aver validato.

### 2.3 Prototipi usa-e-getta e prototipi evolutivi
**Come funziona.** Un prototipo **usa-e-getta** serve a rispondere a una domanda e poi si cancella. Un prototipo **evolutivo** cresce fino a diventare il prodotto. Brooks lo diceva già nel 1975: il primo sistema verrà buttato comunque, quindi tanto vale prevederlo [Brooks 1975]. Nell'edizione del 1995 lui stesso ha ammesso che quell'idea presupponeva un processo a cascata.
**Per questo progetto.** Servono **entrambi, su livelli diversi**:
- il **core** (`board.gd`, la traccia, la visibilità, le regole come dati) è **evolutivo**: è testato, generale (N-D) e deve restare;
- le **varianti di gameplay** (navi mobili, deck) vanno costruite **usa-e-getta**: codice rapido, niente test obbligatori, separato dal core.
Visto che riscrivere costa poco, conviene sbilanciarsi verso l'usa-e-getta. Se un'idea vince, Claude la riscrive pulita in poche ore.
**Adatto?** **Sì, è il meccanismo centrale della raccomandazione.**

### 2.4 "Find the fun" e gray-box (come fanno gli studi)
**Come funziona.** Nemmeno i designer esperti sanno in anticipo se un'idea diverte, quindi si prototipa la meccanica centrale nel modo più grezzo possibile: carta, cubi grigi, nessuna arte. Poi la si fa giocare e si osserva [Unity Learn, *Why Prototype?*]. Gli studi mobile portano il principio all'estremo: Supercell ha cancellato molti più giochi di quanti ne abbia pubblicati, alcuni anche in fase avanzata, e festeggia ogni cancellazione con un brindisi per ricordare ciò che ha imparato [Supercell, *Learning from failures*; PocketGamer.biz 2016].
**Pro.** È il modo più economico per rispondere a "il radar diverte?". Il gioco è già gray-box: grafica segnaposto, regole come dati.
**Contro.** Il "divertimento" è soggettivo. Senza criteri scritti prima, si finisce per tenere l'idea preferita.
**Adatto?** **Sì, per M2.5.** Il deck-builder si presta molto bene al **prototipo su carta**: carte disegnate a mano più la build hot-seat come tabellone.

### 2.5 Vertical slice
**Come funziona.** Si costruisce una fetta sottile ma completa (input, regole, feedback, un po' di contenuto) che rappresenta il gioco finale, per verificare che tutti i pezzi stiano insieme.
**Per questo progetto.** M1 era già una vertical slice tecnica. Lo stesso strumento serve di nuovo più avanti, in versione **slice di campagna**: 5 livelli, tutorial, stelle, su telefono, per validare la progressione prima di produrre 30 livelli.
**Adatto?** **Sì, come strumento puntuale**, non come metodo generale.

### 2.6 Dual-track (discovery e delivery)
**Come funziona.** Due tipi di lavoro procedono in parallelo: la **discovery** decide *cosa* costruire validando le idee nel modo più rapido ed economico possibile, la **delivery** costruisce software rilasciabile. Sono due tipi di lavoro, non due team [Cagan, Patton; vedi Patton, *Dual Track Development*].
**Per questo progetto.** Si adatta bene a una persona sola che dirige un agente. In ogni periodo c'è **una** domanda di discovery aperta (per esempio "le navi mobili danno senso al radar?") e **un** lavoro di delivery che non dipende da quella risposta (CI, UX touch, salvataggio, strumenti di simulazione). Così i giorni di playtest non bloccano il resto.
**Contro.** Il rischio è disperdersi. Il limite va tenuto rigido: al massimo un esperimento e un lavoro di delivery alla volta.
**Adatto?** **Sì, come organizzazione della settimana.**

### 2.7 Lean: build-measure-learn
**Come funziona.** Si costruisce il minimo che permette di **misurare** un'ipotesi, si impara, poi si decide se *pivotare* o *perseverare*. L'MVP serve a rispondere a una domanda, non a impressionare [Ries 2011].
**Per questo progetto.** Si applica a due livelli:
- **micro**: ogni esperimento di design è un ciclo build-measure-learn, con la simulazione IA e i playtest come "measure";
- **macro**: prima di investire nell'online (M5, il pezzo più caro da mantenere) conviene una **demo web pubblica** (itch.io) che dica se qualcuno torna a giocare.
**Contro.** Le metriche di mercato (retention, conversione) hanno senso solo con un pubblico. Oggi i giocatori sono pochi, quindi contano più l'osservazione e la simulazione.
**Adatto?** **Sì, soprattutto per decidere quando affrontare l'online e il lancio.**

### 2.8 Shape Up (appetite, betting, cool-down)
**Come funziona.** Invece di stimare quanto costa un'idea, si decide **quanto tempo si è disposti a spenderci** (*appetite*), e quel tempo vincola il design [Shape Up, cap. 3]. Il lavoro si sceglie al *betting table* tra un ciclo e l'altro. Dopo ogni ciclo c'è un periodo di *cool-down* per sistemare bug e riflettere [Shape Up, cap. 8]. Se un progetto sfora, di norma non si estende in automatico.
**Per questo progetto.** I cicli originali di 6 settimane sono troppo lunghi per questo ritmo, ma tre idee si trasferiscono intatte:
- **appetite fisso** per ogni esperimento (1–3 giorni): se non dà una risposta entro quel tempo, quella è già una risposta;
- **betting esplicito**: a fine ciclo si sceglie *una* scommessa scritta, non "continuiamo un po' su tutto";
- **cool-down** di mezza giornata dopo ogni scommessa, per pulizia, documenti e test.
**Adatto?** **Sì, come regola sul tempo.**

### 2.9 Altro di rilevante
- **Bilanciamento guidato dai dati.** Mega Crit ha bilanciato *Slay the Spire* raccogliendo dati su ogni partita e trasformandoli in modifiche precise a singole carte e nemici, insieme ai playtest e al feedback della community [Giovannetti, GDC 2019]. Qui l'equivalente a costo zero è la **simulazione IA headless**, che c'è già in `test_ai.gd`.
- **Playtest piccoli e frequenti.** In usabilità, circa 5 utenti scoprono la maggior parte dei problemi: meglio tanti test piccoli che uno grande [Nielsen 2000]. Vale per la leggibilità del raggio e del 4D, meno per il bilanciamento.
- **Kanban/trunk-based**: è già la convenzione del progetto (`main` sempre giocabile, branch brevi). Non va sostituito, va solo completato con gli esperimenti.

### 2.10 Confronto rapido

| Modello | Risolve il problema di oggi? | Costo per una persona sola | Ruolo nella raccomandazione |
|---|---|---|---|
| Spirale (Boehm) | sì, mette il rischio al centro | alto se formale, basso se leggero | **cornice** |
| Chiudi e integra | solo come baseline | basso | **congelare M2, non rifinirlo** |
| Usa-e-getta / evolutivo | sì | basso (il codice costa poco) | **meccanismo** |
| Find the fun / gray-box | sì | molto basso | **M2.5** |
| Vertical slice | più avanti | medio | **slice di campagna, spike 3D/4D** |
| Dual-track | sì | basso, se ha un limite | **organizzazione settimanale** |
| Lean BML | sì (micro), dopo (macro) | basso | **decide l'ordine di M5/M7** |
| Shape Up | sì (appetite) | basso | **regola sul tempo** |

---

## 3. Raccomandazione per MasterBattleShip

### 3.1 Il principio
> **Ogni ciclo elimina un rischio, con un tempo fisso, e si chiude con una decisione scritta.**

Il metodo è una **spirale leggera** in cui ogni giro è una scommessa in stile Shape Up. Si gioca in **dual-track** (un esperimento e un lavoro di delivery). Gli esperimenti sono **prototipi usa-e-getta** misurati con la simulazione IA e con i playtest. Il core cresce in modo **evolutivo**, e solo con ciò che ha vinto.

### 3.2 Rischi in ordine

Ordinati per **impatto × incertezza**, e per quanto costa scoprirlo tardi.

| # | Rischio | Perché sta qui | Costo per verificarlo ora | Come si elimina |
|---|---|---|---|---|
| **R1** | **Cuore divertente / identità**: il radar ha senso? Con quale meccanica? | Tutto il resto ci si appoggia sopra (campagna, 3D, 4D come specchi temporali). La simulazione dice che oggi il radar vale circa 0,25 missili. | basso | **M2.5**: 3 esperimenti con appetite fisso (§3.3) |
| **R2** | **Compatibilità della meccanica scelta con il resto della visione** (a turni, asincrono su mobile, N-D, server autoritativo) | Il tempo reale o un deck cambiano architettura, campagna e multiplayer | basso (è un'analisi) | criterio esplicito nella scelta di M2.5 (§3.4) |
| **R3** | **Leggibilità 3D su telefono** | Se il 3D non si legge su uno schermo piccolo, M4 va ripensato | medio | **spike gray-box 3D** (2–3 giorni) prima della campagna completa |
| **R4** | **Comprensione del 4D/tempo** | Il rischio più alto per la roadmap stessa. Se si sceglie "navi in movimento", una parte si anticipa da sola | medio | **spike su carta o mockup** + 5 playtest, prima di M4 completo |
| **R5** | **UX mobile** (touch su un bordo di 10 celle, raggio leggibile, partite di 5–10 minuti) | Il deploy web permette già di provarla su telefono a costo zero | basso | si controlla in **ogni** playtest, perché i playtest si fanno su telefono |
| **R6** | **Progressione e campagna** (la curva di difficoltà regge?) | I contenuti sono la parte più costosa da buttare | medio | **slice di campagna**: 5 livelli prima di 30 |
| **R7** | **Online** (server, costi, cheating, riconnessione) | È un rischio tecnico noto e con soluzioni standard: Godot headless come server [Godot docs]. Però costa mantenerlo | alto | solo **dopo** una demo pubblica che mostri interesse. Prima l'asincrono |
| **R8** | **Lancio** (nome/marchio, iOS senza Mac, store) | Vincoli già noti, non di design | basso | checklist in M7. Il **nome** si decide prima della demo pubblica |

### 3.3 M2.5 "Trovare il cuore": gli esperimenti

Gli esperimenti vanno fatti **in ordine di costo crescente**, e ci si ferma appena uno passa il gate.

| Exp | Ipotesi | Cosa si costruisce | Appetite |
|---|---|---|---|
| **E0. Risolutore** | «Il radar sembra debole perché l'IA deduce male, non perché l'arma è debole» | Un'IA o un oracolo che campiona flotte coerenti con le osservazioni (Monte Carlo) e misura quanto restringe il campo un raggio rispetto a un missile. Non serve un risolutore perfetto: basta capire se il valore sale di molto | 1 giorno |
| **E1. Ritocchi sui parametri** | «Il radar diventa una scelta reale se si cambiano budget o informazione» | Varianti `MatchRules` in `.tres`, senza codice nuovo. Per esempio: meno missili (budget più stretto, come prevede il §2.2-bis), oppure un radar che dice anche **a che distanza** ha incontrato il primo specchio o muro, oppure **missili che costano di più dei radar** | 0,5–1 giorno |
| **E2. Navi in movimento a turni** | «Se le navi si spostano, il radar (informazione aggiornata) diventa indispensabile e il missile alla cieca perde valore» | Modalità Lab: ogni N turni ogni nave avanza di 1 cella lungo il suo asse. Il radar mostra l'uscita **al turno corrente** | 2–3 giorni |
| **E3. Radar come carta (deck)** | «La varietà di radar a carte rende ogni turno una scelta interessante» | **Prima su carta**: 8–12 carte disegnate (raggio doppio, raggio che si ferma al primo contatto, sonar a croce…) giocate sopra la build hot-seat. Si passa al digitale **solo se** la carta convince | 1 giorno su carta, poi eventualmente 2–3 giorni digitale |

Il **tempo reale** non è un esperimento a parte in M2.5. Si prova solo se E2 (movimento a turni) passa e resta il dubbio che il tempo reale aggiunga qualcosa.

### 3.4 Perché a turni prima del tempo reale

| Criterio | Movimento a turni | Tempo reale |
|---|---|---|
| Deduzione (il punto di forza secondo la roadmap §4) | resta: c'è tempo per pensare | diventa riflessi e attenzione |
| 4D (M6): "nave che si muove = specchio nel piano (x, t)" | **coincide**: il turno *è* l'asse `t`. M2.5 diventa un anticipo del 4D | il tempo è continuo, il modello N-D a celle discrete non lo copre |
| Multiplayer asincrono "stile scacchi per corrispondenza" (M5) | compatibile | impossibile |
| Server autoritativo | semplice: comandi a turni | netcode in tempo reale, latenza, molto più complesso |
| Sessioni mobile da 5–10 minuti | ok | ok, ma più stressante |
| Codice core | additivo (una funzione `step()` sulla board) | ciclo di gioco nuovo, la view cambia natura |

Il movimento a turni è la variante che **conferma** la visione (il tempo come dimensione). Il tempo reale ne genera un'altra. Se il tempo reale venisse scelto, sarebbe un **pivot** da registrare come ADR, con la roadmap riscritta.

Sul **deck-builder** vale lo stesso ragionamento, con una differenza: è compatibile con turni, asincrono e N-D, ma **sposta la campagna** verso una struttura roguelite (run, draft, mazzo) invece che a livelli fissi, e **anticipa M8** (personalizzazione). Fa crescere molto il lavoro di bilanciamento. È proprio il caso in cui la simulazione IA diventa indispensabile (§4.3).

### 3.5 Come la spirale elimina i rischi in ordine

```
Giro 1  M2.5 Trovare il cuore      → R1, R2      (E0 → E1 → E2 → E3, ci si ferma al primo che passa)
Giro 2  Consolidamento             → riscrittura pulita nel core della variante vincente + test + ADR
Giro 3  Slice di campagna (M3a)    → R6, R5      (5 livelli, tutorial, stelle, su telefono)
Giro 4  Spike 3D gray-box          → R3          (6×6×6, camera + layer, solo segnaposto)
Giro 5  Spike 4D carta/mockup      → R4          (se E2 ha vinto, parte già avanti)
Giro 6  Demo web pubblica (itch)   → R8 (nome), primo segnale Lean su R7
Poi     M3 completo, M4, M5 (prima l'asincrono), M6, M7, M8 secondo i gate (§4.4)
```

---

## 4. Meccanica pratica

### 4.1 Sperimentare senza rompere `main`

Un vincolo concreto decide quasi tutto: **solo `main` viene pubblicato su GitHub Pages** (vedi il job `deploy` in `.github/workflows/`). Un branch non è giocabile da telefono senza altro lavoro sulla CI. Le opzioni a confronto:

| Strumento | Quando usarlo | Pro | Contro |
|---|---|---|---|
| **Branch breve** (`exp/e2-moving`) | mentre il prototipo **non è ancora giocabile** (ore, non giorni) | isola il codice a metà | non si deploya, non si playtesta da telefono. Se vive a lungo, il merge si complica |
| **Variante dati** (`.tres` di `MatchRules`) | esperimenti **solo sui parametri** (E1) | zero codice, si confronta in simulazione | copre solo ciò che è già parametrizzato |
| **Modalità Lab** (`game/proto/<exp>/` + voce in un menu "Lab") | prototipi **giocabili** (E2, E3 digitale) | si deploya con `main`, si playtesta col link, la baseline resta intatta | serve disciplina sui confini (vedi regole sotto) |
| **Feature flag** nel codice principale | da evitare per le varianti di gameplay | — | i flag di gioco tendono a diventare permanenti. I *toggle* richiedono una gestione esplicita del loro ciclo di vita, altrimenti diventano debito [Hodgson 2016] |

**Raccomandazione: branch brevi + modalità Lab su `main`.**

Regole per la cartella `game/proto/`:
1. **Il core non importa mai `proto/`.** `proto/` può usare il core.
2. In `proto/` si può **copiare e modificare** codice del core (per esempio una `board_moving.gd`) invece di toccare l'originale. La duplicazione è voluta: è codice usa-e-getta.
3. Le modifiche al core durante un esperimento sono ammesse solo se **additive e testate** (per esempio un nuovo campo nei dati) e non cambiano il comportamento della baseline. I test esistenti devono restare verdi.
4. Il menu Lab si apre con un gesto o un parametro nascosto (per esempio una pressione lunga sul titolo, oppure `?lab=1` letto via `JavaScriptBridge` sul web). Non deve confondere chi gioca la baseline.
5. **Quando si chiude un esperimento**, sia che vinca sia che perda, la cartella `proto/<exp>/` **si cancella** e si mette un tag (`exp/e2-moving-killed` o `exp/e2-moving-won`). La storia resta in git. Se vince, la versione definitiva viene riscritta nel core con i test.
6. La baseline si congela con un tag: **`v0.2-classic`**. È il gruppo di controllo di ogni confronto.

### 4.2 Decidere go/no-go

**I criteri si scrivono prima di costruire**, nella scheda dell'esperimento (§4.5). Se si scrivono dopo, si finisce sempre per promuovere l'idea a cui si è affezionati.

Ogni esperimento si valuta su tre segnali:

**a) Simulazione IA (ogni variante, prima del playtest)**

| Metrica | Definizione | Oggi (indicativo) | Soglia proposta per "radar vivo" |
|---|---|---|---|
| **Valore del radar** V | (turni medi senza radar − turni con R radar) / R, in turni risparmiati per radar | ~0,25 | **≥ 1**: un radar vale almeno un missile |
| **Quota di scelta del radar** | % di turni in cui l'IA migliore sceglie il radar, quando ne ha | da misurare | **15–40%**: né ignorato né dominante |
| **Margine di budget** | munizioni avanzate dall'IA deduttiva rispetto al budget del livello | — | piccolo ma positivo, come prevede il §2.2-bis |
| **Durata** | turni medi per partita | ~45 | compatibile con 5–10 minuti su telefono |

Avvertenza: V misura l'IA quanto l'arma. Per questo **E0 viene per primo**. Se un risolutore migliore porta V oltre 1, il problema era dell'IA (e dell'interfaccia: il giocatore umano ha gli strumenti per dedurre?), non della meccanica.

**b) Playtest (5 persone, sul telefono, con il link Pages)**
- **Comportamento** (si osserva, non si chiede): il giocatore usa il radar *di sua iniziativa* dopo i primi 10 turni? Quante volte?
- **Comprensione**: alla fine sa spiegare una deduzione fatta? ("lì c'era uno specchio perché il raggio è uscito sulla riga 5")
- **Desiderio**: «Vuoi rigiocare?». La risposta conta meno del fatto che la persona *rigiochi davvero* senza che glielo si chieda.
- Soglia proposta: **almeno 3 su 5** per comportamento e comprensione.
- Tempo: 20 minuti per persona. Prima di passare agli estranei, può bastare il gruppo di amici e familiari.

**c) Il tuo giudizio di direttore**, dichiarato **dopo** aver visto a) e b), e registrato nell'ADR.

**Regola di decisione:**
- **a) e b) passano** → GO: la variante diventa il nuovo cuore, si consolida (giro 2).
- **a) passa e b) no** → il problema è di leggibilità o UX: un solo giro in più, solo sulla presentazione.
- **a) non passa** → NO-GO, si passa all'esperimento successivo.
- **Appetite finito senza risposta** → NO-GO di default. Si può riproporre la scommessa solo con un'ipotesi nuova.

**Ritmo.** Un esperimento ogni 1–3 giorni, con un playtest a fine esperimento. Una "betting table" settimanale (15 minuti, da solo, con questo documento aperto) per scegliere la prossima scommessa.

### 4.3 La simulazione IA come strumento di bilanciamento
- **Un solo script headless** (oggi la logica sta in `_play` di `test_ai.gd`) che gioca N partite per ogni combinazione `{regole, livello IA, budget}` e stampa una tabella con le metriche del §4.2. Va **separato dai test**: i test verificano che il codice sia corretto, la simulazione misura il design.
- Si usa per **confrontare le varianti di E1/E2/E3 alla pari**, sempre contro la baseline `v0.2-classic`.
- Più avanti è lo stesso strumento che **tara il budget di ogni livello della campagna**: munizioni usate dall'IA deduttiva più un margine (lo prevede già il §2.2-bis della roadmap).
- Con un deck-builder diventa indispensabile: si misura il valore di ogni carta come si fa con le carte di *Slay the Spire* [Giovannetti, GDC 2019], ma su partite simulate.
- Limite: l'IA misura quanto un livello è **risolvibile ed efficiente**, non quanto è **divertente**. Per il divertimento serve il playtest.

### 4.4 Roadmap M3–M8: riordino e gate

| Fase | Cosa cambia | Gate per entrare |
|---|---|---|
| **M2.5 Trovare il cuore** *(nuova)* | E0–E3 (§3.3) | — |
| **Consolidamento** | riscrittura della variante vincente nel core, test, ADR, aggiornamento di 01 e 03 | **Gate F (fun)**: un esperimento ha superato §4.2 |
| **M3a Slice di campagna** | 5 livelli, tutorial, stelle, salvataggio | Gate F |
| **Spike 3D** (da M4) | 6×6×6 gray-box, camera + layer, su telefono | Gate F. Va fatto prima dei 20–30 livelli |
| **Spike 4D** (da M6) | carta o mockup, 5 playtest | Gate F. Se E2 ha vinto, si parte dal movimento a turni già pronto |
| **Demo pubblica web** (itch.io) | nome provvisorio non problematico per il marchio, slice di campagna | **Gate C (campagna)**: 3/5 finiscono la slice senza aiuto |
| **M3 completo** (20–30 livelli 2D) | produzione di contenuti | Gate C |
| **M4 3D completo** | | **Gate 3D**: lo spike 3D si legge su telefono (3/5) |
| **M5 Online** | **prima l'asincrono**, poi il tempo reale con codice stanza | **Gate L (Lean)**: la demo pubblica mostra persone che tornano a giocare |
| **M6 4D** | | **Gate 4D**: lo spike 4D si capisce dopo il tutorial (già criterio del §M6) |
| **M7 Mobile e lancio** | invariato | contenuti e gate precedenti |
| **M8 Personalizzazione** | **se E3 (deck) vince, M8 diventa parte del cuore** e va assorbita nelle fasi precedenti | — |

Cambi principali rispetto a `01-roadmap-M0-M7.md`:
1. **M2.5 si inserisce prima di M3.** Nessun contenuto di campagna finché il cuore non è deciso.
2. **M3 si divide in due**: prima 5 livelli (validano la progressione), poi gli altri 25 (produzione).
3. **Gli spike 3D e 4D vengono anticipati** prima della produzione di contenuti. La roadmap lo suggerisce già per il 4D ("si prototipa già durante M3–M4"), qui diventa un gate.
4. **L'online dipende da un segnale di interesse** e parte in asincrono, perché è la scelta più coerente con la deduzione e con il mobile (roadmap §4).
5. **Se vince il movimento a turni, il 4D si avvicina**: il "tempo" non è più solo l'ultima fase, ma la dimensione su cui il gioco si regge.

### 4.5 Dove si registrano le decisioni

Struttura minima, senza strumenti nuovi:

```
docs/
├── 00–03 …                  # "verità corrente": si aggiornano DOPO una decisione
├── 05-metodo-sviluppo.md    # questo documento
├── decisions/               # ADR: una decisione = un file, non si riscrive
│   └── 0001-<titolo>.md
└── experiments/             # una scheda per esperimento
    └── E2-navi-mobili.md
```

**ADR** (formato Nygard: *Contesto, Decisione, Conseguenze*, in un file markdown nel repo [Nygard 2011; Fowler, *ADR*]). Al massimo 15–20 righe. Quando una decisione cambia, non si modifica il vecchio ADR: se ne scrive uno nuovo che lo *sostituisce*, così resta traccia del perché.

Primi ADR candidati, da scrivere quando le decisioni vengono prese:
- `0001` metodo di sviluppo: spirale leggera + modalità Lab (questo documento);
- `0002` esito di M2.5: quale cuore e perché, con i numeri;
- `0003` movimento a turni o tempo reale (se si arriva a porsi la domanda).

**Scheda esperimento** (mezza pagina, **scritta prima** di iniziare):

```
# E2 — Navi in movimento a turni
Ipotesi:        …
Appetite:       2 giorni (scadenza: AAAA-MM-GG)
Cosa costruisco: … (cartella game/proto/e2_moving/)
Metriche e soglie: V ≥ 1; quota radar 15–40%; 3/5 playtest usano il radar di propria iniziativa
Criterio di stop: …
Risultato:      (compilato alla fine: numeri, note dei playtest)
Decisione:      GO / NO-GO / un giro in più → link ADR
```

**Regola di coerenza.** I documenti 01 (roadmap) e 03 (GDD) descrivono **solo ciò che è deciso**. Le ipotesi vivono nelle schede esperimento. In questo modo Claude, che legge i documenti per scrivere il codice, non implementa per sbaglio un'idea ancora in prova.

### 4.6 Una settimana tipo

| Momento | Discovery (1 esperimento) | Delivery (1 lavoro indipendente) |
|---|---|---|
| Lunedì (15 min) | betting: si sceglie l'esperimento, si scrive la scheda | si sceglie un lavoro che non dipende dall'esito (per esempio lo script di simulazione, la UX touch del bordo, il salvataggio) |
| Lun–Mer | Claude costruisce il prototipo in `proto/` e la simulazione gira | Claude porta avanti la delivery su branch brevi |
| Mer–Gio | 5 playtest col link Pages | — |
| Venerdì (mezza giornata) | cool-down: risultato nella scheda, ADR, pulizia di `proto/`, aggiornamento di 01 e 03 se GO | merge, test verdi |

---

## 5. In una frase

**Non chiudere il prototipo per poi integrarci sopra. Congelalo come baseline, metti alla prova le alternative come prototipi usa-e-getta con tempo e criteri fissi, consolida nel core solo ciò che vince, e affronta i contenuti, il 3D, il 4D e l'online solo dopo aver superato i gate che eliminano un rischio alla volta.**

---

## Fonti

- Boehm, B. W. (1988). *A Spiral Model of Software Development and Enhancement*. IEEE Computer 21(5), 61–72. PDF: https://faculty.washington.edu/hazeline/misc/reserve/boehm_spiralmodel.pdf — sintesi: https://en.wikipedia.org/wiki/Spiral_model
- Brooks, F. P. (1975/1995). *The Mythical Man-Month*, cap. 11 "Plan to Throw One Away". Sintesi: https://en.wikipedia.org/wiki/The_Mythical_Man-Month
- Unity Learn. *Why Prototype?* https://learn.unity.com/tutorial/why-prototype
- Supercell. *Learning from failures*. https://supercell.com/en/news/learning-from-failures/
- PocketGamer.biz. *5 lessons from Ilkka Paananen's BAFTA Games Lecture* (2016). https://www.pocketgamer.biz/5-lessons-from-ilkka-paananens-bafta-games-lecture
- Patton, J. *Dual Track Development*. https://jpattonassociates.com/dual-track-development/
- Ries, E. (2011). *The Lean Startup*. Sintesi: https://en.wikipedia.org/wiki/Lean_startup
- Singer, R. *Shape Up*, Basecamp. Cap. 3 "Set Boundaries" (appetite): https://basecamp.com/shapeup/1.2-chapter-03 — Cap. 8 "The Betting Table": https://basecamp.com/shapeup/2.2-chapter-08
- Hodgson, P. (2016). *Feature Toggles (aka Feature Flags)*, su martinfowler.com. https://martinfowler.com/articles/feature-toggles.html
- Giovannetti, A. (2019). *Slay the Spire: Metrics Driven Design and Balance*, GDC 2019. https://gdconf.com/news/learn-slay-spires-successful-metrics-driven-approach-game-balancing-gdc-2019 — resoconto: https://gamedeveloper.com/design/how-i-slay-the-spire-i-s-devs-use-data-to-balance-their-roguelike-deck-builder
- Nielsen, J. (2000). *Why You Only Need to Test with 5 Users*. https://www.nngroup.com/articles/why-you-only-need-to-test-with-5-users/
- Nygard, M. (2011). *Documenting Architecture Decisions*. Sintesi e riferimenti: https://www.martinfowler.com/bliki/ArchitectureDecisionRecord.html
- Godot Engine docs. *Exporting for dedicated servers*. https://docs.godotengine.org/en/4.4/tutorials/export/exporting_for_dedicated_servers.html
- Per contesto sul raggio deduttivo: *Black Box* (Eric Solomon, anni '70), gioco di deduzione con raggi sparati dai bordi di una griglia. https://en.wikipedia.org/wiki/Black_Box_(game)
