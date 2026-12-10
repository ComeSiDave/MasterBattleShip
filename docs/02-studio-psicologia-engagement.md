# Perché Candy Crush "prende"? Studio sulla psicologia dell'engagement

> Stato: 0.1 — 2026-12-10
> Scopo: capire perché i puzzle a livelli mobile (Candy Crush, Angry Birds, Two Dots, Royal Match, Wordle, Threes/2048) fanno venire voglia di giocare, e quali di questi meccanismi usare in MasterBattleShip.
> Metodo: ricerca online, dando la precedenza a paper peer-reviewed, poi a talk GDC e postmortem, poi ad articoli seri. Ogni fonte in bibliografia ha un link verificato. Dove manca una fonte lo segnalo come **[osservazione]**.

---

## 1. Sintesi

Questi giochi non creano dipendenza con un solo trucco. Funzionano perché **sommano**, in sessioni da 1–3 minuti, diversi meccanismi psicologici ben documentati:

1. **Soddisfano bisogni di base.** Ti fanno sentire bravo (competenza) e libero di scegliere (autonomia), e questo da solo predice quanto un gioco piace e quanto ci si gioca [Ryan et al. 2006; Przybylski et al. 2010].
2. **Tengono la sfida al limite delle tue capacità** (flow): i livelli sono quasi sempre "difficili ma fattibili" [Sweetser & Wyeth 2005; Wilson et al. 2019].
3. **Danno ricompense variabili e imprevedibili**, come le cascate fortunate. Il cervello reagisce di più a ciò che non si aspetta [Schultz et al. 1997; Hopson 2001].
4. **Fanno perdere "per un soffio".** Il quasi-successo frustra, ma spinge a riprovare più di qualunque altro esito [Clark et al. 2009; Larche et al. 2017].
5. **Mostrano sempre un progresso visibile verso una meta vicina**: mappa, stelle, livello successivo [Kivetz et al. 2006; Nunes & Drèze 2006]. In più c'è la spinta a riprendere ciò che si è interrotto [Ghibellini & Meier 2025].

Il **limite di mosse** è il cuore di tutto: trasforma ogni livello in un problema di ottimizzazione con un esito binario e immediato. È lo stesso ruolo che hanno le **munizioni limitate** in MasterBattleShip.

La linea rossa arriva quando si **vende la via d'uscita dalla frustrazione** che il design stesso ha creato: vite a tempo, mosse extra a pagamento dopo un quasi-successo, loot box. La UE si sta muovendo esattamente contro queste pratiche (§4).

---

## 2. Le meccaniche psicologiche

### 2.1 Bisogni psicologici di base (Self-Determination Theory / PENS)
**Cos'è.** Secondo la Self-Determination Theory, un'attività è motivante in sé quando soddisfa tre bisogni: **competenza** (sentirsi capaci), **autonomia** (scegliere liberamente) e **relazione** (connessione con gli altri). Ryan, Rigby e Przybylski hanno misurato questi bisogni nei videogiochi con il questionario PENS.

**Evidenza.** In quattro studi, la soddisfazione di competenza e autonomia predice quanto il gioco piace, la voglia di continuare a giocarci e il benessere dopo la sessione [Ryan et al. 2006]. Il modello successivo spiega con gli stessi bisogni sia l'attrattiva dei giochi sia i loro effetti sul benessere. Quando invece i bisogni nella vita reale sono poco soddisfatti, aumenta il rischio di gioco ossessivo [Przybylski et al. 2010].

**Come la usano.** Candy Crush dà **competenza** con regole che si imparano in pochi secondi e un feedback immediato su ogni mossa. Dà **autonomia** perché ci sono molte mosse valide e più strategie possibili. La **relazione** arriva in forma leggera: classifiche degli amici sulla mappa, vite chieste agli amici **[osservazione]**. Wordle punta quasi tutto sulla relazione, grazie al risultato condivisibile a quadratini colorati.

### 2.2 Flow e sfida calibrata
**Cos'è.** Il *flow* [Csikszentmihalyi 1990] è lo stato di assorbimento totale che si raggiunge quando la sfida è commisurata all'abilità, gli obiettivi sono chiari e il feedback è immediato.

