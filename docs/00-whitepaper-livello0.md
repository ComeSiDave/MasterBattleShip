# MasterBattleShip — White Paper, Livello 0

> Stato: bozza 0.1 — 2026-12-10
> Scopo: fissare le decisioni di fondo e i passi concreti per partire, **prima** di scrivere codice.

---

## 1. Visione in una frase

Un gioco di battaglia navale a turni in cui la griglia cresce di dimensione (2D → 3D → 4D, con la quarta dimensione = tempo) e il giocatore usa armi con pattern di colpo speciali (raggi, coni, piani). La difficoltà aumenta livello dopo livello. Si gioca su **browser e telefono** con un unico codice.

### Principio guida
**Prima il gioco piccolo e divertente, poi le dimensioni.** Il primo traguardo giocabile è una battaglia navale 2D classica contro una IA, nel browser. Tutto il resto (3D, 4D, armi) si aggiunge sopra una base che già funziona.

---

## 2. Decisioni chiave (raccomandazioni)

| Area | Scelta raccomandata | Perché |
|---|---|---|
| Motore | **Godot 4.x** (ultima versione stabile) | Gratuito (licenza MIT), niente royalty, esporta su Web, Android e iOS da un solo progetto, supporta bene il 3D, è leggero. |
| Linguaggio | **GDScript** | L'export Web di Godot 4 **non supporta C#**: per avere il browser serve GDScript. È anche il linguaggio più semplice da imparare in Godot. |
| Repo | **GitHub**, privato all'inizio | Issues, Projects, Actions (CI) e Pages sono gratis. |
| Primo target | **Web** (itch.io + GitHub Pages) | Iterazione velocissima, si condivide con un link, zero costi. |
| Secondo target | **Android** (Google Play) | Costa 25 $ una tantum e si fa tutto da Windows. |
| Terzo target | **iOS** (App Store) | Costa 99 $/anno e **serve un Mac** per la build finale. Vedi §8. |
| Modalità | **Single player (campagna a livelli) + multiplayer** | Multiplayer confermato: hot-seat in M2, online con server autoritativo in M5. Vedi `01-roadmap-M0-M7.md`. |
| Test | **GUT** o **gdUnit4** (plugin Godot) | Così la logica della griglia N-dimensionale si testa senza grafica. |

### Alternative valutate (e perché no, per ora)
- **Unity**: più pesante e con licenze meno prevedibili. Per un gioco a turni con grafica semplice è eccessivo.
- **TypeScript + Three.js + Capacitor**: ottimo per il web, ma tutto ciò che Godot dà già fatto (scene, input, UI, audio, export mobile) andrebbe costruito a mano. Resta un'alternativa valida se si vuole restare 100% web.
- **Bevy / Defold**: interessanti ma con ecosistema più piccolo o meno adatti al 3D.

---

## 3. Architettura: la scelta che rende possibile il 4D

Il rischio tecnico principale è la griglia a N dimensioni. La soluzione è **separare nettamente la logica dalla grafica**.

```
┌──────────────────────────────┐
│  CORE (logica pura, no nodi) │  ← testabile, indipendente dalla grafica
│  - Board N-D (dims = [x,y,z,t])
│  - Ship (insieme di celle N-D)
│  - Weapon (pattern → celle colpite)
│  - Rules / Turn / AI
└──────────────┬───────────────┘
               │ segnali/eventi
┌──────────────▼───────────────┐
│  VIEW (scene Godot)          │  ← sostituibile per 2D / 3D / slice 4D
│  - BoardView2D / BoardView3D
│  - FX raggi, UI, audio
└──────────────────────────────┘
```

Regole pratiche:
1. **La board è N-dimensionale dal primo giorno**, anche se all'inizio N = 2. Una cella è un vettore di interi (`PackedInt32Array`). Passare da 2D a 3D significa cambiare un parametro, non riscrivere il codice.
2. **Un'arma è una funzione** `(origine, direzione, board) → lista di celle`. Raggio, croce, piano, esplosione sono solo pattern diversi, e aggiungerne uno vuol dire scrivere una funzione.
3. **Il 4D non si disegna, si affetta.** La quarta dimensione (tempo) si mostra come una slice 3D alla volta, con uno slider o una timeline. Sulla board la logica resta identica.
4. **Dati in risorse** (`.tres` / JSON): livelli, navi, armi e difficoltà sono dati, non codice. Bilanciare il gioco non richiede di ricompilare nulla.

---

## 4. Struttura del repository

```
MasterBattleShip/
├── .github/workflows/      # CI: test + export web + deploy
├── docs/                   # questo white paper, GDD, decisioni (ADR)
├── game/                   # progetto Godot (project.godot qui)
│   ├── core/               # logica pura: board, ship, weapon, ai
│   ├── view/               # scene e script di presentazione
│   ├── data/               # livelli, armi, navi (risorse)
│   ├── assets/             # grafica, audio, font
│   └── tests/              # test unitari del core
├── .gitignore              # template Godot (esclude .godot/, build/)
├── .gitattributes          # Git LFS per asset binari
├── README.md
└── LICENSE
```

Convenzioni:
- **Trunk-based**: `main` è sempre giocabile; si lavora su branch brevi (`feat/…`, `fix/…`) con una PR.
- **Conventional Commits** (`feat:`, `fix:`, `docs:`…), in inglese.
- **Git LFS** per immagini, audio e modelli 3D, da attivare subito: farlo dopo costa caro.
- **Licenza**: proprietaria (“All rights reserved”) se pensi di vendere, MIT se vuoi un progetto aperto. Da decidere (§9).

