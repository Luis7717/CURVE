# Comandi a un dito (porting di src/input.js). Traduce i tocchi in ordini per la squadra `team`.
# Logica pura: niente nodi né eventi di Godot. Riceve posizioni sullo schermo (punti logici, come la vista) e il tempo
# in millisecondi, così gira anche nei test senza schermo (tests/test_gesti.gd) con una vista finta.
#
# La vista (scripts/partita/vista.gd o vista_finta.gd, senza tipo: basta che abbia questi metodi) serve per:
#   world_to_screen(x, y, h) -> Vector3(x_px, y_px, visibile 1/0)   (visibile = davanti alla telecamera)
#   screen_to_field(p) -> Vector2                                    (non finito = il dito guarda il cielo)
#   screen_to_goal(p, gy) -> Vector3(x, h, 1/0)                       (facoltativo; se manca: omografia, vedi sotto)
#   show_path(punti, kind) / clear_path()                             (kind "run", "pass", "shot", "def")
#   user_yaw, cam_drag                                                (visuale girata col dito)
# Gli ordini vanno a `out` (stessi nomi del JS: kick, move, stop, dive, sw, path, run): nel gioco è ComandiPartita,
# che li gira al motore; nei test un registratore.
extends RefCounted

const SimMatchScript := preload("res://sim/match.gd")
const C := preload("res://sim/core.gd")
const R := preload("res://sim/records.gd")
const VD := preload("res://scripts/partita/visuale_dito.gd")

const HW := C.HW
const HL := C.HL
const GW := C.GW
const GH := C.GH
const ALTO_FUORI := 4.0 # il dito sopra la traversa fino a tanto (m) è ancora un tiro (alto, fuori)
const LATO_FUORI := 5.0 # ... e di lato oltre il palo fino a tanto (m)
const NO_OFFSIDE := ["throw", "goalkick", "corner"] # ripartenze senza fuorigioco
const PASS_SNAP := 5.0          # la linea che finisce entro tanti metri da un compagno è un passaggio a lui (m)
const PUNTO_OGNI_PX := 5.0      # un nuovo punto della linea ogni tanti px di dito
const PUNTI_MAX := 150          # oltre, si toglie il secondo punto (il primo è il pallone o il giocatore)
const LINEA_MIN_PX := 28.0      # linea più corta di così (px sullo schermo) = nessun ordine
# Annullare la linea (Luis 2026-12-17, report: "a volte avvio il passaggio ma cambio idea, tirando giù il dito come ho
# fatto io si cancella la linea"): mentre si disegna (calcio, di prima, colpo di testa, linea di difesa) il dito portato
# negli ultimi ANNULLA_PX in basso dello schermo accende la striscia "✕ Annulla" (hud.mostra_annulla); alzato lì, niente
# ordine. Tornando su la linea vale di nuovo.
const ANNULLA_PX := 44.0
const MODI_ANNULLA := ["draw", "prima", "head", "dpath"]
## forza del dito (sim/match.gd TIRO_FORZA_*, Luis 2026-12-15): velocità della linea dal tocco alla fine, in schermi (altezza)
## al secondo; fino a FORZA_V0 = 0%, da FORZA_V1 = 100% (misurati sui report: passaggi ~1, tiri mirati 0,2-0,5)
const FORZA_V0 := 0.3
const FORZA_V1 := 2.0
const TOCCO_PX := 16.0          # tocco: il dito si è spostato meno di così (px) ...
const TOCCO_MS := 320           # ... ed è rimasto giù meno di così (ms)
const TENUTO_MS := 110          # tenendo premuto oltre questo tempo (ms) ...
const TENUTO_PX := 12.0         # ... o muovendo il dito più di così (px) il giocatore controllato segue il dito
const TUFFO_MIN_PX := 22.0      # linea del portiere più corta = niente tuffo
const PRESA_PORTATORE := [64.0, 0.085]  # raggio di presa attorno al pallone o al portatore: max(px, frazione dell'altezza)
const PRESA_PROPRIO := [50.0, 0.065]    # raggio di presa di un proprio giocatore (linea di difesa)
const PRESA_COMPAGNO := [46.0, 0.06]    # raggio di presa di un compagno (tocco per comandarlo)
# Di prima: mentre il nostro passaggio viaggia, dito sul compagno che lo riceve = si disegna già il calcio dopo
const PRIMA_VOLO_M := 6.0       # vale per un compagno entro tanti metri dal volo previsto del pallone
const PRIMA_VOLO_SEC := 3.0     # volo previsto per tanti secondi