**Evidenza.** Il modello GameFlow traduce il flow in otto elementi per i giochi: concentrazione, sfida, abilità, controllo, obiettivi chiari, feedback, immersione e interazione sociale [Sweetser & Wyeth 2005]. In un contesto diverso (compiti di apprendimento binari), Wilson et al. [2019] mostrano che si impara più in fretta quando si **sbaglia circa il 15% delle volte** (la "regola dell'85%"). Il risultato è stato dimostrato per compiti semplici e va usato come **euristica**, non come legge.

**Come la usano.** Ogni livello di Candy Crush ha un solo obiettivo chiaro e un numero di mosse visibile. King misura la qualità dei livelli con metriche come il "tempo per superarlo" e il "tempo prima di abbandonare", individua i livelli meno divertenti e li corregge di continuo. Secondo i loro dati, **i livelli lunghi divertono meno** e quelli difficili devono essere corti [Long 2024, sul talk GDC 2024 di Wedekind e Guardiola].

### 2.3 Rinforzo variabile e ricompense imprevedibili
**Cos'è.** Nel condizionamento operante, le ricompense date a intervalli **variabili** (*variable ratio*) producono il comportamento più persistente e più resistente all'estinzione [Ferster & Skinner 1957]. A livello neurale, i neuroni dopaminergici rispondono all'**errore di previsione** della ricompensa, cioè a quanto la ricompensa è migliore di quella attesa, più che alla ricompensa in sé [Schultz et al. 1997].

**Evidenza nei giochi.** Hopson [2001] ha introdotto questi schemi nel game design in un articolo molto discusso. Nella sua retrospettiva del 2012 precisa che il designer resta responsabile del sistema di ricompense che crea. King, Delfabbro e Griffiths [2010] collocano le "feature di ricompensa e punizione" tra le cinque famiglie di caratteristiche strutturali dei videogiochi legate al gioco problematico.

**Come la usano.** In Candy Crush la disposizione iniziale e le caramelle che cadono sono casuali. Le **cascate** (combo che si innescano da sole) sono ricompense non guadagnate e imprevedibili. Tommy Palm (King) ha descritto la filosofia così: togliere la fortuna dal processo di sviluppo e **dosarla con equilibrio dentro mappa e livelli** [Game Developer 2013, sul postmortem GDC 2013]. In Threes e 2048 è la tessera successiva a essere variabile.

### 2.4 Near-miss (quasi-vittoria)
**Cos'è.** Un fallimento che "sembra" quasi un successo.

**Evidenza.** Nelle slot machine i near-miss risultano **meno piacevoli** delle sconfitte nette, ma **aumentano la voglia di giocare** e attivano circuiti cerebrali legati alla vincita [Clark et al. 2009]. Nello studio su Candy Crush di Larche, Musielak e Dixon [2017], i near-miss sono l'esito più frustrante, alzano l'attivazione fisiologica (battito cardiaco) e producono **la spinta più forte a continuare**. Gli autori concludono che possono contribuire a far giocare più a lungo del previsto.

**Come la usano.** A fine livello Candy Crush mostra quanto mancava all'obiettivo. In quel momento il gioco propone spesso di acquistare mosse extra **[osservazione]**: è il punto in cui un meccanismo neutro diventa monetizzazione della frustrazione (§4).

### 2.5 Progresso visibile: goal-gradient ed endowed progress
**Cos'è.** Più ci si avvicina a una meta, più ci si impegna (*goal-gradient*). Basta anche l'illusione di essere già partiti per aumentare la probabilità di arrivare in fondo (*endowed progress*).

**Evidenza.** Nelle carte fedeltà, i clienti accelerano gli acquisti man mano che si avvicinano al premio [Kivetz et al. 2006]. Una carta da 10 timbri con 2 già regalati viene completata più spesso e più in fretta di una da 8 timbri vuota, anche se lo sforzo richiesto è identico [Nunes & Drèze 2006].

**Come la usano.** La **mappa "saga"** mostra a colpo d'occhio quanto hai fatto e il prossimo livello è sempre a un passo. Le **stelle** (Angry Birds, Candy Crush) aggiungono un secondo obiettivo facoltativo, utile per chi vuole padroneggiare il gioco e non solo finirlo.

### 2.6 Compiti interrotti (Zeigarnik / Ovsiankina)
**Cos'è.** L'idea classica è che i compiti interrotti si ricordino meglio (Zeigarnik) e che si tenda a riprenderli (Ovsiankina).

