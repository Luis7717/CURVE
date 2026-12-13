# Replay del gol (solo grafica, fase C). Il motore non cambia: si registrano gli ultimi secondi in un buffer
# circolare (replay_buffer.gd) e dopo il gol si rigiocano sulla vista, ripresi da un'altra visuale (bassa da dietro
# la porta o bassa di lato), al rallentatore, senza linee disegnate (Luis 2026-11-21). Un tocco lo salta.
#
# Sequenza dopo un gol (gioco.gd):
#   1. gol(m)            evento "goal": stato "attesa"; la festa del motore (fase "goal", 3,2 s) va avanti
#   2. trattieni(m, dt)  nei passi del motore: true = non fare il passo. Quando la festa sta per finire (il passo
#                        dopo partirebbe il calcio d'inizio) il motore resta fermo lì: stato "fermo" e `festa_finita()`
#                        diventa true una volta (gioco.gd chiama allora l'esultanza, poi dopo_esultanza → avvia)
#   3. avvia(vista, hud) parte il replay ("in_onda"); fotogramma(m, vista, dt) a ogni fotogramma
#   4. finito (o saltato con salta()) → "spento", segnale `finito`: il motore riparte e fa il calcio d'inizio
#
# Giochetti del dribbling (Luis 2026-12-04, "le skill si devono vedere nei replay"): gioco.gd passa gli eventi
# 'dribble' (con l'esito della regia e il numero del giochetto scelto) e 'dribble_go' a evento(); il buffer li tiene
# col loro tempo e nel replay tornano alla vista (vista.dribbling / dribbling_go) quando il tempo del replay li passa:
# la coreografia riparte uguale sulle posizioni registrate. Se il giochetto è poco prima dei PRIMA s il replay parte
# un po' prima (fino a PRIMA_SKILL s prima del gol) per farlo vedere da capo, e attorno al giochetto va più piano.
extends Node

signal finito

const ReplayBuffer := preload("replay_buffer.gd")
const Coord := preload("res://scripts/coord.gd")
const CronacaVista := preload("cronaca_vista.gd")

const PRIMA := 2.2             # s di gioco prima del gol rigiocati
const DOPO := 0.6              # ... e dopo (il pallone nella rete)
const LENTO := 0.35            # velocità attorno al tiro (rallentatore pieno)
const VELOCE := 0.75           # velocità nel resto dell'azione
const LENTO_PRIMA := 0.35      # s di gioco prima del tiro da cui si rallenta del tutto...
const LENTO_DOPO := 0.5        # ... fino a questi s dopo il tiro
const DURATA_MAX := 5.0        # s veri al massimo (se l'azione è lunga si accelera tutto)
const CAM_K := 3.5             # 1/s: la telecamera del replay insegue il pallone
const FOV := 48.0
const MIN_CAMPIONI := 10       # con meno campioni (gol appena partita la registrazione) niente replay
const PORTA_FIANCO := 5.0      # visuale "porta": m di lato oltre il palo,
const PORTA_DIETRO := 4.0      # ... dietro la linea di fondo,
const PORTA_H := 2.8           # ... e d'altezza
const LATO_FUORI := 4.0        # visuale "lato": m oltre la linea laterale,
const LATO_DIETRO := 7.0       # ... dietro il pallone (verso la propria metà),
const LATO_H := 3.2            # ... e d'altezza
# chi segna (Luis 2026-12-02, "replay del gol di testa non si vede il giocatore"): fino al tiro la telecamera inquadra
# lui, non il pallone (sul cross il pallone arriva dalla fascia e chi colpisce entrava nell'inquadratura stretta dello
# schermo verticale solo per un attimo); dopo il tiro passa al pallone in SEGUE_DOPO s di gioco
const SEGUE_DOPO := 0.5
const TIRATORE_H := 1.2        # m: altezza guardata su chi segna (busto e testa)
const PRIMA_SKILL := 4.5       # s di gioco prima del gol: un giochetto entro tanto si rivede da capo (il replay parte prima)
const SKILL_ANTICIPO := 0.35   # s di gioco prima del giochetto da cui parte allora il replay
const SKILL_LENTO := 0.5       # velocità del replay durante il giochetto ...
const SKILL_DOPO := 0.35       # ... fino a tanti s di gioco dopo lo scatto (o dopo la sua durata)
const DURATA_MAX_SKILL := 7.0  # s veri al massimo se nel replay c'è un giochetto
# colpo di testa (Luis 2026-12-09, "nei replay il giocatore non colpisce la palla di testa"): nel motore il colpo
# parte col pallone fino a ~1 m dalla testa e il salto (kickAnim, KICK_T) comincia proprio al contatto, quindi il
# punto più alto arrivava dopo e il pallone non passava dalla testa. Nel replay il futuro si conosce: il salto parte
# prima, col punto più alto sul contatto, e il pallone viene portato piano sulla fronte (eventi "testa")
const KICK_T := 0.35           # durata di kickAnim nel motore (figura.gd KICK_T)
const TESTA_ANTICIPO := 0.3    # s di gioco: il salto parte tanto prima del contatto (la posa arriva con l'inerzia di figura.gd)
const TESTA_TIRA := 0.25       # s di gioco prima e dopo il contatto in cui il pallone si avvicina alla testa
const TESTA_SU := 0.1          # m: centro del pallone sopra l'osso della testa (la fronte) ...
const TESTA_AVANTI := 0.2      # ... e davanti, verso dove guarda
const PALLA_R := 0.16          # raggio del pallone a schermo (vista.gd BALL_R): h del motore = sotto il pallone
const LATO_VICINO := 17.0      # visuale "lato": fino al tiro la telecamera sta a tanti m di lato da chi segna (non
                               # oltre la linea laterale + LATO_FUORI), così non è una figurina a 35 m

