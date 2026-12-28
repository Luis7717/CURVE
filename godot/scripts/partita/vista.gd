# Vista della partita (porting di View in src/render.js, con i pezzi di src/props.js e src/players3d.js):
# tutto quello che si vede durante una partita. Legge lo stato del motore (SimMatch), non lo cambia mai.
#
# Contratto con chi la usa (il ciclo di gioco e i gesti stanno altrove):
#   setup(m, me)                       22 giocatori con le divise, pallone, telecamera sul pallone
#   update_view(dt_game, dt_real)      dopo il passo del motore: animazioni col tempo di gioco, telecamera col tempo vero
#   world_to_screen(x, y, h)           → Vector3(x_px, y_px, 1 se davanti alla telecamera / 0 se dietro)
#   screen_to_field(p)                 → punto del campo (x, y) sotto il dito; Vector2(INF, INF) se punta il cielo
#   screen_to_goal(p, gy)              → Vector3(x, h, 1 se valido / 0 se no) sul piano della porta a y = gy
#   set_zoom(z)                        zoom voluto dal gioco (come setZoom di render.js; senza, lo calcola la vista)
#   show_path(points, kind[, end_h, recv]) / clear_path()   linea disegnata ("run", "pass", "shot", "def")
#   show_preview(points, offside_y)    puntini del volo vero (m.predictKick) e linea del fuorigioco (facoltativa:
#                                      nel gioco l'anteprima la disegna l'interfaccia in 2D)
#   trick(p[, r, side, dur])           parte un giochetto del dribbling per p (solo grafica); ritorna {id, name, dur}
#   dribbling(e, es[, r])              esito di un dribbling (evento 'dribble' del motore, es = dribbling_regia.esito):
#                                      coreografie di portatore e difensore (mosse/coreo_dribbling.gd); ritorna il
#                                      giochetto {id, name, dur, r} (vuoto se fallito); r ripassato = stesso giochetto
#   azzera_dribbling()                 via giochetti e coreografie in corso (inizio e fine del replay del gol)
#   dribbling_go(e)                    scatto del portatore dopo il giochetto (evento 'dribble_go')
#   reazione(p, tipo, lato, dur)       solo la reazione di uno: "affondo" (difensore che interviene a vuoto),
#                                      "contrasto" (difensore che prende il pallone), "inciampo" (portatore fermato)
#   dribbling_cam                      {p, o, yaw} della regia del dribbling (dribbling_regia.gd) o {}: visuale girata
#   dispose()                          via tutto (la partita la chiude chi l'ha creata); va bene anche da _exit_tree
#   tifo(tipo, squadra)                reazione del pubblico: "gol", "occasione", "parata", "palo", "fischio"
#   set_rallenty(k)                    quanto è forte il rallenty (0..1) per la profondità di campo; −1 = la vista lo
#                                      ricava da sola da dt_game / dt_real (predefinito)
#   set_taglio(i)                      taglio dell'erba dello stadio (scripts/tagli_campo.gd)
#   replay                             true durante il replay del gol (replay.gd muove la telecamera)
#   set_qualita(l) / qualita_auto     livello grafico 0..3 (qualita.gd); con qualita_auto scende da solo sotto 58 fps
#   user_yaw, cam_drag, drawing        scritti da chi gestisce il dito (src/input.js), letti qui; il ritorno dolce
#                                      di user_yaw a 0 (relaxYaw) lo fa la vista in update_view
#
# Coordinate: il gioco ha x larghezza, y lunghezza, h altezza. In Godot X = s·x, Y = h, Z = −s·y con s = −1 se la
# squadra umana è la 1: così chi gioca attacca sempre "in su" sullo schermo, come nel web (View.flip).
class_name PartitaVista
extends Node3D

const Coord := preload("res://scripts/coord.gd")
const Figura := preload("figura.gd")
const Fisico := preload("res://scripts/carriera/fisico.gd")
const PALLA_HD := "res://assets/textures/pallone.png"
const Asp := preload("res://scripts/carriera/aspetto.gd") # porting di src/looks.js (classe Aspetto)
const Schiene := preload("schiene.gd")
const Giocatore := preload("res://scripts/giocatore.gd")
const TV := preload("texture_vista.gd")
const CU := preload("camuser.gd")
const Giochetti := preload("mosse/giochetti.gd")
const Coreo := preload("mosse/coreo.gd")
const CoreoDrib := preload("mosse/coreo_dribbling.gd")
const Effetti := preload("effetti.gd")
const Qualita := preload("qualita.gd")
const Raccattapalle := preload("raccattapalle_vista.gd")

const BALL_R := Figura.PALLA_R  # raggio del pallone a schermo (0,16: un po' più del vero, per leggerlo da lontano)
const BALL_SH_SIZE := BALL_R * 2.85     # lato del disegno dell'ombra del pallone (0,6 m col raggio vecchio di 0,21)
const PASS_RECV := 5.0         # linea "pass": compagno entro questa distanza dalla fine = riceve (anello verde)
const RING_K := 1.9            # anello del controllato: scala, pulsa di ±0,12 a 6 rad/s
const MARKER_H := 2.75         # segnalino sopra il controllato (m)
const MARKER_PX := 0.55 / 64.0 # grandezza del segnalino (m per pixel della texture) ...
const STELLA_K := 1.1          # ... la stellina del campione (Luis: "un po' più piccolina" di 1,35)
const SHADOW_SIZE := 1.15      # ombra morbida sotto i giocatori (m)
const SHADOW_FARI := 3.6       # di notte: lato del disegno con le quattro scie dei fari (texture_vista.ombra_fari) (m)
const NET_FAR := 0.78          # trasparenza della rete: porta avversaria / propria porta (guardata attraverso)
const NET_NEAR := 0.22
const RETE_FONDO := 2.0        # profondità della rete a terra e alla traversa (come scripts/campo.gd)
const RETE_ALTO := 1.0
const NET_MAX := 0.45          # il telo si gonfia al massimo così (m); il pallone a schermo non va oltre
const RISOLUZIONE_3D_LARGO := 780.0   # sul telefono il 3D si disegna largo al massimo così (px), poi FSR
const GOL_SCHERMO := 5.0       # s di "GOOOL!" sul maxischermo
const GOL_DOPPIO := 4.0        # due avvisi di gol entro questo tempo sono lo stesso gol
const SCIA_V := 17.0           # m/s: oltre questa velocità (o su un tiro) il pallone lascia la scia
const DOF_VICINO := 16.0       # telecamera più vicina di così al pallone (m): primo piano, sfocatura in crescita...
const DOF_PRIMO := 9.0         # ... piena da qui
const DOF_OLTRE := 16.0        # nel rallenty è a fuoco fino a questa distanza oltre il pallone (m); nel primo piano 5
const DOF_FORZA := 0.07        # sfocatura massima (dof_blur_amount)
const NOTTE_BUIO_FUORI := 0.55 # di notte l'erba oltre le linee si scurisce così (campo.set_notte)
const COLORE := {"esposizione": 1.04, "bianco": 1.2, "contrasto": 1.12, "saturazione": 1.2}   # colore() di giorno

# divise come nel gioco web (src/career.js kitOf: Rosso e Blu; portieri arancio e verde)
const KIT_CASA := {"shirt": 0xc8102e, "shorts": 0xffffff, "socks": 0xc8102e, "gk": {"shirt": 0xffa41c, "shorts": 0x222222, "socks": 0xffa41c}}
const KIT_OSPITI := {"shirt": 0x1746a2, "shorts": 0xffffff, "socks": 0x1746a2, "gk": {"shirt": 0x2ad17a, "shorts": 0x15803d, "socks": 0x15803d}}