**Evidenza.** Una meta-analisi recente **non trova** un vantaggio di memoria per i compiti incompiuti: l'effetto Zeigarnik non è universale. Conferma invece una **tendenza generale a riprendere** ciò che è stato interrotto, cioè l'effetto Ovsiankina [Ghibellini & Meier 2025]. Nota: molte fonti divulgative citano ancora lo Zeigarnik come se fosse un fatto assodato.

**Come la usano.** Il livello fallito resta lì, aperto, sulla mappa. I sistemi a vite interrompono la sessione proprio mentre il problema è ancora "caldo" **[osservazione]**.

### 2.7 Avversione alla perdita e costi sommersi
**Cos'è.** Le perdite pesano psicologicamente più dei guadagni equivalenti [Kahneman & Tversky 1979]. Si tende anche a continuare un'impresa per non "sprecare" ciò che ci si è già investito (*sunk cost*) [Arkes & Blumer 1985].

**Come la usano.** "Hai già fatto 40 mosse, vuoi perdere tutto?" è il tono tipico dell'offerta di mosse extra a fine livello **[osservazione]**. Anche le **streak** (serie di giorni consecutivi, come le statistiche di Wordle) fanno leva sull'avversione alla perdita: interrompere la serie fa male. Il nuovo sistema PEGI tratta le meccaniche che **penalizzano chi non torna** come un rischio da segnalare (§4).

### 2.8 Feedback "succoso" (*juice*)
**Cos'è.** Animazioni, suoni, particelle e scuotimenti che amplificano ogni azione senza cambiare le regole del gioco.

**Evidenza.** Il talk "Juice It or Lose It" [Jonasson & Purho, GDC Europe 2012] mostra come lo stesso gioco diventi molto più soddisfacente aggiungendo soltanto feedback audio-visivo. È un'evidenza da praticanti, non sperimentale. Il feedback immediato è comunque uno degli elementi del modello GameFlow [Sweetser & Wyeth 2005].

**Come la usano.** Le esplosioni e le voci ("Sweet!", "Divine!") di Candy Crush. Il suono delle tessere che si uniscono in Threes.

### 2.9 Sessioni brevi e disegno "casual"
**Cos'è.** Le partite durano pochi minuti, si capiscono senza manuale, si possono interrompere senza perdite, e c'è una punizione lieve per l'errore.

**Evidenza.** Juul [2010] descrive il design casual come accessibile, con sessioni brevi, interrompibile e tollerante verso l'errore. Mostra anche che la distinzione "giocatore casual / hardcore" regge poco: molti giocatori "casual" giocano moltissimo.

**Come la usano.** Un livello di Candy Crush dura 1–3 minuti. Wordle va oltre: **una sola partita al giorno**. Wardle ha ripreso il formato dai giochi giornalieri del NYT e ha raccontato che l'effetto sociale non era del tutto voluto [Game Developer 2022]. La scarsità fa tornare il giorno dopo senza bisogno di vite a pagamento.

### 2.10 Compulsion loop e gioco problematico
**Cos'è.** Il *compulsion loop* è il ciclo azione → ricompensa → nuovo obiettivo che si ripete. Non è un costrutto clinico. Il costrutto clinico è il **gaming disorder** dell'OMS (ICD-11): ridotto controllo sul gioco, priorità crescente data al gioco, prosecuzione nonostante le conseguenze negative, compromissione significativa, di norma per almeno 12 mesi. Riguarda una piccola parte dei giocatori [WHO 2020].

**Perché conta.** Le stesse caratteristiche strutturali che rendono un gioco piacevole (ricompense, near-miss, progressione) sono quelle che la letteratura collega al gioco problematico quando si sommano a monetizzazione aggressiva e vulnerabilità individuali [King et al. 2010; King & Delfabbro 2018].

---

## 3. Dalla meccanica a MasterBattleShip

