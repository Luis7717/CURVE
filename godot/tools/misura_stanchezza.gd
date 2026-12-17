# Energia dei giocatori a fine primo tempo e a fine partita (Luis 2026-12-17, report: "durante la partita si stancano
# invece (a quello serve la statistica della resistenza). Così ha senso avere la panchina"). Non è un test.
# Partite CPU contro CPU col motore del gioco (rifiniture), tempi da --tempo secondi; stampa per Resistenza
# (bassa < 55, media, alta ≥ 75) media e minima dell'energia dei giocatori di movimento.
#   $G --headless --path godot -s res://tools/misura_stanchezza.gd -- [--partite=4] [--tempo=60]
extends SceneTree

const H := preload("res://tests/harness.gd")
const R := preload("res://sim/records.gd")
const DT := 1.0 / 60.0


func _init() -> void:
	var partite := 4
	var tempo := 60.0
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--partite="):
			partite = int(a.get_slice("=", 1))
		elif a.begins_with("--tempo="):
			tempo = float(a.get_slice("=", 1))
	var fine := {"bassa": [], "media": [], "alta": []}
	var meta := {"bassa": [], "media": [], "alta": []}
	for k in partite:
		var m := H.newMatch(10 + k, tempo, [false, false], H.mkTeam("A", 65, 3 + k), H.mkTeam("B", 65, 40 + k), "", {"rifiniture": true})
		m.rifiniture = true
		# Resistenza varia: tre fasce tra i giocatori di movimento
		var j := 0
		for p: R.Player in m.players:
			if p.pos != "P":
				p.st.sub = {"res": [45.0, 65.0, 85.0][j % 3]}
				j += 1
		var segnato_meta := false
		var passi := 0
		while m.phase != "full" and passi < int(tempo * 2.0 * 60.0 * 3.0):
			m.step(DT)
			m.events.clear()
			passi += 1
			if m.phase == "half":
				if not segnato_meta:
					segnato_meta = true
					_raccogli(m, meta)
				m.startSecondHalf()
		_raccogli(m, fine)
		m.dispose()
	for nome: String in ["bassa", "media", "alta"]:
		print("Resistenza %s: intervallo media %.2f · fine media %.2f, minima %.2f" % [nome, _media(meta[nome]), _media(fine[nome]), _minimo(fine[nome])])
	quit()


func _raccogli(m: Object, dove: Dictionary) -> void:
	for p: R.Player in m.players:
		if p.pos == "P":
			continue
		var res: float = p.st.sv("res")
		var f := "bassa" if res < 55.0 else ("alta" if res >= 75.0 else "media")
		dove[f].append(p.energy)


func _media(a: Array) -> float:
	if a.is_empty():
		return -1.0
	var s := 0.0
	for x: float in a:
		s += x
	return s / a.size()


func _minimo(a: Array) -> float:
	var s := 1.0
	for x: float in a:
		s = minf(s, x)
	return s
