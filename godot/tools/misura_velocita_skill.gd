# Quanto sembrano veloci i giochetti (Luis 2026-12-29, "alcune sono un po' troppo veloci nell'animazione e sembrano
# accelerate"): velocità delle caviglie rispetto al corpo e del giro del corpo, a tempo pieno (1,0), prima dello
# scatto. Serve a scegliere dribbling_regia.gd TS_SKILL.
#   $G --headless --path godot -s res://tools/misura_velocita_skill.gd
extends SceneTree

const TG := preload("res://tests/test_skill_gambe.gd")
const TD := preload("res://tests/test_dribbling.gd")
const TC := preload("res://tests/test_coreo.gd")
const CS := preload("res://scripts/partita/mosse/coreo_skill.gd")
const CD := preload("res://scripts/partita/mosse/coreo_dribbling.gd")
const Coreo := preload("res://scripts/partita/mosse/coreo.gd")
const Regia := preload("res://scripts/partita/dribbling_regia.gd")
const DT := 1.0 / 120.0


func _init() -> void:
	for id: String in CS.IDS:
		var r := misura(id)
		print("%-16s show %.2f  piede medio %4.1f  alto (90%%) %4.1f m/s  giro %4.0f gradi/s  tempo %.2f" % [id, r.show, r.medio, r.alto, r.giro, Regia.ts_skill(id)])
	quit()


static func misura(id: String) -> Dictionary:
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
	var show := 0.0
	var prima := {}
	var yaw0 := 0.0
	var vel: Array[float] = []
	var giri: Array[float] = []
	for i in 420:
		m.step(DT)
		for e: Dictionary in m.events:
			if e.type == "dribble":
				show = e.show
				c = Coreo.new(p, 1.0, TC.SCALA, TC.caviglie(p), Vector3(m.ball.x, 0.0, -m.ball.y), Vector3(m.ball.vx, 0.0, -m.ball.vy))
				c.ostacolo = func() -> Vector3: return Vector3(o.x, 0.0, -o.y)
				CD.portatore(c, String(e.skill), float(e.side), show)
			elif e.type == "dribble_go" and c != null:
				CD.portatore_go(c)
		m.events.clear()
		if c == null:
			continue
		if c.finito or c.t > show:
			break
		c.passo(DT, p, m.ball)
		var r := TG.gambe(c, p, Vector3(m.ball.x, 0.0, -m.ball.y), 0.0)
		var corpo := Vector3(p.x, 0.0, -p.y)
		for k in ["cav_l", "cav_r"]:
			var v: Vector3 = r.pt[k] - corpo
			if prima.has(k):
				vel.append(v.distance_to(prima[k]) / DT)
			prima[k] = v
		if giri.size() > 0 or yaw0 != 0.0:
			giri.append(absf(angle_difference(yaw0, c.yaw)) / DT)
		yaw0 = c.yaw
	m.dispose()
	vel.sort()
	giri.sort()
	var tot := 0.0
	for x in vel:
		tot += x
	return {"show": show, "medio": tot / maxf(1.0, vel.size()), "alto": vel[int(vel.size() * 0.9)] if vel.size() > 0 else 0.0,
		"giro": rad_to_deg(giri[int(giri.size() * 0.9)]) if giri.size() > 0 else 0.0}