## angolo (rad) della visuale girata col dito: lo scrive chi gestisce il dito, qui torna dolcemente a 0 (relaxYaw)
var maniche_lunghe := false   # d'inverno e con la neve tutti con le maniche lunghe (lo mette gioco.gd prima di setup)
var user_yaw := 0.0
## il dito sta girando la visuale adesso
var cam_drag := false
## il dito sta disegnando una linea (col pallone: visuale larga del rallenty)
var drawing := false
## calcio che il dito sta disegnando dal pallone {p, stile} ({} = nessuno): il portatore carica la gamba (figura_mocap.gd)
var carica := {}
## replay del gol in corso (replay.gd): la telecamera la muove il replay; niente anello, segnalino né linee di corsa
var replay := false
## visuale del dribbling della persona: {p, o, yaw} (dribbling_regia.gd → camera()), {} = nessuna
var dribbling_cam := {}

var m: Object = null           # SimMatch
var me := 0
var flip := 1.0
var t := 0.0

var _figs: Array = []          # Figura per ogni m.players[i]
var _srcs: Array = []          # src del giocatore che la figura rappresenta (cambio = figura nuova)
var _tricks := {}              # indice in m.players → {id, name, dur, t, side}
var _coreo := {}               # indice in m.players → Coreo (coreografia del dribbling in corso)
var _palla_vista := Vector3.ZERO   # pallone mostrato all'ultimo fotogramma (a terra, riferimento delle figure) ...
var _palla_vista_v := Vector3.ZERO # ... e sua velocità
var _palla_vista_h := 0.0     # altezza del pallone mostrato (sotto del pallone da terra)
var _rng := RandomNumberGenerator.new()
var _yaw_owner: Object = null
var _yaw_dopo := 0.0             # secondi veri da quando _yaw_owner ha lasciato il pallone (visuale girata che resta)
var _yaw_dif := false            # visuale girata in difesa o sul calcio d'inizio (camuser.gd hold_yaw)
var _yaw_inizio := false         # calcio d'inizio nostro: visuale al contrario, poi torna dritta (camuser.gd KICKOFF_*)
var _ball: MeshInstance3D
var _ball_sh: MeshInstance3D
var _ball_vecchio: MeshInstance3D   # pallone finito tra il pubblico (m.pallaVecchia), mentre il raccattapalle ne lancia uno nuovo
var _ball_sh_mat: StandardMaterial3D
var _shadows: MultiMeshInstance3D
var _ring: MeshInstance3D
var _marker: Sprite3D
var _tex_segnalino: Texture2D   # triangolo giallo sopra il controllato ...
var _tex_stellina: Texture2D    # ... stellina se il controllato è il campione (Luis 2026-11-24)
var _tex_warn: Texture2D
var _ctx := {"t": 0.0, "phase": "", "flip": 1.0, "yaw": 0.0, "ball": null, "trick": null, "coreo": null, "m": null,
	"carica": {}, "replay": false}   # riusato per tutti
var _mano_i := -1              # [mocap] figura col pallone tra le mani (rimessa)
var _zoom_t := -1.0            # zoom voluto dal gioco (set_zoom); < 0 = lo calcola la telecamera
## il livello grafico scende da solo se gli FPS restano sotto 58 (qualita.gd)
var qualita_auto := true
## livello grafico in uso: 3 alto, 2 medio, 1 basso, 0 minimo
var livello_qualita := Qualita.ALTO
var t_vero := 0.0              # tempo vero dall'inizio (s)
var _qualita := Qualita.new()
var _schiene: Node
var _raccatta: Node3D          # i raccattapalle (raccattapalle_vista.gd), solo se la partita li ha
var _effetti: Node3D
var _attr: CameraAttributesPractical
var _env: Environment
var _dof_on := true
var _dof_k := 0.0
var _rk_auto := 0.0            # rallenty ricavato dai tempi (0..1)
var _rk_forzato := -1.0        # set_rallenty
var _ultimo_calcio: Object = null
var _punti := [0, 0]
var _gol_t := -INF
var _schermo_gol := false

@onready var cam: Camera3D = $Telecamera
@onready var _campo: Node3D = $Campo
@onready var _giocatori: Node3D = $Giocatori
@onready var _nastri: Node3D = $Nastri
@onready var _sole: DirectionalLight3D = $Sole
@onready var _stadio: Node3D = $Stadio
@onready var _ambiente: WorldEnvironment = $Ambiente


func _ready() -> void:
	_rng.randomize()
	_sole.look_at_from_position(Vector3(-0.42, 0.78, -0.46) * 60.0, Vector3.ZERO, Vector3.UP)
	_imposta_risoluzione_3d()
	_tex_warn = TV.avviso()
	_crea_pallone()
	_crea_segni()
	_schiene = Schiene.new()
	_schiene.name = "Schiene"
	add_child(_schiene)
	_raccatta = Raccattapalle.new()
	_raccatta.name = "Raccattapalle"
	add_child(_raccatta)
	_effetti = Effetti.new()
	add_child(_effetti)
	_attr = CameraAttributesPractical.new()
	cam.attributes = _attr
	_ambiente.environment = _ambiente.environment.duplicate() # tutto suo: il meteo (meteo.gd) lo cambia
	_env = _ambiente.environment
	_imposta_bagliore()
	if DisplayServer.get_name() == "headless":
		qualita_auto = false
	_applica_qualita(livello_qualita)


## nuova partita: 22 giocatori con le divise della loro squadra (team.kit se c'è: shirt, shorts, socks e gk,
## colori 0xRRGGBB, "#rrggbb" o Color), telecamera subito sul pallone
func setup(match_: SimMatch, me_: int) -> void:
	_libera_figure()
	m = match_
	me = me_
	flip = -1.0 if me == 1 else 1.0
	_nastri.flip = flip
	_tricks.clear()
	_coreo.clear()
	_yaw_owner = null
	_yaw_dopo = 0.0
	_yaw_dif = false
	_yaw_inizio = false
	user_yaw = 0.0
	_zoom_t = -1.0
	t = 0.0
	for i in m.players.size():
		_figs.append(_figura(m.players[i]))
		_srcs.append(m.players[i].src)
	_prepara_schiene()
	_raccatta.prepara(m, _tex_warn)
	var mm := _shadows.multimesh
	mm.instance_count = m.players.size()
	cam.reset(m.ball.x, m.ball.y)
	_ultimo_calcio = m.ball.kick
	_prepara_stadio()
	clear_path()