| Meccanica | In Candy Crush & simili | Applicazione in MasterBattleShip | Note |
|---|---|---|---|
| **Competenza** (SDT) | regole immediate, feedback per mossa | ogni colpo dà un esito chiaro; il raggio radar si **anima lungo tutto il percorso**; tutorial dentro i primi livelli (M3) | Il rischio M1 "raggio confuso" è un rischio di *competenza*: va risolto prima di tutto. |
| **Autonomia** (SDT) | più strategie valide | la scelta **capire (radar) vs colpire (missile)** a ogni turno; livelli risolvibili in più modi; nessuna mossa "obbligata" | Non tarare i livelli su un'unica soluzione. |
| **Relazione** (SDT) | classifiche amici, Wordle condivisibile | multiplayer (M5); **puzzle del giorno** con risultato condivisibile a emoji senza spoiler (es. 🚀🚀📡💥) | Social *opt-in*, mai obbligatorio per progredire. |
| **Flow / sfida calibrata** | pass rate controllato, pruning dei livelli brutti | budget munizioni = leva di difficoltà (§2.2-bis roadmap); tarato con l'IA deduttiva + margine; **telemetria "tempo per superare / tempo per abbandonare"** per individuare i livelli da correggere | Euristica: il giocatore medio supera un livello normale nella maggior parte dei tentativi. Ogni tanto un livello "picco" corto. |
| **Limite di mosse** | mosse contate e visibili | **munizioni contate e sempre visibili**, separate per missili e radar | È già la meccanica centrale: è l'equivalente diretto. |
| **Ricompensa variabile** | cascate, spawn casuale | posizione della flotta casuale a ogni tentativo; **rimbalzi multipli** sorprendenti; "affondato!" come ricompensa a sorpresa | Va bene la varietà dei tentativi. **Niente** premi casuali acquistabili. |
| **Near-miss** | "mancava poco" | a fine livello perso: **rivela la flotta** e "mancava 1 nave da 2 celle"; retry gratuito con un tocco | Usarlo per *insegnare* (cosa avresti potuto dedurre), **mai** per vendere munizioni extra. |
| **Goal-gradient / endowed progress** | mappa saga, stelle | mappa della campagna; **stelle = munizioni avanzate**; barra di capitolo "3/5 livelli verso il 3D" | Le stelle danno un obiettivo di padronanza a chi ha già superato il livello. |
| **Ovsiankina (ripresa)** | livello fallito resta aperto | riprendere al volo l'ultimo livello aperto; mostrare "il livello 14 ti aspetta" | Senza vite a tempo: il giocatore riprende quando vuole. |
| **Avversione alla perdita** | streak, "perdi tutto" | **sconfitta pulita** quando finiscono le munizioni; streak del puzzle giornaliero **con tolleranza** (es. 1 giorno di pausa gratis) | Il rischio va fatto sentire *dentro* la partita, non sulla vita del giocatore fuori dal gioco. |
| **Juice** | esplosioni, voci, suoni | colpo, affondamento, traccia luminosa del raggio, rimbalzo con suono, vibrazione su mobile | Costo basso, effetto alto. Da M1 in poi. |
| **Sessioni brevi** | 1–3 minuti | livelli 2D da 2–4 minuti; il 3D può durare di più ma con salvataggio a metà | Interrompibile in ogni momento senza penalità. |
| **Scarsità sana** | Wordle 1/giorno | **un puzzle "trova la flotta con N raggi" al giorno**, uguale per tutti | Fa tornare il giocatore senza bisogno di vite o timer. |

---

## 4. Linea rossa etica

### 4.1 Il criterio
Uso questo test pratico: un meccanismo è **sano** se **rende migliore l'esperienza di gioco** e funziona anche senza soldi. Diventa **manipolazione** quando si genera frustrazione o ansia **per poi vendere il sollievo**, oppure quando si nasconde il costo reale. Zagal, Björk e Lewis [2013] chiamano questi elementi *dark game design patterns*: scelte in cui gli interessi del designer divergono da quelli del giocatore.

Petrovskaya e Zendle [2022] hanno chiesto a 1.104 giocatori quali transazioni avessero percepito come ingiuste, ingannevoli o aggressive. Ne sono emerse **35 tecniche in 8 aree**, tra cui dinamiche di gioco costruite per spingere la spesa e la monetizzazione di funzioni di base. King e Delfabbro [2018] parlano di **monetizzazione predatoria**: sistemi che nascondono il costo complessivo finché il giocatore non è già coinvolto, economicamente e psicologicamente.

C'è anche un dato dall'interno del settore. Secondo i data scientist di King (GDC 2024), il livello 65 di Candy Crush, troppo difficile, era quello che **convertiva di più in acquisti ma anche quello che faceva abbandonare di più**. Rendere i livelli più facili riduce le conversioni ma trattiene i giocatori; la loro sintesi è "retention always wins" [Long 2024]. Il conflitto tra fare soldi con la frustrazione e tenere i giocatori è quindi reale e misurato.

