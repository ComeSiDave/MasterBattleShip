# MasterBattleShip — Mini GDD M1 (vertical slice 2D)

> Stato: 0.1 — 2026-12-10. Regole di riferimento: `01-roadmap-M0-M7.md` §2.

## Obiettivo
Verificare se **missile + raggio radar riflesso** sono divertenti, in una partita completa contro un'IA semplice, giocabile dal browser.

## Setup
- Due griglie 10×10: la tua flotta e quella nemica.
- Flotta: 5, 4, 3, 3, 2 caselle.
- Le navi sono piazzate **a caso**, in orizzontale, in verticale o **in diagonale**, e **non si toccano** (neanche in diagonale).
- Il pulsante "Nuova partita" rimescola entrambe le flotte.

## Turno
Un'azione per turno, poi tocca all'IA.

| Azione | Come | Risultato |
|---|---|---|
| **Missile** | tocca una cella della griglia nemica | acqua / colpito / affondato |
| **Radar** | tocca il **bordo** della griglia nemica (lettere sopra/sotto, numeri a sinistra/destra) | il raggio entra da lì; vedi **solo dove esce** |

## Regole del raggio
- Viaggia in linea retta, cella per cella.
- **Nave diagonale → specchio**: gira di 90° (la nave `/` manda un raggio che sale verso destra).
- **Nave dritta → muro**: il raggio torna indietro.
- Esce sempre dalla griglia. Entrata e uscita sono segnate sul bordo con lo **stesso numero**.
- Se rientra dal punto di partenza, il numero compare una volta sola tra virgolette: «2».
- Il raggio non fa danno. I relitti affondati continuano a riflettere.
- **Il percorso non viene mostrato**: si vede solo l'uscita. Le navi nemiche si rivelano a fine partita.

## IA (M1)
Spara missili su celle casuali non ancora colpite. Niente radar.

## Fine partita
Vince chi affonda per primo l'intera flotta avversaria.

## Fuori da M1
Munizioni limitate, IA furba, hot-seat (M2); livelli (M3).