## dopo il passo del motore. dt_game = tempo di gioco (rallenty compreso), dt_real = tempo vero (0 in pausa)
func update_view(dt_game: float, dt_real: float) -> void:
	if m == null:
		return
	t += dt_game
	t_vero += dt_real
	var s := flip
	var b: Object = m.ball
	# giochetti in corso
	for k: int in _tricks.keys():
		var tk: Dictionary = _tricks[k]
		tk.t += dt_game
		if tk.t >= tk.dur:
			_tricks.erase(k)
	var mm := _shadows.multimesh
	for i in m.players.size():
		var p: Object = m.players[i]
		if p.src != _srcs[i]:   # cambio: entra un altro giocatore
			_figs[i].queue_free()
			_figs[i] = _figura(p)
			_srcs[i] = p.src
			_prepara_schiene()
			_srcs[i] = p.src
		_posa(i, p, dt_game)
		var on: bool = not p.off
		mm.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE if on else Vector3.ZERO), Vector3(s * p.x, 0.025, -s * p.y)))
	_raccatta.aggiorna(m, s, t, dt_game)
	# pallone (durante un giochetto di chi lo porta, spostato per farlo vedere)
	var bx: float = b.x
	var by: float = b.y
	var bh: float = b.h
	var tk := _trick_of(b.owner)
	if not tk.is_empty():
		var o := Giochetti.ball_offset(tk.id, tk.q)
		var c: Object = b.owner
		bx += c.fx * o.x - c.fy * o.y * tk.side
		by += c.fy * o.x + c.fx * o.y * tk.side
		bh += o.z
	var vb := Vector2.INF   # velocità mostrata del pallone (INF = quella del motore)
	var cp := _pallone_coreo()   # coreografia del dribbling: il pallone lo muovono i tocchi
	if cp.w > 0.0:
		bx = lerpf(bx, s * cp.x, cp.w)
		by = lerpf(by, -s * cp.z, cp.w)
		bh = lerpf(bh, cp.h, cp.w)   # (a terra, o in volo nei pallonetti: sombrero, arcobaleno)
		if cp.w >= 1.0:
			vb = Vector2(s * _palla_vista_v.x, -s * _palla_vista_v.z)
	if m.phase == "goal": # solo il pallone in porta sta dentro la rete; quello uscito ci passa fuori (Luis 2026-12-04)
		var rete := _dentro_la_rete(bx, by, bh)
		by = rete.x
		bh = rete.y
	var pm := _pallone_in_mano(b)   # [mocap] rimessa: il pallone tra le mani del battitore
	if pm.w > 0.0:
		bx = lerpf(bx, s * pm.x, pm.w)
		by = lerpf(by, -s * pm.z, pm.w)
		bh = lerpf(bh, maxf(0.0, pm.y - BALL_R), pm.w)
	var prima := _palla_vista
	_palla_vista = Vector3(s * bx, 0.0, -s * by)
	_palla_vista_h = bh
	if dt_game > 0.0:
		_palla_vista_v = (_palla_vista - prima) / dt_game
	_aggiorna_pallone(b, bx, by, bh, dt_game, vb)
	_aggiorna_pallone_vecchio(dt_game)
	if replay:
		_ring.visible = false
		_marker.visible = false
	else:
		_aggiorna_segni()
	# visuale girata dalla persona: resta finché lo stesso portatore ha il pallone (rallenty, gioco normale, riprese) e
	# mentre si disegna; passato il pallone a un compagno resta ancora CAM_USER_PASS_HOLD s se il possesso è nostro
	# (così si vede il passaggio dopo); poi torna dolcemente dritta (src/camuser.js, camuser.gd hold_yaw)
	# calcio d'inizio nostro: visuale al contrario, dopo il calcio torna dritta piano (camuser.gd KICKOFF_*)
	if not replay and CU.kickoff_mio(m, me):
		_yaw_inizio = true
		if not cam_drag:
			user_yaw += (CU.KICKOFF_YAW - user_yaw) * minf(1.0, CU.KICKOFF_GIRA * maxf(0.0, dt_real))
	elif _yaw_inizio:
		if cam_drag or replay or m.phase != "play":
			_yaw_inizio = false
		else:
			user_yaw = CU.kickoff_ritorno(user_yaw, dt_real)
			_yaw_inizio = user_yaw != 0.0
	if not _yaw_inizio:
		if cam_drag:
			_yaw_owner = b.owner
			_yaw_dif = CU.defense_cam_on(m, me) or CU.kickoff_cam_on(m) # girata in difesa o sul calcio d'inizio
		elif _yaw_dif and CU.possesso(m, me) and not CU.kickoff_cam_on(m):
			_yaw_dif = false # ripreso il pallone: da qui valgono le regole dell'attacco
			_yaw_owner = b.owner
		var same: bool = b.owner == _yaw_owner
		_yaw_dopo = 0.0 if (same or cam_drag) else _yaw_dopo + maxf(0.0, dt_real)
		var hold: bool = CU.hold_yaw(m, me, same, _yaw_dopo, _yaw_dif) or drawing or cam_drag
		user_yaw = CU.relax_yaw(user_yaw, hold, dt_real, CU.ritorno_yaw(m, me, _yaw_dif))
	if not replay:
		cam.aggiorna(m, me, dt_game, dt_real, drawing, cam_drag, user_yaw, _zoom_t, dribbling_cam)
	_nastri.mostra_corse(m.runs[me] if m.runs != null and not replay else [])
	if dt_game > 0.0:
		_aggiorna_reti(b, dt_game)
	_aggiorna_stadio(dt_real)
	_aggiorna_effetti(b, dt_game, dt_real)


const PIANO_CAMERA_M := 0.001 # sotto tanti metri dal piano della telecamera un punto non si proietta


## punto del gioco (x, y, altezza h) → Vector3(x_px, y_px, 1 se davanti alla telecamera / 0 se dietro).
## Il terzo valore NON dice se il punto sta dentro lo schermo (come vis di worldToScreen nel web)
func world_to_screen(x: float, y: float, h: float) -> Vector3:
	var w := Vector3(flip * x, h, -flip * y)
	# punto sul piano della telecamera: unproject_position darebbe errore (divisione per 0); conta come dietro
	if absf((cam.global_transform.affine_inverse() * w).z) < PIANO_CAMERA_M:
		return Vector3(0.0, 0.0, 0.0)
	var p := cam.unproject_position(w)
	return Vector3(p.x, p.y, 0.0 if cam.is_position_behind(w) else 1.0)


## zoom voluto dal gioco (setZoom di render.js): 1 = largo (senza palla, disegnando, ripartenza nostra),
## 0,5 ripartenza, 0,4 col pallone. La telecamera lo insegue col tempo vero
func set_zoom(z: float) -> void:
	_zoom_t = z


## punto dello schermo → punto del campo (x, y) del gioco, con la telecamera vera (anche girata);
## Vector2(INF, INF) se il dito punta sopra l'orizzonte (cielo)
func screen_to_field(p: Vector2) -> Vector2:
	var o := cam.project_ray_origin(p)
	var d := cam.project_ray_normal(p)
	if d.y > -1e-4:
		return Vector2.INF
	var k := -o.y / d.y
	var g := o + d * k
	return Vector2(flip * g.x, -flip * g.z)


## punto dello schermo → punto sul piano della porta a y = gy (coordinate del motore), per tiro e tuffo:
## Vector3(x, altezza, 1 se valido / 0 se il piano è dietro la telecamera o parallelo al raggio)
func screen_to_goal(p: Vector2, gy: float) -> Vector3:
	var o := cam.project_ray_origin(p)
	var d := cam.project_ray_normal(p)
	var zp := -flip * gy
	if absf(d.z) < 1e-6:
		return Vector3.ZERO
	var k := (zp - o.z) / d.z
	if k <= 0.0:
		return Vector3.ZERO
	return Vector3(flip * (o.x + d.x * k), o.y + d.y * k, 1.0)


## linea disegnata dal dito (punti del gioco). kind: "run" strada da correre, "pass" passaggio (anello verde sul
## compagno che riceve: recv, o il compagno entro 5 m dalla fine), "shot" tiro (gialla col mirino all'altezza end_h),
## "def" linea di difesa
func show_path(points: PackedVector2Array, kind: String, end_h: float = 0.0, recv: Variant = null) -> void:
	if kind == "pass" and recv == null and m != null and points.size() >= 2:
		recv = _compagno_vicino(points[points.size() - 1])
	var testa: bool = m != null and m.headWin != null and m.headWin.team == me   # fermatempo di testa: linea viola
	_nastri.mostra_linea(points, kind, end_h, recv if kind == "pass" else null, testa)


