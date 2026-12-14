# Diagnosi di un report (.partita): rigioca la partita senza grafica e stampa, nella finestra di tempo chiesta, pallone,
# portatore, linea del fuorigioco e i giocatori scelti (posizione, meta, stato, fuorigioco, linea della persona).
#   $G --headless --path godot -s res://tools/diag_report.gd -- --file=X.partita --da=95 --a=104 [--chi=Palumbo,FORM]
#       [--ogni=0.25] [--squadra=0] [--eventi]
extends SceneTree

const Reg := preload("res://scripts/partita/registrazione.gd")
const SimMatch := preload("res://sim/match.gd")


func _init() -> void:
	var a := {}
	for s: String in OS.get_cmdline_user_args():
		var kv := s.trim_prefix("--").split("=", true, 1)
		a[kv[0]] = kv[1] if kv.size() > 1 else "1"
	var reg := Reg.da_dati(Reg.carica(String(a.get("file", ""))))
	var m: Object = SimMatch.new(Reg._copia(reg.opz_m))
	var da := float(a.get("da", 0.0))
	var fino := float(a.get("a", 9999.0))
	var ogni := float(a.get("ogni", 0.25))
	var chi: PackedStringArray = String(a.get("chi", "")).split(",", false)
	var squadra := int(a.get("squadra", reg.me))
	var prossimo := da
	var k := 0
	reg.ricomincia()
	while not reg.finito() and m.time <= fino:
		var stampa := func(mm: Object, _kk: int) -> void:
			if a.has("eventi") and mm.time >= da:
				for e: Dictionary in mm.events:
					print("   ev %.2f %s" % [mm.time, _ev(e)])
		k = int(reg.rigioca_fotogramma(m, k, stampa).k)
		if m.time >= prossimo and m.time >= da:
			prossimo = m.time + ogni
			_riga(m, chi, squadra)
	quit()


func _ev(e: Dictionary) -> String:
	var o := {}
	for kk: String in e:
		var v: Variant = e[kk]
		o[kk] = v.name if v is Object and "name" in v else v
	return str(o)


func _riga(m: Object, chi: PackedStringArray, tm: int) -> void:
	var b: Object = m.ball
	var ow: String = b.owner.name if b.owner != null else "-"
	var dir := -1.0 if tm else 1.0
	print("t %.2f %s  palla (%.1f,%.1f,h%.1f) di %s  linea fuorigioco %.1f  kick %s" % [m.time, m.phase, b.x, b.y, b.h,
		ow, float(m.offLine[tm]) * dir, (b.kick.type + " off" + str(b.kick.off.map(func(q: Object) -> String: return q.name)) + " per " + (b.kick.mira.name if b.kick.mira != null else "-")) if b.kick != null else "-"])
	for p: Object in m.players:
		if p.team != tm:
			continue
		var tieni := chi.is_empty()
		for c: String in chi:
			if p.name.contains(c):
				tieni = true
		if not tieni:
			continue
		var run: Variant = m.runOf(p)
		print("    %-14s pos %s (%.1f,%.1f) meta (%.1f,%.1f) v %.1f %s off=%s run=%s ctrl=%s sprint=%s cv=%d (%.1f,%.1f)" % [p.name, p.pos,
			p.x, p.y, p.tx, p.ty, Vector2(p.vx, p.vy).length(), p.state, p.off, run != null, m.ctrl[tm] == p, p.sprint, p.cvK, p.cvX, p.cvY])