## Ordini al motore (le funzioni `out` di src/main.js)
class ComandiPartita:
	extends RefCounted
	var m: SimMatchScript
	var tm := 0

	func _init(match_: SimMatchScript, team_: int) -> void:
		m = match_
		tm = team_

	func kick(spec: Dictionary) -> void:
		m.userKick(tm, spec)

	func move(x: float, y: float, held: bool, sprint: Variant = null) -> void:
		m.userMove(tm, x, y, held, sprint)

	func stop() -> void:
		m.userStop(tm)

	func dive(dx: float, th: float) -> void:
		m.userDive(tm, dx, th)

	func sw(i: int) -> void:
		m.userSwitch(tm, m.team(tm)[i])

	func path(punti: Array) -> void:
		m.userPath(tm, punti)

	func run(i: int, punti: Array) -> void:
		m.userRun(tm, m.team(tm)[i], punti)

	func queue(i: int, spec: Dictionary) -> void:
		m.userQueue(tm, m.team(tm)[i], spec)

	func header(spec: Dictionary) -> void:
		m.userHeader(tm, spec)


var partita: SimMatchScript = null
var team := 0
var vista = null                 # vedi in cima (senza tipo: vista vera o finta)
var out = null                   # ComandiPartita o registratore dei test
var enabled := false
var dim := Vector2(390.0, 844.0) # misura dello schermo in punti logici (w, h)

var mode := ""                   # "" (nessuno), "draw", "dpath", "cam", "dive", "move", "head" (colpo di testa)
var pts: Array = []              # punti della linea: {x, y, h, sx, sy, goal?}
var sx := 0.0
var sy := 0.0
var x := 0.0
var y := 0.0
var t0 := 0
var _forza := -1.0 # forza del dito dell'ultimo calcio disegnato (forza_dito)
var moved := 0.0
var annulla := false             # il dito che disegna è nella striscia in basso: alzato lì la linea si annulla
var dito := -1                   # indice del dito giù (−1 = nessuno): un dito solo alla volta
var drawing := false             # col pallone, mentre si disegna (rallenty più forte, visuale larga)
var cam_on := false              # la visuale sta girando col dito
var yaw0 := 0.0
var move_partito := false        # il dito tenuto ha già mosso il controllato (poi niente più visuale in difesa)
var cam_used := false            # la persona ha già girato la visuale almeno una volta (per la scritta d'aiuto)
var runner: R.Player = null      # giocatore della linea di difesa
## anteprima del calcio che si sta disegnando, per l'HUD: punti del volo {x, y, h}, linea del fuorigioco, ricevitore
var anteprima := {"punti": [], "fuorigioco": NAN, "ricevitore": null}
var prima_p: R.Player = null     # di prima: compagno da cui parte la linea che si sta disegnando
## di prima: calcio già preparato che aspetta il pallone {p, punti [{x, y, h}], tiro}; {} = nessuno (vedi attesa_viva)
var attesa := {}


func set_match(m: SimMatchScript, tm: int) -> void:
	partita = m
	team = tm
	attesa = {}
	cancel()


func cancel() -> void:
	mode = ""
	annulla = false
	dito = -1
	drawing = false
	pts = []
	prima_p = null
	end_cam()
	_pulisci_anteprima()
	if vista != null:
		vista.clear_path()


func end_cam() -> void:
	cam_on = false
	if vista != null:
		vista.cam_drag = false


func _pulisci_anteprima() -> void:
	anteprima = {"punti": [], "fuorigioco": NAN, "ricevitore": null}


func _schermo(px: float, py: float, ph: float) -> Vector3:
	return vista.world_to_screen(px, py, ph)