func clear_path() -> void:
	_nastri.nascondi_linea()


## puntini del volo vero: points = Array di {x, y, h} (m.predictKick) o di Vector3(x, y, h);
## offside_y = y della linea del fuorigioco, NAN = niente linea
func show_preview(points: Array, offside_y: float = NAN) -> void:
	var pts: Array = []
	for q: Variant in points:
		pts.append(q if q is Vector3 else Vector3(q.x, q.y, q.h))
	_nastri.mostra_anteprima(pts, offside_y)


## dribbling tentato da p: parte un giochetto, più bello se il dribbling di p è alto (solo grafica).
## r = numero casuale 0..1 (−1 = lo sceglie la vista). side = lato scelto dal motore (evento 'dribble': +1 = sinistra
## del portatore, −1 = destra): il giochetto porta il pallone da quel lato (+1 col destro, −1 col sinistro, specchiato)
## e il portatore poi passa di lì; 0 = a caso. dur > 0 = il giochetto dura tanto (s di partita: più veloce o più lento
## del suo tempo naturale; dribbling della persona, sim/duel.gd → dribShowStart). Ritorna {id, name, dur} del giochetto.
func trick(p: Object, r: float = -1.0, side: float = 0.0, dur_voluta: float = -1.0) -> Dictionary:
	if m == null:
		return {}
	if r < 0.0:
		r = _rng.randf()
	var dri: float = p.st.dri if p.st != null else 50.0
	var tk := Giochetti.choose_trick(dri, r)
	var dur := Giochetti.duration(tk.id)
	var sd: float = side if absf(side) == 1.0 else (1.0 if fmod(r * 1000.0, 2.0) < 1.0 else -1.0)
	if dur_voluta > 0.0:
		dur = dur_voluta # q = t / dur va comunque da 0 a 1 su tutto il movimento
	_tricks[m.players.find(p)] = {"id": tk.id, "name": tk.name, "dur": dur, "t": 0.0, "side": sd}
	return {"id": tk.id, "name": tk.name, "dur": dur}


## esito di un dribbling (evento 'dribble' del motore) a schermo: es = dribbling_regia.esito(e) (durata del giochetto
## e reazioni). Dribbling della persona riuscito (show > 0): coreografia del portatore (finta, poi lo scatto con
## dribbling_go) col giochetto scelto qui; dell'IA: giochetto calcolato di sempre (trick). Le reazioni (difensore a
## vuoto, contrasto, inciampo) sono coreografie anche loro. Ritorna il giochetto {id, name, dur, r} ({} se fallito).
## r = numero casuale 0..1 per scegliere il giochetto quando non lo dice il motore (−1 = lo sceglie la vista); il
## risultato lo riporta in "r": il replay del gol (replay.gd) lo ripassa e rivede lo stesso giochetto
func dribbling(e: Dictionary, es: Dictionary, r: float = -1.0) -> Dictionary:
	if m == null:
		return {}
	var p: Object = e.p
	var show := float(e.get("show", 0.0))
	var rr := r if r >= 0.0 else _rng.randf()
	var res := {}
	var id := ""
	if bool(e.ok) and show > 0.0:
		# il giochetto lo ha scelto il motore (sim/skill.gd: ognuno dura il suo tempo); senza, lo sceglie la vista
		id = String(e.get("skill", ""))
		if id == "" or CoreoDrib.FORZA != "":
			id = String(CoreoDrib.scegli(float(p.st.dri), rr).id)
		_tricks.erase(m.players.find(p))
		var c := _avvia_coreo(p, e.get("o"))
		if c != null:
			CoreoDrib.portatore(c, id, float(e.get("side", 1.0)), show)
		res = {"id": id, "name": CoreoDrib.nome(id), "dur": show}
	elif bool(e.ok):
		res = trick(p, rr, float(e.get("side", 0.0)), float(es.get("dur", -1.0)))
	for rz: Array in es.get("reazioni", []):
		reazione(rz[0], rz[1], rz[2], float(rz[3]), show, id, e.p if rz[0] == e.get("o") else e.get("o"))
	if not res.is_empty():
		res["r"] = rr
	return res


## via giochetti e coreografie del dribbling in corso (il replay del gol li rigioca da capo e alla fine li toglie:
## non restano sul calcio d'inizio)
func azzera_dribbling() -> void:
	_tricks.clear()
	_coreo.clear()


## coreografia del dribbling in corso per p ({} se nessuna): {tipo, id, t, peso} (prove e test del replay)
func coreo_di(p: Object) -> Dictionary:
	if m == null:
		return {}
	var c: Coreo = _coreo.get(m.players.find(p))
	if c == null:
		var tk := _trick_of(p)
		return {} if tk.is_empty() else {"tipo": "trick", "id": tk.id, "t": tk.q, "peso": 1.0}
	return {"tipo": c.tipo, "id": String(c.dati.get("id", "")), "t": c.t, "peso": c.peso}


## scatto del portatore dopo il giochetto (evento 'dribble_go'): tocco del pallone dal lato scelto e primi passi;
## il difensore allunga la gamba a vuoto
func dribbling_go(e: Dictionary) -> void:
	if m == null:
		return
	for q: Object in [e.get("p"), e.get("o")]:
		var c: Coreo = _coreo.get(m.players.find(q)) if q != null else null
		if c == null or c.finito:
			continue
		if c.tipo == "affondo":
			CoreoDrib.difensore_go(c)
		elif c.tipo == "giochetto":
			CoreoDrib.portatore_go(c)


## reazione al dribbling di p (solo grafica, mosse/coreo_dribbling.gd): tipo "affondo" | "contrasto" | "inciampo";
## lato = verso cui si butta o dov'è il pallone (+1 = sua sinistra, −1 = destra, 0 = davanti); show = durata del
## giochetto del portatore (0 = nessuno: dribbling dell'IA)
## giochetto del portatore (0 = nessuno: dribbling dell'IA); id = quel giochetto; altro = l'altro giocatore del
## dribbling (i piedi restano fuori dal suo corpo)
func reazione(p: Object, tipo: String, lato: float, _dur: float = 0.0, show: float = 0.0, id: String = "", altro: Object = null) -> void:
	if m == null or p == null:
		return
	var c := _avvia_coreo(p, altro)
	if c == null:
		return
	match tipo:
		"affondo":
			CoreoDrib.difensore_vuoto(c, lato, show, func() -> Vector3: return _palla_vista, id)
		"contrasto":
			CoreoDrib.contrasto(c, lato, m.ball.owner == p)
		_:
			CoreoDrib.inciampo(c)


# coreografia nuova per p (sostituisce quella che aveva), dai piedi e dal pallone come sono adesso
func _avvia_coreo(p: Object, altro: Object = null) -> Coreo:
	var i: int = m.players.find(p)
	if i < 0 or i >= _figs.size() or not is_instance_valid(_figs[i]):
		return null
	var f: Node3D = _figs[i]
	var c := Coreo.new(p, flip, f.scale, f.caviglie_mondo(), _palla_vista, _palla_vista_v)
	if altro != null:   # l'altro del dribbling: dove sta (mondo), per non mettergli i piedi dentro
		var s := flip
		c.ostacolo = func() -> Vector3: return Vector3(s * altro.x, 0.0, -s * altro.y)
	_coreo[i] = c
	return c