var buffer := ReplayBuffer.new()
var stato := "spento"          # "spento", "attesa" (gol visto), "fermo" (motore fermo prima del calcio d'inizio), "in_onda"
var visuale := "porta"         # "porta" (bassa da dietro la porta) o "lato" (bassa dalla linea laterale)

var _rng := RandomNumberGenerator.new()
var _visuale_forzata := ""     # prove: --replay=porta|lato
var _festa_finita := false
var _t_gol := 0.0
var _t_tiro := NAN
var _tiratore: Object = null   # chi ha segnato (R.Player del motore; nel replay ha le posizioni registrate)
var _t := 0.0                  # tempo di gioco del replay (m.time registrato)
var _t0 := 0.0
var _t1 := 0.0
var _scala := 1.0              # accelera tutto se il replay verrebbe più lungo di DURATA_MAX
var _lato_porta := 1.0         # +1 = porta a y = +HL
var _lato_cam := 1.0           # da che parte del campo (x) sta la telecamera del replay
var _cam_pos := Vector3.ZERO
var _cam_look := Vector3.ZERO
var _cam_pronta := false
var _vista: Node = null
var _hud: Node = null
var _scritta: CanvasLayer = null
var _finestre: Array = []      # Vector2(da, a) in tempo di gioco: giochetti del dribbling, replay più lento
var _t_ev := 0.0               # tempo di gioco fino a cui gli eventi registrati sono già tornati alla vista
var _prova := false            # prove a schermo (--scena=...): una riga per ogni giochetto rigiocato


func _ready() -> void:
	_rng.randomize()
	for arg in OS.get_cmdline_user_args():
		if arg == "--replay=porta" or arg == "--replay=lato":
			_visuale_forzata = arg.substr(9)
		if arg.begins_with("--scena="):
			_prova = true
	_crea_scritta()


func attivo() -> bool:
	return stato == "in_onda"


## evento "goal" del motore: il replay partirà alla fine della festa
func gol(m: Object) -> void:
	_t_gol = m.time
	_lato_porta = signf(buffer.pallone_a(_t_gol).y)
	if _lato_porta == 0.0:
		_lato_porta = 1.0
	stato = "attesa"
	_festa_finita = false