# ---------------------------------------------------------------- dito giù
func down(p: Vector2, now_ms: int, indice: int = 0) -> void:
	var m := partita
	if m == null or not enabled or dito >= 0:
		return
	dito = indice
	sx = p.x
	x = p.x
	sy = p.y
	y = p.y
	t0 = now_ms
	moved = 0.0
	annulla = false
	move_partito = false
	var T := team
	var b := m.ball
	var c: R.Player = m.ctrl[T]
	var hint: String = m.hint(T)
	if hint == "dive":
		mode = "dive"
		return
	# colpo di testa controllato (sim/testa.gd): come col pallone nel rallenty (Luis 2026-11-23): dito vicino a chi
	# colpisce = linea dal giocatore (tiro in porta o passaggio di testa); lontano = trascinando gira la visuale
	if m.headFor(T):
		var hp: R.Player = m.headWin.p
		var sh := _schermo(hp.x, hp.y, 1.0)
		var Rh := maxf(PRESA_PORTATORE[0], dim.y * PRESA_PORTATORE[1])
		if sh.z > 0.5 and Vector2(x - sh.x, y - sh.y).length() < Rh:
			mode = "head"
			pts = [{"x": hp.x, "y": hp.y, "h": 0.0, "sx": x, "sy": y}]
		else:
			mode = "cam"
			cam_on = false
			yaw0 = vista.user_yaw
		return
	if c != null and b.owner == c and (hint == "attack" or hint == "restart"):
		var sp := _schermo(b.x, b.y, 0.3)
		var sc := _schermo(c.x, c.y, 1.0)
		var Rr := maxf(PRESA_PORTATORE[0], dim.y * PRESA_PORTATORE[1])
		# sulle riprese il dito disegna dalla palla ovunque si appoggi, tranne nel calcio d'angolo, nella nostra rimessa
		# laterale e nella nostra punizione (Luis 2026-12-04): lì solo vicino al battitore (lontano gira la visuale, come
		# nel rallenty; VD.restart_cam_on)
		if (sp.z > 0.5 and Vector2(x - sp.x, y - sp.y).length() < Rr) or (sc.z > 0.5 and Vector2(x - sc.x, y - sc.y).length() < Rr) \
				or (hint == "restart" and not VD.restart_cam_on(m, T)):
			mode = "draw"
			drawing = true
			pts = [{"x": b.x, "y": b.y, "h": 0.0, "sx": x, "sy": y}]
			return
	# col pallone nostro (rallenty o gioco normale col portatore che corre da solo, Luis 2026-11-24): dito lontano dal
	# portatore = trascinando di lato gira la visuale; il tocco breve (sul campo o su un compagno) non fa niente: il
	# passaggio si disegna sempre
	if (c != null and b.owner == c and hint == "attack" and VD.drag_cam_on(m, T)) or VD.restart_cam_on(m, T):
		mode = "cam"
		cam_on = false
		yaw0 = vista.user_yaw
		return
	# di prima: il nostro passaggio viaggia e il dito è sul compagno che lo riceve = si disegna già il calcio dopo
	if hint == "loose":
		var rp := _ricevente(x, y)
		if rp != null:
			mode = "prima"
			drawing = true
			prima_p = rp
			pts = [{"x": rp.x, "y": rp.y, "h": 0.0, "sx": x, "sy": y}]
			return
	# difesa: dito su un proprio giocatore = linea da fargli seguire (tutti tranne il portiere)
	if hint == "defend" or hint == "loose":
		var r := near_own(x, y)
		if r != null:
			mode = "dpath"
			runner = r
			pts = [{"x": r.x, "y": r.y, "h": 0.0, "sx": x, "sy": y}]
			return
	mode = "move"


## proprio giocatore (non portiere, compreso quello controllato) sotto il dito
func near_own(px: float, py: float) -> R.Player:
	var m := partita
	var best: R.Player = null
	var bd := maxf(PRESA_PROPRIO[0], dim.y * PRESA_PROPRIO[1])
	for p: R.Player in m.players:
		if p.team != team or p.off or p.pos == "P":
			continue
		var s := _schermo(p.x, p.y, 0.9)
		var d := Vector2(px - s.x, py - s.y).length()
		if s.z > 0.5 and d < bd:
			bd = d
			best = p
	return best


func near_mate(px: float, py: float) -> R.Player:
	var m := partita
	var best: R.Player = null
	var bd := maxf(PRESA_COMPAGNO[0], dim.y * PRESA_COMPAGNO[1])
	for p: R.Player in m.players:
		if p.team != team or p.off or p == m.ctrl[team]:
			continue
		var s := _schermo(p.x, p.y, 0.9)
		var d := Vector2(px - s.x, py - s.y).length()
		if s.z > 0.5 and d < bd:
			bd = d
			best = p
	return best


func goal_y() -> float:
	return HL if team == 0 else -HL


func own_goal_y() -> float:
	return -goal_y()


## compagno (chiunque, tranne il portatore) vicino a un punto del campo
func mate_at(px: float, py: float, Rr: float = PASS_SNAP) -> R.Player:
	var m := partita
	var best: R.Player = null
	var bd := Rr
	for p: R.Player in m.players:
		if p.team == team and not p.off and p != m.ctrl[team]:
			var d := C.hyp(p.x - px, p.y - py)
			if d < bd:
				bd = d
				best = p
	return best