# pallone della coreografia che lo muove: {x, z (riferimento delle figure), w (peso)}
func _pallone_coreo() -> Dictionary:
	for k: int in _coreo:
		var c: Coreo = _coreo[k]
		if c.pallone_attivo():
			var q := c.pallone()
			return {"x": q.x, "z": q.z, "h": c.pallone_h(), "w": c.peso_palla()}
	return {"x": 0.0, "z": 0.0, "h": 0.0, "w": 0.0}


## via figure e riferimenti alla partita (la partita la chiude chi l'ha creata, con m.dispose()).
## Funziona anche chiamata da _exit_tree del padre, coi nodi già fuori dall'albero (niente viewport né telecamera)
func dispose() -> void:
	_libera_figure()
	m = null
	_yaw_owner = null
	_tricks.clear()
	_coreo.clear()
	_zoom_t = -1.0
	if is_instance_valid(_nastri) and _nastri.is_node_ready():
		_nastri.nascondi_linea()
		_nastri.mostra_corse([])


## reazione del pubblico a un fatto della partita (solo grafica). tipo: "gol", "occasione" (tiro pericoloso),
## "parata", "palo", "fischio" (fallo o fuorigioco); squadra = indice nel motore (0 / 1) di chi segna, ha l'occasione,
## para, prende il palo o subisce il fischio. Il gol la vista lo vede anche da sola (cambio del punteggio): chiamare
## tifo("gol", ...) in più non raddoppia la festa (folla, maxischermo e coriandoli partono una volta per gol).
func tifo(tipo: String, squadra: int) -> void:
	if m == null:
		return
	if tipo == "gol":
		_festa_gol(squadra)
		return
	_stadio.tifo(tipo, squadra)


# ---------------------------------------------------------------- stadio, pubblico, maxischermo
func _prepara_stadio() -> void:
	var nomi := []
	var colori := []
	for k in 2:
		var team: Dictionary = m.teams[k]
		nomi.append(str(team.get("short", team.get("name", "CASA" if k == 0 else "OSPITI"))))
		colori.append(_colori_tifo(k))
	_stadio.squadre(nomi, colori)
	_punti = [m.score[0], m.score[1]]
	_gol_t = -INF
	_schermo_gol = false
	_stadio.punteggio(_punti[0], _punti[1], false)


# maglia e secondo colore dei tifosi di una squadra (fanColors del web: i calzoncini se si distinguono dalla maglia,
# sennò bianco o nero)
func _colori_tifo(k: int) -> Array:
	var team: Dictionary = m.teams[k]
	var def: Dictionary = KIT_CASA if k == 0 else KIT_OSPITI
	var kit: Dictionary = team.get("kit", def)
	var a := _colore(kit.get("shirt", def.shirt))
	var b := _colore(kit.get("shorts", 0xffffff))
	if absf(a.r - b.r) + absf(a.g - b.g) + absf(a.b - b.b) <= 0.45:
		b = Color("#15171c") if a.get_luminance() > 0.55 else Color("#f4f4f4")
	return [a, b]


func _aggiorna_stadio(dt_real: float) -> void:
	if m.score[0] != _punti[0] or m.score[1] != _punti[1]:
		var chi := 0 if m.score[0] > _punti[0] else 1
		_punti = [m.score[0], m.score[1]]
		_festa_gol(chi)
	if _schermo_gol and t_vero - _gol_t > GOL_SCHERMO:
		_schermo_gol = false
		_stadio.punteggio(_punti[0], _punti[1], false)
	_stadio.aggiorna(dt_real)


# folla, maxischermo e coriandoli per il gol di `squadra`, una volta sola per gol
func _festa_gol(squadra: int) -> void:
	if t_vero - _gol_t < GOL_DOPPIO:
		return
	_gol_t = t_vero
	_stadio.tifo("gol", squadra)
	_schermo_gol = true
	_stadio.punteggio(m.score[0], m.score[1], true)
	_effetti.coriandoli(squadra, _colori_tifo(squadra), flip)


# ---------------------------------------------------------------- giocatori
## figura (Figura) del giocatore p del motore, o null (esultanza del campione: esultanza_regia.gd)
func figura_di(p: Object) -> Node3D:
	var i: int = m.players.find(p) if m != null else -1
	return _figs[i] if i >= 0 and i < _figs.size() and is_instance_valid(_figs[i]) else null


## osso della testa del giocatore p in coordinate del gioco Vector3(x, y, h), o Vector3.INF senza figura
func testa_di(p: Object) -> Vector3:
	var f: Node3D = figura_di(p)
	if f == null or not f.has_method("testa_mondo"):
		return Vector3.INF
	var g: Vector3 = f.testa_mondo()
	return Vector3(flip * g.x, -flip * g.z, g.y)


func _figura(p: Object) -> Node3D:
	var f := Figura.new()
	f.name = "G%d_%d" % [p.team, p.i]
	var fis := Fisico.di(_src_di(p))
	f.scale = Coord.SCALE * Fisico.scala(fis)   # altezza e corporatura (fisico.gd)
	_giocatori.add_child(f)
	f.prepara(_kit_di(p), Fisico.con_massa(_aspetto_di(p), fis), _rng.randf() * 2.0, _tex_warn)   # massa muscolare
	return f


func _libera_figure() -> void:
	if _raccatta != null:
		_raccatta.libera()
	for f: Node3D in _figs:
		if is_instance_valid(f):
			f.queue_free()
	_figs.clear()
	_srcs.clear()


func _posa(i: int, p: Object, dt: float) -> void:
	var f: Node3D = _figs[i]
	if p.off:
		f.visible = false
		return
	f.visible = true
	var s := flip
	var yaw := atan2(s * p.fx, -s * p.fy)
	f.position = Vector3(s * p.x, 0.0, -s * p.y)
	f.gira(yaw, dt, p.x, p.y)   # verso del motore, ma senza scatti (figura.gd gira)
	var tk := _trick_of(p)
	var co: Coreo = _coreo.get(i)
	if co != null:   # coreografia del dribbling: il corpo gira dolce (il verso del motore può scattare)
		co.passo(dt, p, m.ball)
		if co.finito:
			_coreo.erase(i)
			co = null
		else:
			f.gira_fisso(co.yaw, p.x, p.y)
	_ctx.t = t
	_ctx.phase = m.phase
	_ctx.flip = s
	_ctx.yaw = yaw
	_ctx.ball = m.ball
	_ctx.m = m   # [mocap] figura_mocap.gd legge gol, rimesse e portatore
	_ctx.carica = carica   # [mocap] calcio disegnato col dito: carica della gamba
	_ctx.replay = replay
	_ctx.trick = null if tk.is_empty() else tk
	_ctx.coreo = null if co == null else {"fr": co.frame(f.transform, _palla_vista, _palla_vista_h), "w": co.peso}
	f.posa(p, dt, _ctx)


# [mocap] figura che tiene il pallone tra le mani (rimessa laterale, figura_mocap.gd; rilancio del portiere, figura.gd): Vector4(x, y, z, peso) nel
# mondo; continua a guardare la stessa figura dopo il lancio, finché il pallone non è tornato su quello vero
func _pallone_in_mano(b: Object) -> Vector4:
	var rc: Vector4 = _raccatta.pallone_in_mano()   # raccattapalle col pallone in mano o appena lanciato
	if rc.w > 0.0:
		return rc
	if b.owner != null:
		_mano_i = m.players.find(b.owner)
	if _mano_i < 0 or _mano_i >= _figs.size() or not is_instance_valid(_figs[_mano_i]) or _figs[_mano_i].mocap == null:
		return Vector4.ZERO
	var v: Vector4 = _figs[_mano_i].pallone_in_mano()   # rimessa (mocap) o rilancio del portiere dalle mani
	if v.w <= 0.0 and b.owner == null:
		_mano_i = -1
	return v