## nei passi del motore (prima di ogni m.step): true = il motore resta fermo (festa finita, esultanza o replay)
func trattieni(m: Object, dt: float) -> bool:
	if stato == "fermo" or stato == "in_onda":
		return true
	if stato == "attesa":
		if m.phase != "goal":       # la festa è finita senza di noi (non dovrebbe succedere): si lascia stare
			stato = "spento"
			return false
		if m.goalT <= dt:
			stato = "fermo"
			_festa_finita = true
			return true
	return false


## true una volta sola, quando il motore si è fermato alla fine della festa del gol
func festa_finita() -> bool:
	if _festa_finita:
		_festa_finita = false
		return true
	return false


## ogni fotogramma dopo i passi del motore (non durante il replay). Dopo il gol si registra solo fino a DOPO s: la
## festa del motore (3,2 s) non deve spingere fuori dal buffer i secondi prima del gol (il giochetto, PRIMA_SKILL)
func registra(m: Object) -> void:
	if stato == "in_onda":
		return
	if (stato == "attesa" or stato == "fermo") and m.time > _t_gol + DOPO + ReplayBuffer.PASSO:
		return
	buffer.registra(m)


## evento della grafica da rigiocare: tipo "dribble" (e = evento del motore, es = DribblingRegia.esito(e), r =
## numero del giochetto scelto dalla vista: tk.r di vista.dribbling), "dribble_go" (e) o "testa" (e.p = chi colpisce)
func evento(m: Object, tipo: String, e: Dictionary, es: Dictionary = {}, r: float = -1.0) -> void:
	if stato == "in_onda" or m == null:
		return
	buffer.segna_evento(m.time, {"tipo": tipo, "e": e, "es": es, "r": r})


## finestre (Vector2(da, a), tempo di gioco) dei dribbling riusciti tra gli eventi: dal giochetto a SKILL_DOPO s dopo
## lo scatto (o dopo la sua durata, se lo scatto non c'è)
static func finestre_skill(eventi: Array) -> Array:
	var out: Array = []
	for ev: Dictionary in eventi:
		if ev.tipo != "dribble" or not bool((ev.e as Dictionary).get("ok", false)):
			continue
		var te: float = ev.t
		var e: Dictionary = ev.e
		var es: Dictionary = ev.es
		var fine := te + maxf(maxf(float(e.get("show", 0.0)), float(es.get("dur", 0.0))), 0.4)
		for ev2: Dictionary in eventi:
			if ev2.tipo == "dribble_go" and float(ev2.t) >= te and (ev2.e as Dictionary).get("p") == e.get("p"):
				fine = float(ev2.t)
				break
		out.append(Vector2(te, fine + SKILL_DOPO))
	return out


## inizio del replay: t0 di sempre, o prima se un dribbling riuscito è poco prima (entro PRIMA_SKILL s dal gol e
## dentro il buffer, che parte da t_min): così il giochetto si vede da capo
static func inizio_con_skill(t0: float, t_gol: float, t_min: float, eventi: Array) -> float:
	var out := t0
	for ev: Dictionary in eventi:
		if ev.tipo != "dribble" or not bool((ev.e as Dictionary).get("ok", false)):
			continue
		var te: float = ev.t
		if te - SKILL_ANTICIPO < out and te >= t_gol - PRIMA_SKILL:
			out = maxf(t_min, te - SKILL_ANTICIPO)
	return out