## la linea è una strada da correre? Mai più (Luis 2026-11-22): col pallone ogni linea è un passaggio o un tiro,
## il portatore si muove da solo. Resta per chi la chiede ancora (gioco.gd: rallenty del disegno).
func run_path() -> bool:
	return false


## punto del campo sotto il dito; null se guarda il cielo
func _campo(px: float, py: float) -> Variant:
	var g: Vector2 = vista.screen_to_field(Vector2(px, py))
	return g if g.is_finite() else null


## punto (x, h) del piano della porta y = gy sotto il dito; null se il piano è dietro la telecamera
func _porta(px: float, py: float, gy: float) -> Variant:
	if vista.has_method("screen_to_goal"):
		var q: Vector3 = vista.screen_to_goal(Vector2(px, py), gy)
		return Vector2(q.x, q.y) if q.z > 0.5 else null
	return porta_da_omografia(vista, Vector2(px, py), gy)


## punto del campo (o della porta) sotto il dito
func pick(px: float, py: float) -> Variant:
	var gy := goal_y()
	var gv: Variant = _campo(px, py)
	var qv: Variant = _porta(px, py, gy)
	var beyond := gv == null or (absf((gv as Vector2).y) > HL and signf((gv as Vector2).y) == signf(gy))
	if qv != null and beyond:
		var q: Vector2 = qv
		# anche sopra la traversa e di lato (tiro alto o fuori, Luis 2026-12-01): resta un tiro, non un passaggio
		if q.y >= 0.0 and q.y < GH + ALTO_FUORI and absf(q.x) < GW / 2.0 + LATO_FUORI:
			return {"x": q.x, "y": gy, "h": maxf(0.15, q.y), "goal": true}
	if gv == null:
		return null
	var g: Vector2 = gv
	return {"x": clampf(g.x, -HW - 2.0, HW + 2.0), "y": clampf(g.y, -HL - 2.0, HL + 2.0), "h": 0.0}


# ---------------------------------------------------------------- dito che si muove
func move_ev(p: Vector2, indice: int = 0) -> void:
	if indice != dito or dito < 0:
		return
	moved += Vector2(p.x - x, p.y - y).length()
	x = p.x
	y = p.y
	annulla = MODI_ANNULLA.has(mode) and in_annulla(y)
	if mode == "draw" or mode == "head" or mode == "prima":
		var last: Dictionary = pts[-1]
		if Vector2(x - last.sx, y - last.sy).length() >= PUNTO_OGNI_PX:
			var q: Variant = pick(x, y)
			if q != null:
				q.sx = x
				q.sy = y
				pts.append(q)
				if pts.size() > PUNTI_MAX:
					pts.remove_at(1)
			if mode == "head":
				show_head()
			elif mode == "prima":
				_mostra_prima()
			else:
				show_path()
	elif mode == "move" and not move_partito and VD.defense_cam_on(partita, team) and VD.is_cam_drag(x - sx, y - sy):
		# in difesa (Luis 2026-12-02): il dito che parte subito di lato gira la visuale; tenuto fermo (TENUTO_MS) muove
		# il controllato come prima, e dopo segue il dito anche di lato
		mode = "cam"
		cam_on = true
		cam_used = true
		yaw0 = vista.user_yaw
		vista.user_yaw = VD.drag_yaw(yaw0, x - sx, dim.x)
		vista.cam_drag = true
	elif mode == "dpath":
		var last: Dictionary = pts[-1]
		if Vector2(x - last.sx, y - last.sy).length() >= PUNTO_OGNI_PX:
			var g: Variant = _campo(x, y)
			if g != null:
				pts.append({"x": g.x, "y": g.y, "h": 0.0, "sx": x, "sy": y})
				if pts.size() > PUNTI_MAX:
					pts.remove_at(1)
			# la linea di difesa si vede già tagliata alla lunghezza massima (il motore la taglia allo stesso modo)
			if pts.size() >= 2:
				vista.show_path(_xy([pts[0]] + linea_difesa_tagliata()), "def")
	elif mode == "cam":
		# la visuale parte quando il dito si sposta abbastanza di lato, poi lo segue (angolo e limiti: visuale_dito.gd)
		var dx := x - sx
		if not cam_on and VD.is_cam_drag(dx, y - sy):
			cam_on = true
			cam_used = true
		if cam_on and VD.drag_cam_on(partita, team):
			vista.user_yaw = VD.drag_yaw(yaw0, dx, dim.x)
			vista.cam_drag = true
		else:
			vista.cam_drag = false
	elif mode == "dive":
		# linea dal portiere verso il punto della porta dove tuffarsi: il tuffo parte quando si alza il dito
		var t: Variant = dive_target()
		var g := partita.gk(team)
		if t != null:
			vista.show_path(PackedVector2Array([Vector2(g.x, g.y), Vector2(t.x, own_goal_y())]), "shot")