### 4.2 Dark pattern da evitare
| Pratica | Perché è manipolativa |
|---|---|
| **Vite a tempo vendute** / attese saltabili a pagamento | Crea un'attesa artificiale e poi vende la scorciatoia. |
| **Munizioni o mosse extra a pagamento dopo un near-miss** | Monetizza il picco di frustrazione documentato da Larche et al. [2017]. |
| **Loot box / premi casuali a pagamento** | Associati al gioco d'azzardo problematico [Zendle & Cairns 2018]; in Belgio considerati azzardo illegale (vedi sotto). |
| **Valute virtuali che nascondono il prezzo reale** | Il giocatore perde la percezione di quanto spende; è il bersaglio dei principi CPC 2025. |
| **Difficoltà alzata per far comprare** (pay-to-progress) | Il budget di munizioni diventerebbe una leva di vendita invece che di design. |
| **Streak punitive, notifiche aggressive, offerte a tempo** | Sfruttano l'avversione alla perdita fuori dal gioco. |
| **Targeting dei minori** con acquisti o pubblicità profilata | Sono il gruppo più vulnerabile, e la norma va proprio in questa direzione. |

### 4.3 Cenni normativi (stato a dicembre 2026)
- **Belgio, 2018:** la Gaming Commission ha concluso che le loot box a pagamento di tre giochi esaminati (Overwatch, FIFA 18, CS:GO) violano la legge sul gioco d'azzardo [Belgian Gaming Commission 2018].
- **Paesi Bassi, 2022:** il Consiglio di Stato ha annullato la sanzione a EA per i pacchetti di FIFA, perché non costituiscono un gioco d'azzardo a sé stante [Raad van State 2022]. La situazione nazionale resta quindi frammentata.
- **Parlamento europeo, 18/01/2023:** risoluzione (non vincolante) sulla tutela dei consumatori nei videogiochi online. Chiede un approccio comune UE sulle loot box e protezioni per i minori [European Parliament 2023].
- **CPC Network (autorità UE per i consumatori), marzo 2025:** *Key principles on in-game virtual currencies*. Non sono vincolanti, ma indicano come le autorità interpretano la legge: prezzi in valuta reale, niente pressioni indebite, attenzione ai minori [Commissione europea 2025].
- **PEGI, criteri in vigore da giugno 2026:** i giochi con **oggetti casuali a pagamento** partono da **PEGI 16**. Le offerte a tempo o a quantità limitata portano a PEGI 12. Le ricompense giornaliere per chi torna valgono PEGI 7, ma i sistemi che **penalizzano chi non torna** portano a PEGI 12 [PocketGamer.biz 2026].
- **Digital Fairness Act, proposta della Commissione dell'11/11/2026** (non ancora legge; serve l'accordo di Parlamento e Consiglio). Dalla sintesi di Mayer Brown [2026]:
  - probabilità obbligatorie per le loot box a pagamento e possibilità per tutti di disattivarle;
  - **divieto** di loot box a pagamento e di funzioni pay-to-win nei prodotti per minori;
  - valute virtuali con il valore in euro visibile;
  - possibilità di disattivare notifiche non richieste e **ricompense a streak** nei prodotti a rischio d'uso eccessivo;
  - divieto generale di interfacce ingannevoli o manipolative.
- **Salute:** il gaming disorder è riconosciuto dall'OMS in ICD-11 [WHO 2020].

### 4.4 Raccomandazione per MasterBattleShip
**Adottare:**
- tutte le meccaniche della tabella §3: competenza, autonomia, flow tarato con la telemetria, stelle, mappa, juice, sessioni brevi, puzzle giornaliero, near-miss **didattico**;
- **retry sempre gratis e immediato**, senza vite;
- un modello di monetizzazione che **non tocca il budget di munizioni**: acquisto unico, oppure solo cosmetica (skin di navi o raggi) a prezzo in euro chiaro;
- streak tollerante, notifiche opt-in e disattivabili.

**Evitare (mai):**
- vendere munizioni, mosse, vite o tentativi;
- loot box o premi casuali a pagamento;
- valute virtuali premium;
- offerte a tempo legate alla frustrazione;
- difficoltà tarata sulle conversioni invece che sul divertimento.