## parte il replay; false se non c'è abbastanza da rigiocare (allora il motore riparte subito)
func avvia(vista: Node, hud: Node) -> bool:
	_vista = vista
	_hud = hud
	if buffer.quanti() < MIN_CAMPIONI or vista == null or not ("replay" in vista):
		_chiudi()
		return false
	var iv := buffer.intervallo()
	_t0 = maxf(iv.x, _t_gol - PRIMA)
	_t1 = minf(iv.y, _t_gol + DOPO)
	if _t1 - _t0 < 0.5:
		_chiudi()
		return false
	var eventi := buffer.eventi_tra(iv.x - 1.0, _t1)
	_t0 = inizio_con_skill(_t0, _t_gol, iv.x, eventi)
	_finestre = finestre_skill(eventi)
	_t_tiro = buffer.tiro_prima(_t_gol)
	_tiratore = buffer.tiratore_prima(_t_gol)
	var con_skill := false
	for f: Vector2 in _finestre:
		con_skill = con_skill or (f.y > _t0 and f.x < _t1)
	_scala = maxf(1.0, durata_vera(_t0, _t1, _t_tiro, _finestre) / (DURATA_MAX_SKILL if con_skill else DURATA_MAX))
	_t = _t0
	_t_ev = _t0 - 1e-3
	if _prova:
		print("replay: da %.2f s prima del gol, giochetti %d, durata %.2f s veri" % [_t_gol - _t0, _finestre.size(),
			durata_vera(_t0, _t1, _t_tiro, _finestre) / _scala])
	if vista.has_method("azzera_dribbling"):
		vista.azzera_dribbling() # le coreografie le rifanno gli eventi registrati
	visuale = "porta" if _rng.randf() < 0.55 else "lato"
	if _visuale_forzata != "":
		visuale = _visuale_forzata
	var px := buffer.pallone_a(_t0).x
	_lato_cam = (-1.0 if px > 0.0 else 1.0) if visuale == "porta" else (1.0 if px >= 0.0 else -1.0)
	if _scritta != null and is_inside_tree(): # (fuori dall'albero, nei test, niente scritta)
		_disponi_scritta()
	_cam_pronta = false
	stato = "in_onda"
	vista.replay = true
	if vista.has_method("clear_path"):
		vista.clear_path()
	if hud != null and hud.has_method("fade"):
		hud.fade()
	if _scritta != null:
		_scritta.visible = true
	return true


## velocità del replay al tempo di gioco t (rallentatore pieno attorno al tiro; più piano anche durante i giochetti
## del dribbling: finestre = Vector2(da, a) di finestre_skill)
static func velocita(t: float, t_tiro: float, finestre: Array = []) -> float:
	var v := VELOCE
	for f: Vector2 in finestre:
		if t >= f.x and t <= f.y:
			v = SKILL_LENTO
	if is_nan(t_tiro):
		return v
	if t >= t_tiro - LENTO_PRIMA and t <= t_tiro + LENTO_DOPO:
		return LENTO
	return v


## quanto la telecamera guarda chi segna invece del pallone al tempo di gioco t: 1 fino al tiro, poi scende a 0 in
## SEGUE_DOPO s; 0 se il tiro non è nel buffer
static func peso_tiratore(t: float, t_tiro: float) -> float:
	if is_nan(t_tiro):
		return 0.0
	return 1.0 - smoothstep(0.0, SEGUE_DOPO, t - t_tiro)


## quanti secondi veri dura il replay da t0 a t1 (senza l'accelerazione di DURATA_MAX)
static func durata_vera(t0: float, t1: float, t_tiro: float, finestre: Array = []) -> float:
	var s := 0.0
	var t := t0
	var d := 1.0 / 120.0
	while t < t1:
		s += d / velocita(t, t_tiro, finestre)
		t += d
	return s


## un fotogramma del replay: stato registrato sulla partita → vista → stato vero rimesso subito
func fotogramma(m: Object, vista: Node, dt: float) -> void:
	if stato != "in_onda":
		return
	var dt_gioco := dt * velocita(_t, _t_tiro, _finestre) * _scala
	_t = minf(_t1, _t + dt_gioco)
	buffer.applica(m, _t)
	_testa_sul_pallone(m, vista)
	_rigioca_eventi(vista, _t)
	_muovi_telecamera(m, vista, dt)
	vista.update_view(dt_gioco, dt) # col replay acceso la vista non muove la telecamera
	buffer.ripristina(m)
	if _t >= _t1:
		_chiudi()