## punti della linea di difesa (senza il primo, il giocatore) tagliati a partita.runMaxLen() dal giocatore
func linea_difesa_tagliata() -> Array:
	if pts.size() < 2:
		return []
	var lungo: float = partita.runMaxLen() if partita != null else SimMatchScript.RUN_MAX_LEN
	return SimMatchScript.clipLen(pts[0].x, pts[0].y, pts.slice(1), lungo)


static func _xy(lista: Array) -> PackedVector2Array:
	var out_: PackedVector2Array = []
	for q: Dictionary in lista:
		out_.append(Vector2(q.x, q.y))
	return out_


func show_path() -> void:
	var m := partita
	var b := m.ball
	if pts.size() < 2:
		return
	pts[0].x = b.x
	pts[0].y = b.y
	var e: Dictionary = pts[-1]
	var recv: R.Player = null
	if not e.get("goal", false):
		recv = mate_at(e.x, e.y)
	vista.show_path(_xy(pts), "shot" if e.get("goal", false) else "pass", float(e.get("h", 0.0)) if e.get("goal", false) else 0.0)
	# anteprima del volo vero e linea del fuorigioco (non vale su rimessa, rinvio e angolo)
	var c: R.Player = m.ctrl[team]
	if c == null or b.owner != c:
		return
	var free: bool = m.phase == "restart" and NO_OFFSIDE.has(m.restart.type)
	anteprima = {"punti": m.predictKick(c, spec()), "fuorigioco": NAN if free else m.offsideY(team), "ricevitore": recv}


## linea del colpo di testa: dal giocatore che colpisce alla fine del dito ("shot" verso la porta, "pass" = sponda)
func show_head() -> void:
	var m := partita
	if pts.size() < 2 or m.headWin == null:
		return
	var hp: R.Player = m.headWin.p
	pts[0].x = hp.x
	pts[0].y = hp.y
	var e: Dictionary = pts[-1]
	vista.show_path(_xy([pts[0], e]), "shot" if (e.get("goal", false) and m.headCanShoot()) else "pass")


## ordine del colpo di testa dalla linea: in porta {goal, tx, th}, altrimenti sponda verso il compagno vicino alla fine
## della linea (entro PASS_SNAP) o verso il punto del campo
func head_spec() -> Dictionary:
	var e: Dictionary = pts[-1]
	if e.get("goal", false) and partita.headCanShoot(): # in difesa o lontano dalla porta la linea è un passaggio
		return {"goal": true, "tx": e.x, "th": e.h}
	var q := mate_at(e.x, e.y)
	if q != null and (partita.headWin == null or q != partita.headWin.p):
		return {"goal": false, "tx": q.x + q.vx * 0.4, "ty": q.y + q.vy * 0.4}
	return {"goal": false, "tx": e.x, "ty": e.y}


func spec() -> Dictionary:
	return spec_da(partita.ball.x, partita.ball.y)


## calcio che si sta disegnando dal pallone, per la carica della gamba del portatore (figura_mocap.gd, Luis
## 2026-12-04): {p, stile (mosse/calcio_posa.gd: collo, giro, rasoterra, piatto, lancio)} oppure {} se non c'è
## (linea ancora troppo corta per un calcio, pallone non del controllato, rimessa laterale: si lancia con le mani)
func carica_calcio() -> Dictionary:
	var m := partita
	if mode != "draw" or m == null or pts.size() < 2 or _lunghezza_px(pts) <= LINEA_MIN_PX:
		return {}
	var c: R.Player = m.ctrl[team]
	if c == null or m.ball.owner != c or (m.phase == "restart" and m.restart != null and m.restart.type == "throw"):
		return {}
	var sp := spec()
	var D: float = maxf(1.0, C.hyp(float(sp.tx) - m.ball.x, float(sp.ty) - m.ball.y))
	var curvo := SimMatchScript.curveIsCurved(D, clampf(float(sp.get("curve", 0.0)), -D * 0.3, D * 0.3))
	var st := "piatto"
	if sp.get("type", "") == "shot":
		st = "giro" if curvo else ("collo" if float(sp.get("th", 0.0)) > SimMatchScript.TIRO_ALTO_H else "rasoterra")
	elif (curvo and D > SimMatchScript.CURVE_GROUND_M) or D > SimMatchScript.TRATTO_LOFT_M:
		st = "lancio"
	return {"p": c, "stile": st}


