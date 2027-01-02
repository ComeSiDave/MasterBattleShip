extends RefCounted
## The guided match of the tutorial: what lies under the clouds, what to do at each turn and what to say about it, what the enemy answers.
## It is a free match like any other for the rules; the campaign never hears of it.

const Campaign := preload("res://core/campaign.gd")
const Match := preload("res://core/match.gd")
const LEVEL := preload("res://data/level_1.tres")
const FOES := [[[1, 0], [0, 1]], [[3, 4], [1, -1]]]  # [first cell, step]: the long one upright, the short one diagonally
## [weapon, cell or start, dir, how to do it, what it came to]
const STEPS := [
	["radar", [5, 1], [-1, 0], "Le navi nemiche sono sotto le nuvole. Tocca il bordo qui: parte il radar", "È tornato indietro: su questa linea c'è una nave, e l'ha presa dritta"],
	["radar", [0, 4], [1, 0], "Secondo radar. Tocca il bordo qui e guarda dove esce", "È uscito di lato: ha urtato una nave in diagonale. I due segni uguali dicono dove è entrato e dove è uscito"],
	["missile", [3, 4], [], "Il raggio ha girato qui: qui c'è la nave. Tocca la casella, parte il missile", "Colpita! Entrando da sinistra il raggio è andato in su: la nave è messa così /"],
	["missile", [4, 3], [], "L'altro pezzo è sulla diagonale. Tocca qui", "Abbattuta! Ne resta una"],
	["missile", [1, 1], [], "Il primo radar è tornato indietro da qui. Tocca la casella", "Colpita! Ma è più lunga: cerca qui attorno"],
	["missile", [1, 0], [], "Il radar l'ha presa dritta: la nave è di traverso alla linea. Prova sopra", "Ancora! Manca un pezzo"],
	["missile", [1, 2], [], "L'ultimo pezzo è dall'altra parte", ""],
]
## Name in the menu -> the step it starts from; -1 is the laying of the fleet.
const CHAPTERS := [["Dall'inizio", -1], ["Il radar", 0], ["Il missile", 2], ["Riparare e catturare", 7]]
const VICTIM := 2  # the ship of the player that goes down, in the order of the fleet
## What to say after each answer of the enemy, "" for nothing.
const ANSWERS := ["Anche il nemico ti cerca con il radar. Qui vedi la tua flotta", "Il nemico ha tirato a vuoto: la X resta dove ha colpito", "Ti hanno colpito! Il fumo segna il punto", "Ti hanno abbattuto una nave. Se vinci, dopo la puoi riparare", "", ""]


static func rules() -> Resource:
	var r: Resource = LEVEL.duplicate()
	r.fleet = PackedInt32Array(Campaign.START.map(func(s): return s.length))
	r.weapons = PackedStringArray(Campaign.START.map(func(s): return s.weapon))
	return r


static func hide_foes(m: Match) -> void:
	m.clear_fleet(1)
	for spot in FOES:
		m.place_ship(1, PackedInt32Array(spot[0]), PackedInt32Array(spot[1]))


static func move(step: int) -> Dictionary:
	var s: Array = STEPS[step]
	if s[0] == "radar":
		return {"weapon": "radar", "start": PackedInt32Array(s[1]), "dir": PackedInt32Array(s[2])}
	return {"weapon": "missile", "cell": PackedInt32Array(s[1])}


## The enemy knows where to strike: one miss, one ship down, then only misses.
static func answer(m: Match, step: int) -> Dictionary:
	if step == 0:
		return {"weapon": "radar", "start": PackedInt32Array([0, 2]), "dir": PackedInt32Array([1, 0])}
	var board = m.sides[0].board
	if step in [2, 3]:
		return {"weapon": "missile", "cell": board.ships[VICTIM].cells[step - 2]}
	var free: Array = Match.Board.all_cells(m.rules.size).filter(func(c): return not board.occupied.has(c) and not board.shots.has(c))
	return {"weapon": "missile", "cell": free[(step * 7 + 5) % free.size()]}


## Plays by itself what comes before a step.
static func skip_to(m: Match, step: int) -> void:
	for i in step:
		m.play(move(i))
		if not m.is_over():
			m.play(answer(m, i))