# colpi di testa vicini al tempo del replay: salto anticipato e pallone portato sulla fronte (stato già messo dal
# buffer; buffer.ripristina rimette i valori veri)
func _testa_sul_pallone(m: Object, vista: Node) -> void:
	if not vista.has_method("testa_di"):
		return
	for ev: Dictionary in buffer.eventi_tra(_t - KICK_T - 0.1, _t + KICK_T):
		if String(ev.tipo) != "testa":
			continue
		var p: Object = (ev.e as Dictionary).get("p")
		if p == null or not (p in m.players):
			continue
		var tc: float = ev.t
		var s0 := tc - TESTA_ANTICIPO
		# kickTesta: prima del contatto il campione registrato non l'ha ancora (lo mette il motore al contatto) e la
		# figura avrebbe preso la clip del calcio, gamba alzata (Luis 2026-12-13); buffer.ripristina lo rimette
		if _t >= s0 and _t < s0 + KICK_T:
			p.kickAnim = KICK_T - (_t - s0)
			p.kickTesta = true
		elif _t >= s0 + KICK_T and _t <= tc + KICK_T:
			p.kickAnim = 0.0 # il salto vero del motore (dal contatto) non riparte
			p.kickTesta = true
		var d := absf(_t - tc)
		if d >= TESTA_TIRA:
			continue
		var h: Vector3 = vista.testa_di(p)
		if not h.is_finite():
			continue
		var f := Vector2(p.fx, p.fy)
		f = f.normalized() if f.length() > 0.01 else Vector2.ZERO
		var bc: Vector3 = buffer.pallone_a(tc)
		var w := 1.0 - smoothstep(0.0, TESTA_TIRA, d)
		var b: Object = m.ball
		b.x += w * (h.x + f.x * TESTA_AVANTI - bc.x)
		b.y += w * (h.y + f.y * TESTA_AVANTI - bc.y)
		b.h += w * (h.z + TESTA_SU - PALLA_R - bc.z)
		if _prova and d < 0.02:
			print("replay: colpo di testa, pallone portato di %.2f m sulla testa" % Vector3(h.x + f.x * TESTA_AVANTI - bc.x,
				h.y + f.y * TESTA_AVANTI - bc.y, h.z + TESTA_SU - PALLA_R - bc.z).length())


# eventi registrati passati dal tempo del replay (fino a t): tornano alla vista come quando sono arrivati (stato della
# partita già messo dal buffer: le coreografie partono dalle posizioni registrate)
func _rigioca_eventi(vista: Node, t: float) -> void:
	for ev: Dictionary in buffer.eventi_tra(_t_ev, t):
		match String(ev.tipo):
			"dribble":
				if vista.has_method("dribbling"):
					var tk: Variant = vista.dribbling(ev.e, ev.es, float(ev.r))
					if _prova:
						print("replay: rigiocato dribble %s (%s) a %.2f s dal gol" % [
							"riuscito" if bool((ev.e as Dictionary).get("ok", false)) else "fallito",
							(tk as Dictionary).get("id", "-") if tk is Dictionary else "-", _t_gol - float(ev.t)])
			"dribble_go":
				if vista.has_method("dribbling_go"):
					vista.dribbling_go(ev.e)
					if _prova:
						print("replay: rigiocato dribble_go a %.2f s dal gol" % (_t_gol - float(ev.t)))
	_t_ev = t


## un tocco: salta il replay
func salta() -> void:
	if stato == "in_onda":
		_chiudi()


func _chiudi() -> void:
	var era := stato
	stato = "spento"
	_festa_finita = false
	if _scritta != null:
		_scritta.visible = false
	if _vista != null and is_instance_valid(_vista):
		if "replay" in _vista:
			_vista.replay = false
		if era == "in_onda" and _vista.has_method("azzera_dribbling"):
			_vista.azzera_dribbling() # niente giochetti del replay sul calcio d'inizio
		if _vista.has_method("clear_path"):
			_vista.clear_path()
	if era == "in_onda" and _hud != null and is_instance_valid(_hud) and _hud.has_method("fade"):
		_hud.fade()
	finito.emit()


