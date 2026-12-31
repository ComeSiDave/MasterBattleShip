extends RefCounted
## How each weapon and defence is shown: its name, its icon and what it does. Any ship can carry any of them.

const NAMES := {"missile": "missile", "radar": "radar", "lookout": "vedetta", "rocket": "razzo", "salvo": "salva", "flak": "contraerea", "listener": "ascolto"}
## What it does, and how to use it: few words, they go on a slip next to its symbol.
const ABOUT := {
	"missile": "Colpisce una casella",
	"radar": "Entra dal bordo, rimbalza sulle navi ed esce",
	"lookout": "Missile. Se va a vuoto, da lì parte un radar",
	"rocket": "Entra dal bordo e colpisce la prima nave",
	"salvo": "Due missili insieme. Svela la tua riga",
	"flak": "Da sola: ferma i primi colpi a segno",
	"listener": "Da solo: chi ti colpisce svela la sua colonna",
}
const HOW := {
	"missile": "Tocca una casella",
	"radar": "Tocca il bordo della mappa",
	"lookout": "Tocca una casella, poi una freccia",
	"rocket": "Tocca il bordo della mappa",
	"salvo": "Tocca due caselle",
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