func _trick_of(p: Object) -> Dictionary:
	if p == null or _tricks.is_empty():
		return {}
	var k: Variant = _tricks.get(m.players.find(p))
	if k == null:
		return {}
	return {"id": k.id, "q": minf(1.0, k.t / k.dur), "side": k.side}


# divisa del giocatore (figFor di src/render.js): kit della squadra o del portiere, stile (team.kit.style, sennò dal
# nome della squadra come kitStyleFromSeed; il portiere ha maniche lunghe, tinta unita e girocollo), numero e cognome
func _kit_di(p: Object) -> Dictionary:
	var team: Dictionary = m.teams[p.team]
	var def: Dictionary = KIT_CASA if p.team == 0 else KIT_OSPITI
	var squadra: Dictionary = team.get("kit", def)
	var k: Dictionary = squadra
	var st := _stile_squadra(p.team)
	if maniche_lunghe and st.sleeves != 1:   # d'inverno (Luis 2026-12-03): anche chi ha le maniche corte o la canotta
		st = st.duplicate()
		st.sleeves = 1
	if p.pos == "P":
		k = squadra.get("gk", def.gk)
		st = st.duplicate()
		st.sleeves = 1
		st.pattern = 0
		st.collar = 0
	var shirt := _colore(k.get("shirt", 0xffffff))
	var shorts := _colore(k.get("shorts", 0xffffff))
	var i: int = m.players.find(p)
	var cel := Schiene.cella(maxi(i, 0))
	var z := (1.0 if i >= 0 else 0.0) + (2.0 if capitano(p) else 0.0)
	return {"maglia": shirt, "calzoncini": shorts, "calzettoni": _colore(k.get("socks", k.get("shirt", 0xffffff))),
		"bordino": _secondo_colore(shirt, shorts),
		"stile": Asp.stile_figura(st),
		"numero": Vector4(cel.x, cel.y, z, st.fit)}


## fascia da capitano (Luis 2026-11-27): il capitano è sempre il campione (Carriera.capitano()), solo nella mia
## squadra; dipinta dallo shader della divisa (numero.z + 2)
func capitano(p: Object) -> bool:
	return p.team == me and p.src is Dictionary and bool(p.src.get("champ", false))


func _stile_squadra(k: int) -> Dictionary:
	var team: Dictionary = m.teams[k]
	var kit: Variant = team.get("kit")
	if kit is Dictionary and kit.has("style"):
		return Asp.normalizeKitStyle(kit["style"])
	return Asp.kitStyleFromSeed(Asp.hash32(str(team.get("name", "squadra %d" % k))))


# secondo colore della divisa (altH di src/athlete3d.js): i calzoncini, o bianco / quasi nero se sono come la maglia
static func _secondo_colore(maglia: Color, calzoncini: Color) -> Color:
	if maglia.is_equal_approx(calzoncini):
		return Color("#1b1b1b") if maglia.get_luminance() > 0.5 else Color.WHITE
	return calzoncini


# aspetto (src/looks.js): il `look` del giocatore se c'è (completato), sennò dal suo id e nome come lookOf del web
func _aspetto_di(p: Object) -> Dictionary:
	return Asp.parametri_figura(Asp.lookOf(_src_di(p)), _stile_squadra(p.team))


# dati del giocatore sorgente (carriera), o id e nome se la partita non li ha
func _src_di(p: Object) -> Dictionary:
	var src: Dictionary = p.src if p.src is Dictionary else {}
	return src if not src.is_empty() else {"id": "%d_%d" % [p.team, p.i], "name": str(p.name), "pos": str(p.pos)}


# cognomi e numeri di chi è in campo (numero: src.num, sennò il posto in squadra + 1, come figFor del web)
func _prepara_schiene() -> void:
	var voci: Array = []
	for i in m.players.size():
		var p: Object = m.players[i]
		var k := _kit_di(p)
		var st: Vector4 = k.stile
		var ink := Schiene.inchiostro(k.maglia, k.bordino, int(st.z))
		var src: Dictionary = p.src if p.src is Dictionary else {}
		voci.append({"num": int(src.get("num", p.i + 1)), "nome": Asp.backName(str(src.get("name", p.name))),
			"fill": ink[0], "line": ink[1]})
	_schiene.prepara(voci, Giocatore._materiale)


static func _colore(v: Variant) -> Color:
	if v is Color:
		return v
	if v is String:
		return Color(v)
	return Color.hex((int(v) << 8) | 0xff)


func _compagno_vicino(e: Vector2) -> Variant:
	var best: Variant = null
	var dmin := PASS_RECV
	for p: Object in m.players:
		if p.team != me or p.off or p == m.ball.owner:
			continue
		var d := Vector2(p.x, p.y).distance_to(e)
		if d < dmin:
			dmin = d
			best = Vector2(p.x, p.y)
	return best


# ---------------------------------------------------------------- pallone, ombre, anello
func _crea_pallone() -> void:
	var sfera := SphereMesh.new()
	sfera.radius = BALL_R
	sfera.height = BALL_R * 2.0
	sfera.radial_segments = 32
	sfera.rings = 16
	var mat := materiale_pallone()
	_ball = MeshInstance3D.new()
	_ball.name = "Pallone"
	_ball.mesh = sfera
	_ball.material_override = mat
	add_child(_ball)
	_ball_vecchio = MeshInstance3D.new()
	_ball_vecchio.name = "PalloneVecchio"
	_ball_vecchio.mesh = sfera
	_ball_vecchio.material_override = mat
	_ball_vecchio.visible = false
	add_child(_ball_vecchio)
	var q := PlaneMesh.new()
	q.size = Vector2(BALL_SH_SIZE, BALL_SH_SIZE)
	_ball_sh_mat = TV.materiale_segno(TV.ombra(64, 0.6), Color.WHITE, 1, false)
	_ball_sh_mat.no_depth_test = false
	_ball_sh = MeshInstance3D.new()
	_ball_sh.name = "OmbraPallone"
	_ball_sh.mesh = q
	_ball_sh.material_override = _ball_sh_mat
	_ball_sh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_ball_sh)


## pallone vecchio (sim/riprese.gd pallaVecchia): finisce il volo tra il pubblico e resta laggiù fino al calcio
func _aggiorna_pallone_vecchio(dt: float) -> void:
	var v: Object = m.get("pallaVecchia")
	_ball_vecchio.visible = v != null
	if v == null:
		return
	var s := flip
	_ball_vecchio.position = Vector3(s * v.x, v.h + BALL_R, -s * v.y)
	var sp := Vector2(v.vx, v.vy).length()
	if sp > 0.2 and dt > 0.0:
		_ball_vecchio.rotate(Vector3(-s * v.vy, 0.0, -s * v.vx).normalized(), sp * dt / BALL_R)
		_ball_vecchio.basis = _ball_vecchio.basis.orthonormalized()
		if not _ball_vecchio.basis.is_finite():
			_ball_vecchio.basis = Basis()