## calcio della linea pts partendo da (bx, by): il pallone, o il compagno che lo riceverà (di prima)
func spec_da(bx: float, by: float) -> Dictionary:
	var e: Dictionary = pts[-1]
	var gy := goal_y()
	var tx: float = e.x
	var ty: float = e.y
	var type := "auto"
	var th := 0.0
	if e.get("goal", false):
		type = "shot"
		th = e.h
		ty = gy
	var dx := tx - bx
	var dy := ty - by
	var D := C.hyp(dx, dy)
	if D == 0.0:
		D = 1.0
	var nx := -dy / D
	var ny := dx / D
	var curve := 0.0
	for q: Dictionary in pts:
		if q.get("goal", false):
			continue
		var d: float = (q.x - bx) * nx + (q.y - by) * ny
		if absf(d) > absf(curve):
			curve = d
	# tratto: il motore sceglie il colpo dalla forma della linea (dritta = rasoterra, curva = a effetto e alta)
	return {"type": type, "tx": tx, "ty": ty, "th": th, "curve": curve, "tratto": true}


## punto della propria porta sotto il dito (la telecamera è dietro la porta mentre si para): {x, h} o null
func dive_target() -> Variant:
	var qv: Variant = _porta(x, y, own_goal_y())
	if qv == null:
		return null
	var q: Vector2 = qv
	return {"x": clampf(q.x, -GW / 2.0 - 1.5, GW / 2.0 + 1.5), "h": clampf(q.y, 0.2, GH + 0.4)}


func do_dive() -> void:
	vista.clear_path()
	var t: Variant = dive_target()
	var g := partita.gk(team)
	if t != null:
		out.dive(t.x - g.x, t.h)
		return
	# riserva: gesto senza punto in porta (vecchio comando: verso e lunghezza dello scorrimento)
	var dx := x - sx
	var dy := y - sy
	var w := dim.x * 0.36
	var s := _verso_schermo(g)
	out.dive(s * clampf(dx / w, -1.0, 1.0) * 3.7, clampf(1.0 - (dy / w) * 1.5, 0.2, 2.5))


# +1 se sullo schermo la x del campo cresce verso destra, −1 se al contrario (il `flip` della vista web)
func _verso_schermo(g: R.Player) -> float:
	var a := _schermo(g.x, g.y, 0.0)
	var b := _schermo(g.x + 1.0, g.y, 0.0)
	return 1.0 if b.x >= a.x else -1.0


# ---------------------------------------------------------------- dito su
## annullato = tocco interrotto dal sistema (gesto di iOS, chiamata, app in sottofondo): nessun ordine.
## La posizione del rilascio non conta (come pointerup in src/input.js): vale l'ultimo punto trascinato.
func up(_p: Vector2, now_ms: int, indice: int = 0, annullato: bool = false) -> void:
	if indice != dito or dito < 0:
		return
	if annullato or (annulla and MODI_ANNULLA.has(mode)):
		if mode == "dpath":
			runner = null
		cancel()
		return
	var m := partita
	var T := team
	dito = -1
	var dt := now_ms - t0
	var dist := Vector2(x - sx, y - sy).length()
	var md := mode
	mode = ""
	if m == null:
		return
	if md == "draw" or md == "prima":
		_forza = forza_dito(dt, _lunghezza_px(pts))
	if md == "prima":
		_alza_prima()
		return
	if md == "draw":
		drawing = false
		if pts.size() >= 2 and _lunghezza_px(pts) > LINEA_MIN_PX:
			var sk := spec()
			sk["forza"] = _forza
			out.kick(sk)
		pts = []
		_pulisci_anteprima()
		vista.clear_path()
		return
	if md == "head":
		if pts.size() >= 2 and _lunghezza_px(pts) > LINEA_MIN_PX and m.headFor(T):
			out.header(head_spec())
		pts = []
		vista.clear_path()
		return
	if md == "dive":
		if dist > TUFFO_MIN_PX:
			do_dive()
		else:
			vista.clear_path()
		return
	if md == "cam":
		end_cam() # nessun ordine al giocatore: né col tocco breve né tenendo premuto
		return
	if md == "dpath":
		var r := runner
		var linea := pts
		runner = null
		pts = []
		vista.clear_path()
		if linea.size() >= 2 and _lunghezza_px(linea) > LINEA_MIN_PX:
			var punti: Array = []
			for q: Dictionary in linea.slice(1):
				punti.append({"x": q.x, "y": q.y})
			out.run(r.i, punti)
			return
		if dist < TOCCO_PX and r != m.ctrl[T]:
			out.sw(r.i) # tocco = passa a comandare quel giocatore
		return
	if md != "move":
		return
	var hint: String = m.hint(T)
	if hint == "attack":
		return # col pallone il portatore si muove da solo (IA): tocco e dito tenuto non lo guidano (Luis 2026-11-22)
	if dist < TOCCO_PX and dt < TOCCO_MS:
		var mate := near_mate(x, y)
		if mate != null:
			# col pallone il tocco su un compagno non fa niente (il passaggio si disegna sempre); senza = lo si comanda
			if hint != "attack" and hint != "restart":
				out.sw(mate.i)
		else:
			var g: Variant = _campo(x, y)
			if g != null:
				out.move(g.x, g.y, false)
		return
	out.stop()