---

## 5. Pipeline: dal commit al giocabile

```
push su main ──► GitHub Actions
                  ├─ Godot headless: esegue i test del core
                  ├─ Export Web (single-threaded)
                  └─ Deploy ──► GitHub Pages (preview)  /  itch.io via butler (release)
```

- L'export Web **single-threaded** di Godot 4.3+ non richiede gli header COOP/COEP, quindi funziona anche su GitHub Pages.
- Le build Android (AAB firmato) si aggiungono più tardi nella stessa pipeline. Le chiavi di firma vanno nei GitHub Secrets, **mai nel repo**.

---

## 6. Strumenti da installare (postazione Windows)

| Strumento | Uso | Stato attuale |
|---|---|---|
| Git | versionamento | ✅ installato (2.48) |
| Git LFS | asset binari | da verificare |
| GitHub CLI (`gh`) | creare repo/PR da terminale | ❌ da installare |
| Godot 4.x stable (standard, **non** .NET) | motore | ❌ da installare |
| Export templates Godot | build Web/Android | da scaricare dall'editor |
| VS Code + estensione *godot-tools* | editing script (opzionale, l'editor Godot basta) | — |
| Android Studio / SDK + JDK 17 | build Android | **solo dalla fase Android** |
| Krita / Aseprite, Blender, jsfxr, Audacity | asset 2D, 3D, effetti sonori | quando servono |

---

## 7. Roadmap a milestone

> ⚠️ Superata da `01-roadmap-M0-M7.md` (multiplayer, campagna, raggio riflesso). La tabella qui sotto resta come storico.

Ogni milestone finisce con **qualcosa di giocabile nel browser**.

| # | Milestone | Criterio di "fatto" |
|---|---|---|
| **M0** | Setup | Repo su GitHub, progetto Godot vuoto, CI che pubblica una pagina "Hello" su GitHub Pages. |
| **M1** | Battaglia navale 2D classica | Griglia 10×10, posizionamento navi, turni contro una IA casuale, vittoria/sconfitta. Giocabile da link. |
| **M2** | Armi speciali | 3–4 armi con pattern (raggio in linea, croce, area) e risorse limitate. IA che "caccia" dopo un colpo. |
| **M3** | Griglia 3D | Stessa logica con N=3, camera orbitale, selezione dei layer. |
| **M4** | Progressione | Livelli con difficoltà crescente (dimensione griglia, numero di navi, IA più furba, armi nuove), salvataggio locale. |
| **M5** | Mobile | Controlli touch, UI responsive, build Android su Play Store (test interno). |
| **M6** | 4D / tempo | Navi che si muovono nel tempo, slice temporali, armi che attraversano il tempo. |
| M7+ | Polish e pubblicazione | Grafica, audio, tutorial, eventuale iOS, monetizzazione, eventuale multiplayer. |

Gestione del lavoro: **GitHub Projects** (board Kanban) con una milestone GitHub per ogni riga della tabella e le issue piccole (≤ 1 giorno).

---

## 8. Rischi e vincoli da conoscere subito

1. **Nome e marchio.** *“Battleship”* è un marchio registrato di Hasbro. Il genere (battaglia navale) è libero, ma un nome come “MasterBattleShip” potrebbe dare problemi **al momento di pubblicare sugli store**. Va bene come nome in codice del progetto; prima del lancio serve un nome originale.
2. **iOS richiede macOS.** Senza un Mac (o un servizio Mac in cloud) non si pubblica sull'App Store. Non blocca nulla fino a M7.
3. **Il 4D è un problema di UX, non di codice.** Con l'architettura del §3 la logica è semplice. Il difficile è far *capire* al giocatore una griglia 4D. Va prototipato presto, su carta o in un mockup, prima di investirci.
4. **Prestazioni web su telefono.** Per un gioco a turni sono sufficienti, ma il 3D con molti effetti va tenuto leggero (renderer *Compatibility* di Godot per il web).
5. **Store.** Prima della pubblicazione servono privacy policy, classificazione d'età e account sviluppatore.

---

## 9. Decisioni aperte (servono da te)

- [ ] Confermi **Godot 4 + GDScript**?
- [ ] Nome del repo GitHub e visibilità (privato o pubblico)?
- [ ] Licenza: proprietaria o open source?
- [x] Multiplayer: **sì** (hot-seat M2, online M5). Single player con campagna a livelli.
- [ ] Nome commerciale definitivo: si può rimandare, ma va deciso prima di M5.

---

## 10. Livello 0: checklist operativa (in ordine)

1. Installare **Godot 4.x stable** (versione standard) e **GitHub CLI**, e verificare Git LFS.
2. `git init` in questa cartella, aggiungere `.gitignore` (template Godot), `.gitattributes` (LFS), `README.md` e `LICENSE`.
3. Creare il progetto Godot in `game/` con il renderer *Compatibility* (il migliore per web e mobile).
4. Creare il repo su GitHub (`gh repo create`) e fare il primo push.
5. Installare il plugin di test (GUT o gdUnit4) e scrivere un test banale.
6. Workflow GitHub Actions: test, export Web, deploy su Pages, poi verificare che il link si apra da telefono.
7. Creare la board GitHub Projects con le milestone M0–M6 e le prime issue di M1.
8. Scrivere un **mini GDD** (1–2 pagine) per M1: regole, dimensioni, flusso di gioco.

Al termine di questi passi **M0 è chiuso** e si comincia a scrivere il gioco vero.