## materiale del pallone: solo la texture HD (tools/genera_texture.gd), sennò quella disegnata al volo. Niente normal
## map né filtro anisotropico (2026-11-21): sull'iPhone il pallone non si vedeva, ed era l'unico oggetto della
## partita con quel materiale; ora è fatto come il pallone dello sfondo del menu (texture e basta).
static func materiale_pallone() -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = load(PALLA_HD) if ResourceLoader.exists(PALLA_HD) else TV.palla()
	mat.roughness = 0.45
	mat.metallic_specular = 0.55
	return mat


func _aggiorna_pallone(b: Object, bx: float, by: float, bh: float, dt: float, vb: Vector2 = Vector2.INF) -> void:
	var s := flip
	_ball.position = Vector3(s * bx, bh + BALL_R, -s * by)
	var v := Vector2(b.vx, b.vy) if vb == Vector2.INF else vb   # vb: velocità mostrata (coreografia del dribbling)
	var sp := v.length()
	if sp > 0.2 and dt > 0.0:   # rotola nel verso giusto (asse = su × velocità)
		_ball.rotate(Vector3(-s * v.y, 0.0, -s * v.x).normalized(), sp * dt / BALL_R)
		_ball.basis = _ball.basis.orthonormalized()
		if not _ball.basis.is_finite(): # mai un pallone sparito per un giro fatto di NaN
			_ball.basis = Basis()
	# ombra: più larga e più chiara quando il pallone è alto
	var hk := minf(bh, 8.0)
	var hs := 0.8 + hk * 0.13
	_ball_sh.position = Vector3(s * bx, 0.03, -s * by)
	_ball_sh.scale = Vector3(hs, 1.0, hs)
	_ball_sh_mat.albedo_color.a = 1.0 / (1.0 + hk * 0.45)


func _crea_segni() -> void:
	# ombre morbide sotto i giocatori (oltre a quelle del sole): un solo disegno per tutti
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	var q := PlaneMesh.new()
	q.size = Vector2(SHADOW_SIZE, SHADOW_SIZE)
	mm.mesh = q
	mm.instance_count = 0
	var sm := TV.materiale_segno(TV.ombra(64, 0.42), Color.WHITE, 0, false)
	sm.no_depth_test = false
	_shadows = MultiMeshInstance3D.new()
	_shadows.name = "OmbreGiocatori"
	_shadows.multimesh = mm
	_shadows.material_override = sm
	_shadows.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_shadows.extra_cull_margin = 16384.0
	add_child(_shadows)
	# anello giallo e segnalino sopra il giocatore controllato
	var r := PlaneMesh.new()
	r.size = Vector2(1.0, 1.0)
	_ring = MeshInstance3D.new()
	_ring.name = "Anello"
	_ring.mesh = r
	_ring.material_override = TV.materiale_segno(TV.anello(TV.GIALLO, 50.0, 9.0), Color.WHITE, 2, false)
	_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_ring.visible = false
	add_child(_ring)
	_marker = Sprite3D.new()
	_marker.name = "Segnalino"
	_tex_segnalino = TV.segnalino()
	_tex_stellina = TV.stellina()
	_marker.texture = _tex_segnalino
	_marker.pixel_size = MARKER_PX
	_marker.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_marker.no_depth_test = true
	_marker.render_priority = 20
	_marker.shaded = false
	_marker.visible = false
	add_child(_marker)


func _aggiorna_segni() -> void:
	var c: Object = m.ctrl[me]
	if c == null or c.off:
		_ring.visible = false
		_marker.visible = false
		return
	var s := flip
	_ring.visible = not m.headFor(me) # nel fermatempo del colpo di testa c'è già il cerchio che si svuota
	_ring.position = Vector3(s * c.x, 0.04, -s * c.y)
	var k := RING_K + sin(t * 6.0) * 0.12
	_ring.scale = Vector3(k, 1.0, k)
	_marker.visible = true
	var tex: Texture2D = _tex_stellina if (c.src is Dictionary and c.src.get("champ", false)) else _tex_segnalino
	if _marker.texture != tex:
		_marker.texture = tex
		_marker.pixel_size = MARKER_PX * (STELLA_K if tex == _tex_stellina else 1.0)
	_marker.position = Vector3(s * c.x, MARKER_H + sin(t * 5.0) * 0.08, -s * c.y)


# ---------------------------------------------------------------- reti
# pallone in porta (il motore, dopo il gol, lo tiene fino a 1,9 m dietro la linea e lo lascia volare in alto, come il
# web): a schermo si ferma nel telo gonfio e sotto il tetto della rete, non lo buca. Ritorna (y, h) da disegnare
func _dentro_la_rete(bx: float, by: float, bh: float) -> Vector2:
	var depth := absf(by) - Coord.HL
	if depth <= 0.0 or absf(bx) > Coord.GW / 2.0 + 0.25 or bh > Coord.GH + 0.8:
		return Vector2(by, bh)
	var h := minf(bh, _tetto_rete(minf(depth, RETE_FONDO)))
	# fin dove il telo è gonfio davanti al pallone adesso (rete a molle), mai oltre NET_MAX
	var molle: RefCounted = _campo.rete_molle(signf(flip * by))
	var gonfio := NET_MAX
	if molle != null:
		gonfio = clampf(molle.gonfiore_in(Vector3(flip * bx, flip * by, h + BALL_R)) + 0.04, 0.0, NET_MAX)
	var d := minf(depth, _fondo_rete(h + BALL_R) + gonfio - BALL_R)
	h = minf(h, _tetto_rete(d))
	return Vector2(signf(by) * (Coord.HL + d), h)


# altezza massima del pallone (da terra al punto più basso) dentro la rete a d m dietro la linea: tetto piano fino a
# RETE_ALTO, poi il fondo inclinato fino a terra a RETE_FONDO (più il telo che si gonfia)
static func _tetto_rete(d: float) -> float:
	var alto := Coord.GH
	if d > RETE_ALTO:
		alto = Coord.GH * clampf((RETE_FONDO + NET_MAX - d) / (RETE_FONDO - RETE_ALTO), 0.0, 1.0)
	return maxf(0.0, alto - BALL_R * 2.0)


# profondità del fondo della rete dietro la linea di porta all'altezza h (m)
static func _fondo_rete(h: float) -> float:
	return RETE_FONDO + (RETE_ALTO - RETE_FONDO) * clampf(h / Coord.GH, 0.0, 1.0)

# Reti a molle (scripts/rete_molle.gd, una per porta): il pallone spinge i nodi che tocca, il telo si gonfia attorno
# a lui e poi ondeggia. Il pallone del motore (anche oltre il telo, dopo il gol) dà quanto spingere; quello a schermo
# resta dentro (_dentro_la_rete). La propria porta è più trasparente (la si guarda attraverso).
func _aggiorna_reti(b: Object, dt: float) -> void:
	var s := flip
	var palla := Vector3(s * b.x, s * b.y, b.h + BALL_R)    # gioco, campo non girato (come scripts/campo.gd)
	var vel := Vector3(b.vx, b.vy, b.vh).length()
	for lato: float in [1.0, -1.0]:
		var mat: ShaderMaterial = _campo.materiale_rete(lato)
		var molle: RefCounted = _campo.rete_molle(lato)
		if mat == null or molle == null:
			continue
		mat.set_shader_parameter("opacita", NET_NEAR if lato < 0.0 else NET_FAR)
		var depth := palla.y * lato - Coord.HL
		var dentro: bool = (m.phase == "goal" or m.phase == "play") and depth > -0.6 and absf(palla.x) < Coord.GW / 2.0 + 0.3 \
			and palla.z < Coord.GH + 0.6
		molle.passo(dt, palla, BALL_R, vel, dentro)