# telecamera del replay: bassa dietro la porta del gol, o bassa dalla linea laterale; guarda il pallone
func _muovi_telecamera(m: Object, vista: Node, dt: float) -> void:
	var cam: Camera3D = vista.get("cam")
	if cam == null:
		return
	var flip: float = vista.get("flip") if vista.get("flip") != null else 1.0
	var b: Object = m.ball
	var bx: float = b.x
	var by: float = b.y
	var bh: float = b.h
	var w := peso_tiratore(_t, _t_tiro) if _tiratore != null and m.players.has(_tiratore) else 0.0
	if w > 0.0: # chi segna al posto del pallone (le sue posizioni sono quelle registrate: buffer.applica)
		bx = lerpf(bx, _tiratore.x, w)
		by = lerpf(by, _tiratore.y, w)
		bh = lerpf(bh, TIRATORE_H, w)
	var gy := _lato_porta * Coord.HL
	var pos: Vector3
	var look: Vector3
	if visuale == "porta":
		# (bx, by, bh = pallone, o chi segna fino al tiro)
		# dietro la linea di fondo, di fianco al palo (la rete non copre), bassa: si vede arrivare l'azione e il
		# pallone entrare. Il lato è quello opposto al pallone, così il tiro viene verso la telecamera di sbieco
		pos = Vector3(_lato_cam * (Coord.GW / 2.0 + PORTA_FIANCO), PORTA_H, gy + _lato_porta * PORTA_DIETRO)
		look = Vector3(bx * 0.7, 0.6 + bh * 0.5, lerpf(by, gy, 0.2))
	else:
		# dalla linea laterale più vicina al pallone, bassa, un po' dietro l'azione
		var x_linea := _lato_cam * (Coord.HW + LATO_FUORI)
		var x_vicino := clampf(bx + _lato_cam * LATO_VICINO, -absf(x_linea), absf(x_linea))
		pos = Vector3(lerpf(x_linea, x_vicino, w), LATO_H, by - _lato_porta * LATO_DIETRO)
		look = Vector3(bx * 0.6, 0.6 + bh * 0.5, lerpf(by, gy, 0.25))
	if not _cam_pronta:
		_cam_pos = pos
		_cam_look = look
		_cam_pronta = true
	else:
		var k := minf(1.0, dt * CAM_K)
		_cam_pos = _cam_pos.lerp(pos, k)
		_cam_look = _cam_look.lerp(look, minf(1.0, k * 1.6))
	cam.look_at_from_position(_mondo(_cam_pos, flip), _mondo(_cam_look, flip), Vector3.UP)
	cam.fov = FOV


# (x, altezza, y) del gioco → posizione nel mondo di Godot (con la vista girata se si gioca con la squadra 1)
static func _mondo(v: Vector3, flip: float) -> Vector3:
	return Vector3(flip * v.x, v.y, -flip * v.z)


# scritta "REPLAY" in alto e "Tocca per saltare" in basso (sopra la vista, sotto i menu dell'HUD)
func _crea_scritta() -> void:
	_scritta = CanvasLayer.new()
	_scritta.layer = 4
	_scritta.visible = false
	add_child(_scritta)
	_scritta.add_child(_etichetta("● REPLAY", 22, Color("#ffe14a")))
	_scritta.add_child(_etichetta("Tocca per saltare", 15, Color(1, 1, 1, 0.85)))


# "REPLAY" sotto il punteggio (dove sta la scritta della visuale, spenta nel replay), sopra la cronaca;
# "Tocca per saltare" in fondo all'area sicura
func _disponi_scritta() -> void:
	var s := CronacaVista.area_sicura(get_viewport())
	var su: Label = _scritta.get_child(0)
	var giu: Label = _scritta.get_child(1)
	for l: Label in [su, giu]:
		l.size = Vector2(s.size.x, l.get_minimum_size().y)
	su.position = Vector2(s.position.x, s.position.y + 52.0)
	giu.position = Vector2(s.position.x, s.end.y - 16.0 - giu.size.y)


static func _etichetta(testo: String, dim: int, colore: Color) -> Label:
	var l := Label.new()
	l.text = testo
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", dim)
	l.add_theme_color_override("font_color", colore)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.7))
	l.add_theme_constant_override("outline_size", 8)
	return l
