# Tiri della persona contro il portiere della CPU (Luis 2026-12-01: "5 tiri 4 gol", "mi è capitato di tirare male e
# segnare comunque"). Non è un test. Tiri disegnati (tratto dritto = rasoterra, curvo = a giro) da dentro l'area
# (9-17 m, centrale e di lato), difesa parcheggiata, portiere della CPU con le opzioni del gioco (parata, rifiniture).
# Stampa i gol in % per fascia del punto d'arrivo rispetto al portiere (centrale < 1,5 m = tiro "male", medio,
# angolo) e per bravura del portiere.
#   $G --headless --path godot -s res://tools/misura_tiri_persona.gd -- [N] [tir] [pot] [distanza in più]
# (pot = Potenza di tiro diversa dal resto del tiro, la precisione resta `tir`; distanza in più = tiri da più lontano)
extends SceneTree

const H := preload("res://tests/harness.gd")
const C := preload("res://sim/core.gd")
const R := preload("res://sim/records.gd")
const SimMatchScript := preload("res://sim/match.gd")
const DT := 1.0 / 60.0
const POR := [55.0, 65.0, 80.0]
const FORME := ["dritto", "curvo"]
static var pot := -1.0
static var dist0 := 0.0


func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var n: int = int(args[0]) if args.size() > 0 else 6
	var tir: float = float(args[1]) if args.size() > 1 else 65.0
	pot = float(args[2]) if args.size() > 2 else -1.0
	dist0 = float(args[3]) if args.size() > 3 else 0.0
	print("pot %s, distanza 9-17 m + %d" % ["= tir" if pot < 0.0 else str(pot), dist0])
	print("== tiri della persona (tir %d) contro il portiere della CPU: gol %% (tiri in porta) ==" % tir)
	for forma: String in FORME:
		for por: float in POR:
			var st := misura(forma, tir, por, n)
			var celle := PackedStringArray()
			var tg := 0
			var tt := 0
			for f in ["centrale", "medio", "angolo"]:
				var v: Array = st[f]
				tg += v[0]
				tt += v[1]
				celle.append("%s %3d%% (%d)" % [f, roundi(100.0 * v[0] / maxf(1, v[1])), v[1]])
			print("%-6s por %d | %s | tutti %d%%" % [forma, por, " | ".join(celle), roundi(100.0 * tg / maxf(1, tt))])
	quit()


static func misura(forma: String, tir: float, por: float, n: int) -> Dictionary:
	var st := {"centrale": [0, 0], "medio": [0, 0], "angolo": [0, 0]}
	var txs := [-3.2, -2.3, -1.2, -0.4, 0.4, 1.2, 2.3, 3.2]
	var ths := [0.0, 0.9, 1.8]
	for sd in range(1, n * txs.size() + 1):
		var tx: float = txs[sd % txs.size()]
		var th: float = ths[(sd / txs.size()) % ths.size()] if forma == "curvo" else 0.0
		var dist: float = 9.0 + float(sd % 3) * 4.0 + dist0
		var sx: float = float(sd % 5 - 2) * 3.5
		var m := tiro(sd, sx, dist, tx, th, tir, por, forma == "curvo")
		var s: R.Shot = m.ball.shot
		if s == null or not s.on:
			H.disposeAll()
			continue
		var g := m.gk(1)
		var d: float = absf(s.cx - g.x)
		var f: String = "centrale" if d < 1.5 else ("medio" if d < 2.8 else "angolo")
		st[f][1] += 1
		if esito(m) == "gol":
			st[f][0] += 1
		H.disposeAll()
	return st


static func tiro(sd: int, sx: float, dist: float, tx: float, th: float, tir: float, por: float, curvo: bool) -> SimMatchScript:
	var m := H.scene(sd, [true, false])
	m.paraCtl = true
	m.rifiniture = true
	m.paraSeed = sd
	var k: R.Player = m.team(0)[9]
	H.wake(k, sx, C.HL - dist)
	k.fx = 0.0
	k.fy = 1.0
	k.st.tir = tir
	if pot >= 0.0:
		k.st.sub = {"pot": pot}
	var g := m.gk(1)
	H.wake(g, 0.0, C.HL - 0.6)
	g.st.por = por
	H.give(m, k)
	var sp := {"type": "shot", "tx": tx, "ty": C.HL, "th": th, "human": true, "tratto": true}
	if curvo: # pancia della curva verso l'esterno, come un tiro a giro
		sp["curve"] = (1.0 if tx > sx else -1.0) * dist * 0.2
	m.kick(k, sp)
	m.events.clear()
	return m


static func esito(m: SimMatchScript) -> String:
	for i in 180:
		m.step(DT)
		for e: Dictionary in m.events:
			if e.type == "save" and e.p.team == 1:
				return "parata"
			if e.type == "goal":
				return "gol"
		m.events.clear()
		if m.phase != "play":
			return "fuori"
	return "fuori"