# ---------------------------------------------------------------- effetti, profondità di campo, qualità
## forza del rallenty per la profondità di campo: 0 = niente, 1 = pieno; −1 = la vista lo ricava da sola
## (dt_game / dt_real: sotto 0,6 inizia, a 0,2 è pieno)
func set_rallenty(k: float) -> void:
	_rk_forzato = clampf(k, 0.0, 1.0) if k >= 0.0 else -1.0


## taglio dell'erba dello stadio (indice di scripts/tagli_campo.gd NOMI; solo grafica)
func set_taglio(i: int) -> void:
	_campo.set_taglio(i)


## manto dell'erba dello stadio (indice di scripts/tagli_campo.gd MANTI; solo grafica)
func set_manto(i: int) -> void:
	_campo.set_manto(i)


## notte coi fari (meteo.gd): ombre a stella sotto i giocatori e erba fuori dalle linee più scura
func set_notte(si: bool) -> void:
	var q := _shadows.multimesh.mesh as PlaneMesh
	var lato := SHADOW_FARI if si else SHADOW_SIZE
	q.size = Vector2(lato, lato)
	(_shadows.material_override as StandardMaterial3D).albedo_texture = TV.ombra_fari() if si else TV.ombra(64, 0.42)
	if _campo.has_method("set_notte"):
		_campo.set_notte(NOTTE_BUIO_FUORI if si else 0.0)


## livello grafico a mano (0 minimo .. 3 alto, vedi qualita.gd); la discesa automatica riparte da qui
func set_qualita(l: int) -> void:
	_qualita.imposta(l)
	_applica_qualita(_qualita.livello)


func _process(delta: float) -> void:
	if qualita_auto and m != null and _qualita.aggiorna(delta):
		_applica_qualita(_qualita.livello)
		print("qualità grafica: %s (FPS %.1f)" % [Qualita.NOMI[livello_qualita], _qualita.ultima_media])


func _applica_qualita(l: int) -> void:
	livello_qualita = l
	_dof_on = l >= Qualita.ALTO
	if not _dof_on:
		_attr.dof_blur_far_enabled = false
		_attr.dof_blur_near_enabled = false
		_dof_k = 0.0
	RenderingServer.directional_soft_shadow_filter_set_quality(RenderingServer.SHADOW_QUALITY_SOFT_LOW if l >= Qualita.ALTO else RenderingServer.SHADOW_QUALITY_SOFT_VERY_LOW)
	# (2026-12-28: 0,6 e 0,5, prima 1,6 e 1: con pochi campioni la sfocatura larga dava ombre a puntini su collo e maglia)
	_sole.shadow_blur = 0.6 if l >= Qualita.ALTO else 0.5
	_env.glow_enabled = l >= Qualita.MEDIO
	_stadio.set_pubblico(1.0 if l >= Qualita.MEDIO else (0.5 if l == Qualita.BASSO else 0.0))
	_effetti.set_quantita(1.0 if l >= Qualita.MEDIO else (0.5 if l == Qualita.BASSO else 0.25))
	_effetti.scia_on = l >= Qualita.BASSO
	_effetti.sbuffi_on = l >= Qualita.BASSO
	if _campo.has_method("set_ciuffi_3d"):
		_campo.set_ciuffi_3d(l >= Qualita.ALTO)   # ciuffi in rilievo (i più cari: via al primo calo)


# bagliore leggero: solo le cose più luminose del bianco (led, lampade, maxischermo, riflessi forti)
func _imposta_bagliore() -> void:
	_env.glow_intensity = 0.55
	_env.glow_strength = 0.9
	_env.glow_bloom = 0.0
	_env.glow_hdr_threshold = 1.0
	_env.glow_hdr_scale = 1.6
	_env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SCREEN
	colore(_env, COLORE)


## colori dell'immagine (2026-11-24, "grafica più accattivante"): un po' più di contrasto e di colore, nel passaggio
## del tonemap che c'è già (niente passaggi in più sul telefono). k = {esposizione, bianco, contrasto, saturazione};
## il meteo (meteo.gd) lo richiama con i valori dell'ora
static func colore(env: Environment, k: Dictionary) -> void:
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = float(k.get("esposizione", 1.0))
	env.tonemap_white = float(k.get("bianco", 1.0))
	env.adjustment_enabled = true
	env.adjustment_brightness = 1.0
	env.adjustment_contrast = float(k.get("contrasto", 1.0))
	env.adjustment_saturation = float(k.get("saturazione", 1.0))


func _aggiorna_effetti(b: Object, dt_game: float, dt_real: float) -> void:
	if dt_real > 0.0:
		var r := dt_game / dt_real
		_rk_auto = lerpf(_rk_auto, clampf((0.6 - r) / 0.4, 0.0, 1.0), minf(1.0, dt_real * 5.0))
		_effetti.rallenty(r)
	else:
		_effetti.rallenty(0.0)
	# sbuffo d'erba quando parte un calcio da terra
	if b.kick != null and b.kick != _ultimo_calcio:
		if b.h < 0.6:
			_effetti.sbuffo(_ball.global_position)
	_ultimo_calcio = b.kick
	var v := Vector3(b.vx, b.vy, b.vh).length()
	var tiro: bool = b.owner == null and (b.shot != null or v > SCIA_V) and v > 9.0 and m.phase == "play"
	_effetti.scia(_ball.global_position, tiro, cam.global_position, dt_real)
	_aggiorna_profondita(dt_real)


# profondità di campo: nel rallenty (sfocati solo stadio e campo lontano) e nei primi piani (fuoco sul pallone)
func _aggiorna_profondita(dt_real: float) -> void:
	if not _dof_on:
		return
	var dist := cam.global_position.distance_to(_ball.global_position)
	var k_r := _rk_forzato if _rk_forzato >= 0.0 else _rk_auto
	var k_c := smoothstep(DOF_VICINO, DOF_PRIMO, dist)
	var k := maxf(k_r, k_c)
	_dof_k = lerpf(_dof_k, k, minf(1.0, maxf(dt_real, 1.0 / 60.0) * 4.0))
	var on := _dof_k > 0.02
	_attr.dof_blur_far_enabled = on
	_attr.dof_blur_near_enabled = on and k_c > 0.3
	if not on:
		return
	var oltre := lerpf(DOF_OLTRE, 5.0, k_c)
	_attr.dof_blur_far_distance = dist + oltre
	_attr.dof_blur_far_transition = oltre * 1.5
	_attr.dof_blur_near_distance = dist * 0.45
	_attr.dof_blur_near_transition = dist * 0.3
	_attr.dof_blur_amount = DOF_FORZA * _dof_k


# ---------------------------------------------------------------- risoluzione 3D
# Sull'iPhone lo schermo ha 3 pixel per punto: il 3D si disegna largo al massimo RISOLUZIONE_3D_LARGO px e si
# ingrandisce con FSR (come scripts/prova_campo.gd); l'interfaccia resta nitida.
func _imposta_risoluzione_3d() -> void:
	if not OS.has_feature("mobile"):
		return
	var vp := get_viewport()
	var largo_px := vp.get_visible_rect().size.x * vp.get_final_transform().get_scale().x
	var scala := clampf(RISOLUZIONE_3D_LARGO / maxf(1.0, largo_px), 0.5, 1.0)
	vp.scaling_3d_scale = scala
	vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR if scala < 0.99 else Viewport.SCALING_3D_MODE_BILINEAR
