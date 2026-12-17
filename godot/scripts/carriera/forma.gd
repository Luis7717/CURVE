# Infortuni tra le partite (solo versione Godot).
# L'energia dei giocatori non c'è più (Luis 2026-12-17: "eliminami l'energia dei giocatori, falli giocare sempre a
# energia piena, tutti"): niente forma che cala, niente stanchezza; il rischio d'infortunio è uguale per tutti e non sale
# più giocando spesso. Gli infortunati (s.infortuni = giornate che mancano, per id) non giocano; il campione mai.
# Numeri casuali solo dal generatore passato (con seme): stessa carriera = stessi infortuni.
extends RefCounted

const INF_BASE := 0.008         # probabilità d'infortunio per partita giocata
## durata: [probabilità cumulata, giornate minime, giornate massime]
const DURATE := [[0.7, 1, 2], [0.95, 3, 4], [1.0, 5, 8]]


static func durata(r: Callable) -> int:
	var u: float = r.call()
	var v: float = r.call()
	for d: Array in DURATE:
		if u < float(d[0]):
			return int(d[1]) + int(floor(v * (int(d[2]) - int(d[1]) + 1)))
	return 1


## dopo una giornata di campionato: squad = rosa, giocato = id di chi ha giocato, infortuni = dizionario dello stato
## (cambia qui), r = numeri casuali. Ritorna i nuovi infortunati [{id, name, giornate}]
static func giornata(squad: Array, giocato: Array, infortuni: Dictionary, r: Callable) -> Array:
	# chi era già infortunato ha saltato questa giornata
	for k: String in infortuni.keys():
		infortuni[k] = int(infortuni[k]) - 1
		if infortuni[k] <= 0:
			infortuni.erase(k)
	var nuovi: Array = []
	for p: Dictionary in squad: # nell'ordine della rosa: i numeri casuali si usano sempre nello stesso ordine
		var k := str(p.id)
		if giocato.has(p.id) and not infortuni.has(k) and r.call() < INF_BASE:
			var g := durata(r)
			if p.get("champ", false):
				continue # il campione non si infortuna mai tra le partite (Luis 2026-11-28: "non salta partite");
				# i numeri casuali si usano lo stesso (stessa carriera = stessi infortuni per gli altri)
			infortuni[k] = g
			nuovi.append({"id": p.id, "name": p.name, "giornate": g})
	return nuovi


## nuova stagione: tutti guariti
static func estate(infortuni: Dictionary) -> void:
	infortuni.clear()