## il punto dello schermo (y in punti) è nella striscia in basso che annulla la linea
func in_annulla(py: float) -> bool:
	return py > dim.y - ANNULLA_PX


static func _lunghezza_px(linea: Array) -> float:
	var tot := 0.0
	for i in range(1, linea.size()):
		tot += Vector2(linea[i].sx - linea[i - 1].sx, linea[i].sy - linea[i - 1].sy).length()
	return tot


# ---------------------------------------------------------------- a ogni fotogramma
## tenendo premuto il giocatore segue il dito; mentre si disegna si aggiorna l'anteprima
func update(now_ms: int) -> void:
	attesa_viva()
	if mode == "prima" and partita != null:
		var bp := partita.ball
		if bp.owner != null and bp.owner == prima_p and partita.ctrl[team] == prima_p:
			mode = "draw" # il pallone è già arrivato: la linea continua come un calcio normale
			prima_p = null
		elif not _volo_nostro():
			cancel()
			return
		else:
			_mostra_prima() # la linea parte sempre dal compagno, anche mentre corre incontro al pallone
	if mode == "move" and dito >= 0 and (now_ms - t0 > TENUTO_MS or moved > TENUTO_PX) and not _portatore_nostro():
		var gv: Variant = _campo(x, y)
		if gv != null:
			var g: Vector2 = gv
			# dito lontano dal giocatore controllato = scatto; vicino = corsa normale
			var c: R.Player = partita.ctrl[team] if partita != null else null
			out.move(g.x, g.y, true, c != null and C.hyp(g.x - c.x, g.y - c.y) > SimMatchScript.SPRINT_DIST)
			move_partito = true
	if mode == "draw":
		var m := partita
		var c: R.Player = m.ctrl[team] if m != null else null
		if m == null or c == null or m.ball.owner != c:
			cancel()
			return
		show_path()
	if mode == "dive" and partita != null and not partita.diveWin(team):
		mode = "move"
	if mode == "head" and partita != null and not partita.headFor(team):
		cancel() # il pallone è arrivato (o è andato via) prima della fine della linea


# ---------------------------------------------------------------- di prima
## il pallone ce l'ha il nostro giocatore controllato, in gioco (si muove da solo)
func _portatore_nostro() -> bool:
	return partita != null and partita.hint(team) == "attack"


## il pallone è un nostro passaggio in volo?
func _volo_nostro() -> bool:
	var b := partita.ball
	return partita.phase == "play" and b.owner == null and b.kick != null and b.kick.team == team and b.kick.type != "shot"


## compagno sotto il dito che può ricevere il nostro passaggio in volo (vicino al volo previsto del pallone)
func _ricevente(px: float, py: float) -> R.Player:
	if not _volo_nostro():
		return null
	var r := near_own(px, py)
	if r == null or r == partita.ball.kick.kicker:
		return null
	var s := partita.ball.physCopy()
	var dt := 1.0 / 30.0
	var best := C.hyp(s.x - r.x, s.y - r.y)
	for i in int(PRIMA_VOLO_SEC / dt):
		C.ballPhys(s, dt, partita.roll)
		best = minf(best, C.hyp(s.x - r.x, s.y - r.y))
	return r if best < PRIMA_VOLO_M else null


func _mostra_prima() -> void:
	if pts.size() < 2 or prima_p == null:
		return
	pts[0].x = prima_p.x
	pts[0].y = prima_p.y
	vista.show_path(_xy(pts), "shot" if pts[-1].get("goal", false) else "pass", float(pts[-1].get("h", 0.0)) if pts[-1].get("goal", false) else 0.0)


