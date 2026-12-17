# Quanto ci mette un giocatore a percorrere una linea di difesa disegnata (Luis 2026-12-17: "farei che al posto della
# distanza sparisce dopo un tot di tempo. Calcolalo tu il migliore"). Non è un test.
# Per bravura della squadra (velocità), forma della linea (avanti, indietro, di lato, a zig-zag) e corsa di partenza
# (fermo o di corsa nel verso opposto) stampa i secondi fino a fine linea (linea lunga RUN_MAX_LEN_RIF, portatore
# avversario fermo vicino alla fine così la regola della distanza non la taglia) e il massimo.
#   $G --headless --path godot -s res://tools/misura_linea_difesa.gd
extends SceneTree

const H := preload("res://tests/harness.gd")
const C := preload("res://sim/core.gd")
const R := preload("res://sim/records.gd")
const SimMatchScript := preload("res://sim/match.gd")
const DT := 1.0 / 60.0
const BRAVURE := [40.0, 55.0, 70.0, 85.0, 99.0]
const FORME := ["avanti", "indietro", "lato", "zigzag"]


func linea(forma: String, x: float, y: float) -> Array:
	var L: float = SimMatchScript.RUN_MAX_LEN_RIF
	match forma:
		"avanti":
			return [{"x": x, "y": y - L * 0.5}, {"x": x, "y": y - L}]
		"indietro":
			return [{"x": x, "y": y + L * 0.5}, {"x": x, "y": y + L}]
		"lato":
			return [{"x": x + L * 0.5, "y": y}, {"x": x + L, "y": y}]
		_:
			return [{"x": x + 2.0, "y": y - 1.5}, {"x": x, "y": y - 3.0}, {"x": x + 2.0, "y": y - 4.5}, {"x": x, "y": y - 6.0}]


func misura(brav: float, forma: String, corsa: bool) -> float:
	var m := H.newMatch(4, 99999.0, [true, false], H.mkTeam("A", brav, 1), H.mkTeam("B", 60, 2))
	m.rifiniture = true
	m.phase = "play"
	m.restart = null
	var d: R.Player = m.players[3]
	m.place(d, 0, -20)
	var pts := linea(forma, d.x, d.y)
	var fine: Dictionary = pts[pts.size() - 1]
	var c: R.Player = m.players[18]
	m.place(c, fine.x + 4.0, fine.y)
	m.ball.owner = c
	m.att = 1
	if corsa:
		# di corsa a velocità piena nel verso opposto al primo tratto della linea
		var dx: float = pts[0].x - d.x
		var dy: float = pts[0].y - d.y
		var l := maxf(C.hyp(dx, dy), 0.01)
		d.vx = -dx / l * 7.0
		d.vy = -dy / l * 7.0
	m.userRun(0, d, pts)
	var i := 0
	while i < 20 * 60 and m.runOf(d) != null:
		for o: R.Player in m.team(1):
			o.stun = 0.2
		c.protect = 1
		m.ball.owner = c
		m.move[0] = null
		m.step(DT)
		m.events.clear()
		i += 1
	var t := i * DT
	m.dispose()
	return t


func _init() -> void:
	var massimo := 0.0
	for brav: float in BRAVURE:
		var riga := "bravura %d:" % int(brav)
		for forma: String in FORME:
			for corsa: bool in [false, true]:
				var t := misura(brav, forma, corsa)
				massimo = maxf(massimo, t)
				riga += "  %s%s %.2f s" % [forma, " (di corsa)" if corsa else "", t]
		print(riga)
	print("massimo: %.2f s" % massimo)
	quit()