Questa linea è eticamente pulita, tiene il gioco su un **rating PEGI basso** con i criteri 2026, è già conforme alla direzione del Digital Fairness Act e protegge la **credibilità della meccanica centrale**: se le munizioni si potessero comprare, il budget stretto smetterebbe di essere una sfida e diventerebbe un paywall.

---

## 5. Bibliografia

**Paper accademici**
- Arkes, H. R., & Blumer, C. (1985). The psychology of sunk cost. *Organizational Behavior and Human Decision Processes*, 35(1), 124–140. https://doi.org/10.1016/0749-5978(85)90049-4
- Clark, L., Lawrence, A. J., Astley-Jones, F., & Gray, N. (2009). Gambling near-misses enhance motivation to gamble and recruit win-related brain circuitry. *Neuron*, 61(3), 481–490. https://pmc.ncbi.nlm.nih.gov/articles/PMC2658737/
- Ghibellini, R., & Meier, B. (2025). Interruption, recall and resumption: a meta-analysis of the Zeigarnik and Ovsiankina effects. *Humanities and Social Sciences Communications*, 12, 962. https://ideas.repec.org/a/pal/palcom/v12y2025i1d10.1057_s41599-025-05000-w.html
- Kahneman, D., & Tversky, A. (1979). Prospect theory: An analysis of decision under risk. *Econometrica*, 47(2), 263–291. https://doi.org/10.2307/1914185
- King, D. L., & Delfabbro, P. H. (2018). Predatory monetization schemes in video games (e.g. 'loot boxes') and internet gaming disorder. *Addiction*, 113(11), 1967–1969. https://doi.org/10.1111/add.14286
- King, D. L., Delfabbro, P. H., & Griffiths, M. D. (2010). Video game structural characteristics: A new psychological taxonomy. *International Journal of Mental Health and Addiction*, 8(1), 90–106. https://doi.org/10.1007/s11469-009-9206-4
- Kivetz, R., Urminsky, O., & Zheng, Y. (2006). The goal-gradient hypothesis resurrected: Purchase acceleration, illusionary goal progress, and customer retention. *Journal of Marketing Research*, 43(1), 39–58. https://business.columbia.edu/sites/default/files-efs/pubfiles/1200/goalgradient.pdf
- Larche, C. J., Musielak, N., & Dixon, M. J. (2017). The Candy Crush sweet tooth: How 'near-misses' in Candy Crush increase frustration, and the urge to continue gameplay. *Journal of Gambling Studies*, 33(2), 599–615 (online 2016). https://www.ncbi.nlm.nih.gov/pmc/articles/PMC5445157/
- Nunes, J. C., & Drèze, X. (2006). The endowed progress effect: How artificial advancement increases effort. *Journal of Consumer Research*, 32(4), 504–512. https://doi.org/10.1086/500480
- Petrovskaya, E., & Zendle, D. (2022). Predatory monetisation? A categorisation of unfair, misleading and aggressive monetisation techniques in digital games from the player perspective. *Journal of Business Ethics*, 181, 1065–1081. https://link.springer.com/article/10.1007/s10551-021-04970-6
- Przybylski, A. K., Rigby, C. S., & Ryan, R. M. (2010). A motivational model of video game engagement. *Review of General Psychology*, 14(2), 154–166. https://doi.org/10.1037/a0019440
- Ryan, R. M., Rigby, C. S., & Przybylski, A. (2006). The motivational pull of video games: A self-determination theory approach. *Motivation and Emotion*, 30(4), 347–363. https://doi.org/10.1007/s11031-006-9051-8
- Schultz, W., Dayan, P., & Montague, P. R. (1997). A neural substrate of prediction and reward. *Science*, 275(5306), 1593–1599. https://pubmed.ncbi.nlm.nih.gov/9054347/
- Sweetser, P., & Wyeth, P. (2005). GameFlow: A model for evaluating player enjoyment in games. *ACM Computers in Entertainment*, 3(3). https://doi.org/10.1145/1077246.1077253
- Wilson, R. C., Shenhav, A., Straccia, M., & Cohen, J. D. (2019). The Eighty Five Percent Rule for optimal learning. *Nature Communications*, 10, 4646. https://pmc.ncbi.nlm.nih.gov/articles/PMC6831579/
- Zagal, J. P., Björk, S., & Lewis, C. (2013). Dark patterns in the design of games. *Proc. Foundations of Digital Games (FDG 2013)*, 39–46. https://research.chalmers.se/en/publication/177148
- Zendle, D., & Cairns, P. (2018). Video game loot boxes are linked to problem gambling: Results of a large-scale survey. *PLOS ONE*, 13(11), e0206767. https://eprints.whiterose.ac.uk/139116/