## dito alzato dopo aver disegnato dal compagno che riceve: il calcio aspetta il pallone (userQueue)
func _alza_prima() -> void:
	drawing = false
	var r := prima_p
	prima_p = null
	vista.clear_path()
	if r != null and pts.size() >= 2 and _lunghezza_px(pts) > LINEA_MIN_PX:
		pts[0].x = r.x
		pts[0].y = r.y
		var sp := spec_da(r.x, r.y)
		sp["forza"] = _forza
		var punti: Array = []
		for q: Dictionary in pts:
			punti.append({"x": q.x, "y": q.y, "h": q.h})
		attesa = {"p": r, "punti": punti, "tiro": sp.type == "shot"}
		out.queue(r.i, sp)
	pts = []


## calcio di prima ancora in attesa (per l'HUD): {} se è partito o si è annullato
func attesa_viva() -> Dictionary:
	if attesa.is_empty():
		return attesa
	var q: Variant = partita.queued[team] if partita != null else null
	if q == null or q.p != attesa.p:
		attesa = {}
	return attesa


# ---------------------------------------------------------------- piano della porta senza screen_to_goal
## Punto (x, h) del piano verticale della porta y = gy sotto il punto p dello schermo, calcolato solo con
## world_to_screen: un piano visto da una telecamera prospettica arriva sullo schermo con un'omografia, che si ricava
## da 4 punti del piano (i pali e la traversa) e si inverte. null se i punti non sono davanti alla telecamera o se p
## sta oltre l'orizzonte del piano (dietro la telecamera).
static func porta_da_omografia(v, p: Vector2, gy: float) -> Variant:
	var piano := [Vector2(-GW / 2.0, 0.0), Vector2(GW / 2.0, 0.0), Vector2(GW / 2.0, GH), Vector2(-GW / 2.0, GH)]
	var schermo: Array[Vector2] = []
	var centro := Vector2.ZERO
	for q: Vector2 in piano:
		var s: Vector3 = v.world_to_screen(q.x, gy, q.y)
		if s.z < 0.5 or not s.is_finite():
			return null
		schermo.append(Vector2(s.x, s.y))
		centro += Vector2(s.x, s.y) / 4.0
	var hm := omografia(schermo, piano)
	if hm.is_empty():
		return null
	var w := hm[6] * p.x + hm[7] * p.y + 1.0
	var w_rif := hm[6] * centro.x + hm[7] * centro.y + 1.0
	if absf(w) < 1e-9 or signf(w) != signf(w_rif):
		return null
	return Vector2((hm[0] * p.x + hm[1] * p.y + hm[2]) / w, (hm[3] * p.x + hm[4] * p.y + hm[5]) / w)


## omografia da 4 punti src a 4 punti dst: 8 coefficienti [a b c d e f g h] con
## X = (a u + b v + c) / (g u + h v + 1), Y = (d u + e v + f) / (g u + h v + 1). Vuota se i punti sono degeneri.
static func omografia(src: Array[Vector2], dst: Array) -> PackedFloat64Array:
	var A: Array = []
	for k in 4:
		var u := src[k].x
		var vv := src[k].y
		var X: float = dst[k].x
		var Y: float = dst[k].y
		A.append(PackedFloat64Array([u, vv, 1.0, 0.0, 0.0, 0.0, -u * X, -vv * X, X]))
		A.append(PackedFloat64Array([0.0, 0.0, 0.0, u, vv, 1.0, -u * Y, -vv * Y, Y]))
	# eliminazione di Gauss con pivot parziale
	for col in 8:
		var piv := col
		for r in range(col + 1, 8):
			if absf(A[r][col]) > absf(A[piv][col]):
				piv = r
		if absf(A[piv][col]) < 1e-12:
			return PackedFloat64Array()
		var tmp: PackedFloat64Array = A[col]
		A[col] = A[piv]
		A[piv] = tmp
		var riga: PackedFloat64Array = A[col]
		for r in 8:
			if r == col:
				continue
			var altra: PackedFloat64Array = A[r]
			var f: float = altra[col] / riga[col]
			if f == 0.0:
				continue
			for k in range(col, 9):
				altra[k] -= f * riga[k]
			A[r] = altra
	var hm := PackedFloat64Array()
	for r in 8:
		hm.append(A[r][8] / A[r][r])
	return hm


## forza del dito 0..1 (vedi FORZA_V0): lunghezza della linea `px` (punti) disegnata in `ms` millisecondi dal tocco
func forza_dito(ms: int, px: float) -> float:
	var v: float = px / maxf(1.0, dim.y) / maxf(0.05, ms / 1000.0)
	return clampf((v - FORZA_V0) / (FORZA_V1 - FORZA_V0), 0.0, 1.0)
