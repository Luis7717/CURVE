# Quanto sono fluidi i giochetti del dribbling (non è un test: il runner lo ignora; Luis 2026-12-28 "i dribbling sono
# poco naturali ancora"). Per ogni giochetto, portatore, dal tocco del tasto alla fine della coreografia:
#   fermate  = volte in cui un piede in volo si ferma a mezz'aria mentre il corpo va (sotto FERMO del corpo)
#   caviglia / ginocchio = scatti: media quadratica di quanto cambia l'accelerazione da un fotogramma all'altro (cm)
#   giro     = cambio più grande della velocità del giro del corpo in un fotogramma (rad/s)
#   bacino   = cambio più grande della velocità del bacino rispetto al corpo in un fotogramma (m/s)
#   $G --headless --path godot -s res://tools/misura_scatti_skill.gd [-- --id=ID[,ID2] [--dove]]
#   --dove = i momenti peggiori del ginocchio (s, gamba, cm, stato del piede, allungo della gamba)
extends SceneTree

const TG := preload("res://tests/test_skill_gambe.gd")
const TC := preload("res://tests/test_coreo.gd")
const TD := preload("res://tests/test_dribbling.gd")
const CD := preload("res://scripts/partita/mosse/coreo_dribbling.gd")
const CS := preload("res://scripts/partita/mosse/coreo_skill.gd")
const Coreo := preload("res://scripts/partita/mosse/coreo.gd")
const DT := 1.0 / 60.0
const FERMO := 0.35


func _init() -> void:
	var solo := ""
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--id="):
			solo = a.trim_prefix("--id=")
	var tot := {"fermate": 0.0, "cav": 0.0, "gin": 0.0, "giro": 0.0, "bacino": 0.0}
	var n := 0
	for id: String in CS.IDS:
		if solo != "" and not id in solo.split(","):
			continue
		var r := misura(id)
		print("%-16s fermate %2d  caviglia %5.2f  ginocchio %5.2f  giro %5.2f  bacino %5.2f" % [id, r.fermate, r.cav, r.gin, r.giro, r.bacino])
		for k: String in tot:
			tot[k] += float(r[k])
		n += 1
	print("MEDIA            fermate %.2f  caviglia %.2f  ginocchio %.2f  giro %.2f  bacino %.2f" % [tot.fermate / n,
		tot.cav / n, tot.gin / n, tot.giro / n, tot.bacino / n])
	quit()


static func misura(id: String) -> Dictionary:
	var tempi: Array = []
	var lunghe := {"l": [], "r": []}
	var s := TD.setup(TD.first_ok_seed(), 5.0)
	var m: Object = s[0]
	m.rifiniture = true
	m.skillForza = id
	var p: Object = s[1]
	var o: Object = s[2]
	p.st.dri = 99
	o.st.dif = 20
	m.userDribble(0)
	var c: Coreo = null
	var pt := {"cav_l": [], "cav_r": [], "gin_l": [], "gin_r": []}
	var volo := {"l": [], "r": []}
	var corpo: Array = []
	var giri: Array = []
	var bac: Array = []
	for i in 420:
		m.step(DT)
		for e: Dictionary in m.events:
			if e.type == "dribble":
				var bv := Vector3(m.ball.x, 0.0, -m.ball.y)
				c = Coreo.new(p, 1.0, TC.SCALA, TC.caviglie(p), bv, Vector3(m.ball.vx, 0.0, -m.ball.vy))
				c.ostacolo = func() -> Vector3: return Vector3(o.x, 0.0, -o.y)
				CD.portatore(c, String(e.skill), float(e.side), float(e.show))
			elif e.type == "dribble_go" and c != null:
				CD.portatore_go(c)
		m.events.clear()
		if c == null:
			continue
		if c.finito:
			break
		c.passo(DT, p, m.ball)
		if c.t >= c.fine:
			break
		if c.peso < 0.99:
			continue
		var g := TG.gambe(c, p, c.pallone(), c.pallone_h())
		var base := Vector3(p.x, 0.0, -p.y)
		for k: String in pt:
			pt[k].append(base + (g.pt[k] as Vector3))
		for l: String in ["l", "r"]:
			volo[l].append(not c.piedi()[l].terra)
			lunghe[l].append(c._anca_mondo(l).distance_to(c.piedi()[l].pos) / (Coreo.GAMBA * TC.SCALA.y))
		tempi.append([c.t, c._piedi.l.ev[0].tipo if not c._piedi.l.ev.is_empty() else "-", c._piedi.r.ev[0].tipo if not c._piedi.r.ev.is_empty() else "-"])
		corpo.append(base)
		giri.append(c.yaw)
		bac.append(c.frame(TC.figura(c, p), c.pallone(), 0.0).pelvis.p)
	m.dispose()
	if OS.get_cmdline_user_args().has("--dove"):
		var top: Array = []
		for l: String in ["l", "r"]:
			var q: Array = pt["gin_" + l]
			for i in range(3, q.size()):
				var j := ((q[i] as Vector3) - 3.0 * (q[i - 1] as Vector3) + 3.0 * (q[i - 2] as Vector3) - (q[i - 3] as Vector3)).length() * 100.0
				var st := ""
				for k in range(i - 3, i + 1):
					st += "%s%.2f " % ["v" if volo[l][k] else "T", lunghe[l][k]]
				top.append([j, "   %.3f s %s %5.1f cm  %s poi %s" % [tempi[i][0], l, j, st, tempi[i][1 if l == "l" else 2]]])
		top.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
		for r: Array in top.slice(0, 9):
			print(r[1])
	var out := {"fermate": 0, "cav": _scatti(pt.cav_l, pt.cav_r), "gin": _scatti(pt.gin_l, pt.gin_r), "giro": 0.0, "bacino": 0.0}
	for l: String in ["l", "r"]:
		var q: Array = pt["cav_" + l]
		var era := true
		for i in range(2, q.size() - 2):
			var vp: float = ((q[i + 1] as Vector3) - q[i - 1]).length()
			var vc: float = ((corpo[i + 1] as Vector3) - corpo[i - 1]).length()
			var fermo: bool = volo[l][i - 2] and volo[l][i - 1] and volo[l][i] and volo[l][i + 1] and volo[l][i + 2] and vp < FERMO * vc
			if fermo and not era:
				out.fermate += 1
			era = fermo
	for i in range(1, giri.size() - 1):
		out.giro = maxf(out.giro, absf(wrapf(giri[i + 1] - giri[i], -PI, PI) - wrapf(giri[i] - giri[i - 1], -PI, PI)) / DT)
		out.bacino = maxf(out.bacino, ((bac[i + 1] as Vector3) - 2.0 * (bac[i] as Vector3) + bac[i - 1]).length() / DT)
	return out


static func _scatti(a: Array, b: Array) -> float:
	var s := 0.0
	var n := 0
	for q: Array in [a, b]:
		for i in range(3, q.size()):
			s += ((q[i] as Vector3) - 3.0 * (q[i - 1] as Vector3) + 3.0 * (q[i - 2] as Vector3) - (q[i - 3] as Vector3)).length_squared()
			n += 1
	return sqrt(s / maxi(1, n)) * 100.0