**Libri** (classici, citati per il concetto; nessun link diretto)
- Csikszentmihalyi, M. (1990). *Flow: The Psychology of Optimal Experience*. Harper & Row.
- Ferster, C. B., & Skinner, B. F. (1957). *Schedules of Reinforcement*. Appleton-Century-Crofts.
- Juul, J. (2010). *A Casual Revolution: Reinventing Video Games and Their Players*. MIT Press. Capitolo 1 disponibile: https://jesperjuul.net/casualrevolution/casual_revolution_chapter1.pdf

**Talk GDC, postmortem, articoli di settore**
- Game Developer (2013). Video: *Candy Crush Saga* uses luck in the right places (postmortem GDC 2013 di Tommy Palm, King). https://www.gamedeveloper.com/business/video-i-candy-crush-saga-i-uses-luck-in-the-right-places
- Game Developer (2022). Josh Wardle reflects on the unconventional road to Wordle's success (GDC 2022). https://www.gamedeveloper.com/marketing/josh-wardle-reflects-on-the-the-unconventional-road-to-wordle-s-success
- Hopson, J. (2001). Behavioral Game Design. *Gamasutra*. Retrospettiva dell'autore (2012): https://www.gamedeveloper.com/design/10-years-of-behavioral-game-design-with-bungie-s-research-boss
- Jonasson, M., & Purho, P. (2012). Juice It or Lose It. GDC Europe 2012. https://gdcvault.com/play/1016487/Juice-It-or-Lose
- Long, N. (2024). How King defines a 'good' Candy Crush Saga level – and constantly prunes the bad ones (GDC 2024, Wedekind & Guardiola). *Mobilegamer.biz*. https://mobilegamer.biz/how-king-defines-a-good-candy-crush-saga-level-and-why-it-constantly-prunes-the-bad-ones/

**Normativa e istituzioni**
- Belgian Gaming Commission (2018). Research report on loot boxes (traduzione inglese). https://www.skadden.com/-/media/files/publications/2019/08/video-gaming-egaming-law-update/fn12_onderzoeksrapportlootboxenengelspublicatie.pdf
- Commissione europea (2025). European Commission hosts stakeholder talks on application of CPC Network's Key Principles on in-game virtual currencies. https://commission.europa.eu/news-and-media/news/european-commission-hosts-stakeholders-talks-application-cpc-networks-key-principles-games-virtual-2025-06-03_en
- European Parliament (2023). Resolution of 18 January 2023 on consumer protection in online video games: a European single market approach, P9_TA(2023)0008. https://www.europarl.europa.eu/doceo/document/TA-9-2023-0008_EN.html
- Mayer Brown (2026). New EU Digital Fairness Act proposal revisits the Unfair Commercial Practices Directive and adds new digital rules. https://www.mayerbrown.com/en/insights/publications/2026/11/new-eu-digital-fairness-act-proposal-revisits-the-unfair-commercial-practices-directive-and-adds-new-digital-rules
- PocketGamer.biz (Muhammad, I., 2026). PEGI expands age ratings to cover loot boxes and in-game spending. https://www.pocketgamer.biz/pegi-expands-age-ratings-to-cover-loot-boxes-and-in-game-spending
- Raad van State (2022). Uitspraak 202005769/1/A3 (EA / Kansspelautoriteit, loot box FIFA). https://www.raadvanstate.nl/uitspraken/@130150/202005769-1-a3/
- World Health Organization (2020). Addictive behaviours: Gaming disorder (Q&A). https://www.who.int/news-room/q-a-detail/gaming-disorder

---

### Limiti di questo studio
- Le cifre del DFA e del PEGI vengono da sintesi di studi legali e stampa di settore, non dal testo ufficiale. Prima di decisioni legali vanno verificate su pegi.info e sul testo COM della Commissione.
- Alcuni comportamenti di Candy Crush (offerta di mosse extra, vite dagli amici) sono descritti per **[osservazione]**: non ho trovato una fonte primaria verificata che li descriva.
- La regola dell'85% è un risultato su compiti di apprendimento semplici. Applicarla ai livelli di gioco è un'**estrapolazione**.
