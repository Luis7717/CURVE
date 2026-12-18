# Misura da dove tira la CPU (non è un test). Luis 2026-12-09: "l'avversario tira spesso da lontano al posto di
# cercare di avvicinarsi, soprattutto dalle zone centrali". Partite vere col dito finto (tools/dito_motore.gd) e le
# opzioni del gioco; per ogni tiro della CPU (squadra 1, attacca verso −y): distanza dalla porta, centrale o
# laterale, se aveva campo libero davanti (nessun avversario entro LIBERO_M nel cono verso la porta), gol.
#   $G --headless --path godot -s res://tools/misura_tiri_cpu.gd -- --partite=6 [--seme=1] [--tempo=90]
extends SceneTree

const H := preload("res://tests/harness.gd")
const R := preload("res://sim/records.gd")
const C := preload("res://sim/core.gd")
const Stili := preload("res://sim/stili.gd")
const Dito := preload("res://tools/dito_motore.gd")

const LIBERO_M := 7.0
const FASCE := [["dentro 16 m", 0.0, 16.0], ["16-22 m", 16.0, 22.0], ["22-28 m", 22.0, 28.0], ["oltre 28 m", 28.0, 999.0]]

var tot := {}


func _init() -> void:
	var opz := {}
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--"):
			var kv := a.substr(2).split("=", true, 1)
			opz[kv[0]] = kv[1] if kv.size() > 1 else "1"
	var partite := int(opz.get("partite", "6"))
	var seme0 := int(opz.get("seme", "1"))
	for k in partite:
		_partita(seme0 + k, float(opz.get("tempo", "90")))
	var n: float = tot.get("n", 0.0)
	print("tiri CPU %d in %d partite (%.1f a partita), gol %d" % [n, partite, n / partite, tot.get("gol", 0.0)])
	for f: Array in FASCE:
		var k: String = f[0]
		var nf: float = tot.get(k + ".n", 0.0)
		print("%-12s %4d (%3d%%) · centrali %3d · con campo libero davanti %3d · da calcio piazzato %3d · gol %d" % [k, nf, int(100.0 * nf / maxf(n, 1.0)),
			tot.get(k + ".centro", 0.0), tot.get(k + ".libero", 0.0), tot.get(k + ".piazzato", 0.0), tot.get(k + ".gol", 0.0)])
	H.disposeAll()
	quit(0)


func _add(k: String, v: float = 1.0) -> void:
	tot[k] = float(tot.get(k, 0.0)) + v


func _partita(sd: int, tempo: float) -> void:
	var ta := H.mkTeam("A", 62.0, sd * 7 + 1, "4-4-2")
	var tb := H.mkTeam("B", 62.0, sd * 13 + 5, "4-4-2")
	var st := Stili.perSquadra(sd, "Real", 62.0, String(tb.formation))
	tb["stileAtt"] = st.get("att", "equilibrato")
	tb["stileDif"] = st.get("dif", "equilibrata")
	var extra := {"portaAuto": true, "testa": true, "rifiniture": true, "falli": true, "contatti": true, "attacco": true,
		"retropassaggio": true, "cervello": true, "zone": true, "parata": true}
	var m := H.newMatch(sd, tempo, [true, false], ta, tb, "", extra)
	var dito: Dito = Dito.new(sd * 31 + 7)
	var frames := 0
	var ultimo: Variant = null
	var fascia_tiro := ""
	var sh_ult: Variant = null
	var info := ""
	var porta := OS.get_cmdline_user_args().has("--porta")
	while m.phase != "full" and frames < 60 * 60 * 30:
		frames += 1
		dito.passo(m, H.DT, H.DT)
		m.step(H.DT)
		if m.phase == "half":
			m.startSecondHalf()
		var sh = m.ball.shot
		if porta and sh != null and sh != sh_ult and sh.team == 1 and m.ball.kick != null and m.ball.kick.kicker != null:
			var kk: R.Player = m.ball.kick.kicker
			var g: R.Player = m.gk(0)
			info = "da %.1f m · v %.1f · porta x %.2f h %.2f %s · portiere x %.2f (scarto %.2f) por %d tuf %d rif %d reazione %.2f s · volo %.2f s" % [
				C.hyp(kk.x, kk.y + m.HL), C.hyp(m.ball.vx, m.ball.vy), sh.cx, sh.ch, "dentro" if sh.on else "fuori", sh.gx0,
				absf(sh.cx - sh.gx0), int(g.st.sv("por")), int(g.st.sv("tuf")), int(g.st.sv("rif")), g.reactT, sh.tc]
		if sh != null:
			sh_ult = sh
		for e: Dictionary in m.events:
			if porta and info != "" and (e.get("type") == "goal" or e.get("type") == "save"):
				print("  %s %s" % ["GOL    " if e.get("type") == "goal" else "PARATA ", info])
				info = ""
			if e.get("type") == "goal" and int(e.get("team", -1)) == 1 and fascia_tiro != "":
				_add("gol")
				_add(fascia_tiro + ".gol")
				fascia_tiro = ""
		m.events.clear()
		var k = m.ball.kick
		if k != null and k != ultimo and k.type == "shot" and k.team == 1 and k.kicker != null:
			fascia_tiro = _tiro(m, k.kicker)
			if k.rs != "":
				_add(fascia_tiro + ".piazzato")
		ultimo = k


func _tiro(m, p: R.Player) -> String:
	var gy: float = -m.HL
	var dg: float = C.hyp(p.x, p.y - gy)
	var nome := ""
	for f: Array in FASCE:
		if dg >= f[1] and dg < f[2]:
			nome = f[0]
	_add("n")
	_add(nome + ".n")
	if absf(p.x) < 12.0:
		_add(nome + ".centro")
	var gdx: float = -p.x
	var gdy: float = gy - p.y
	var gn: float = maxf(C.hyp(gdx, gdy), 0.1)
	var libero := true
	for o: R.Player in m.players:
		if o.team == 1 or o.off or o.pos == "P":
			continue
		var dx: float = o.x - p.x
		var dy: float = o.y - p.y
		var d: float = C.hyp(dx, dy)
		if d < LIBERO_M and (dx * gdx + dy * gdy) / maxf(d * gn, 0.01) > 0.5:
			libero = false
	if libero:
		_add(nome + ".libero")
	if OS.get_cmdline_user_args().has("--righe") and dg > 20.0:
		var vic := 99.0
		for o: R.Player in m.players:
			if o.team != 1 and not o.off:
				vic = minf(vic, C.hyp(o.x - p.x, o.y - p.y))
		print("  tiro da %.1f m x %.1f · deciso %s si %s · col pallone da %.2f s · avversario a %.1f m · stun %.2f" % [dg, p.x,
			p.lontanoDa == p.presaT, p.lontanoSi, m.time - p.presaT, vic, p.stun])
	return nome
