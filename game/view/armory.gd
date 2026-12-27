extends RefCounted
## How each weapon and defence is shown: its name, its icon and what it does. Any ship can carry any of them.

const NAMES := {"missile": "missile", "radar": "radar", "lookout": "vedetta", "rocket": "razzo", "salvo": "salva", "flak": "contraerea", "listener": "ascolto"}
const ABOUT := {
	"missile": "Tocca una casella e la colpisce. Se la nave è lì, brucia; quando tutte le sue caselle bruciano, cade.",
	"radar": "Tocca il bordo: il raggio entra, rimbalza sulle navi e ti dice da dove esce. Non fa danni.",
	"lookout": "Un missile che non va mai sprecato. Scegli la casella e una direzione: se non colpisce nulla, da lì parte un raggio radar.",
	"rocket": "Tocca il bordo: vola dritto e colpisce la prima nave che incontra. Se non ne trova, tutta la linea è vuota.",
	"salvo": "Due missili nello stesso turno, su due caselle a scelta. In cambio il nemico scopre in che riga si trova la nave che spara.",
	"flak": "Scatta da sola: ferma i primi colpi che centrerebbero una tua nave. Il nemico però capisce che lì c'è qualcosa.",
	"listener": "Scatta da solo: quando una nave nemica ancora intatta ti colpisce, scopri in che colonna si trova.",
}
const DEFENCES := ["flak", "listener"]
const ICONS := {
	"missile": preload("res://assets/icon_missile.png"),
	"radar": preload("res://assets/icon_radar.png"),
	"lookout": preload("res://assets/icon_lookout.png"),
	"rocket": preload("res://assets/icon_rocket.png"),
	"salvo": preload("res://assets/icon_salvo.png"),
	"flak": preload("res://assets/icon_flak.png"),
	"listener": preload("res://assets/icon_listener.png"),
}


static func kind(weapon: String) -> String:
	return "Difesa" if DEFENCES.has(weapon) else "Attacco"
