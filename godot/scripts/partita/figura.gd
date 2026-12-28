# Un giocatore della partita (porting di Players3D/Athlete3D.pose di src/players3d.js e src/athlete3d.js):
# modello athlete.glb con la divisa dello shader, clip fermo/corsa/scatto/salto mescolati come nel web
# (scatto con sprintMix), pose procedurali sopra il clip (calcio, colpo di testa, tuffo, scivolata, a terra,
# esultanza, portiere pronto) e i giochetti del dribbling come movimenti calcolati con la IK (mosse/*).
#
# Nodi (come i gruppi three del web): Figura (posizione, verso, scala 1,25; +Z locale = avanti, +X = sinistra)
#   → Corpo (rotazioni e spostamenti del corpo intero) → Fix (verso, altezza e scala del modello) → modello.
# Le animazioni girano col tempo di gioco (AnimationTree in modo manuale, avanzato da posa()): col rallenty rallentano.
extends Node3D

const Coord := preload("res://scripts/coord.gd")
const Giocatore := preload("res://scripts/giocatore.gd")
const MODELLO_PATH := "res://assets/models/athlete.glb"   # load() quando serve: vedi giocatore.gd
const Mossa := preload("mosse/mossa.gd")
const Giochetti := preload("mosse/giochetti.gd")
const Acrobazia := preload("mosse/acrobazia.gd")
const Corpo := preload("mosse/corpo.gd")
const IK := preload("mosse/ik.gd")
const FiguraMocap := preload("figura_mocap.gd")   # animazioni mocap (esultanze, parate, calci, rimessa, difesa)
const CalcioPosa := preload("mosse/calcio_posa.gd")   # postura dei calci per stile (ritocchi sopra la clip mocap)
const Capelli := preload("capelli.gd")            # capelli: mesh a parte sull'osso della testa (barba dipinta)

const MODEL_H := 1.84          # altezza del modello prima della scala del gioco (come src/athlete3d.js)
const RUN_FULL := 1.6          # m/s: sopra questa velocità il clip di corsa è a peso pieno
# m/s: velocità a cui la corsa gira a velocità 1. Il clip a velocità 1 porta indietro il piede a terra a circa 8 m/s
# del campo (passo lunghissimo: tools/misura_fluidita.gd, "piede a terra rispetto al corpo"); con 4,2 come nel web i
# piedi scivolavano di 3-6 m/s. A 8 non scivolerebbero ma le gambe andrebbero troppo piano (sembra un rallenty):
# 2026-12-03 una via di mezzo, scivolano circa la metà di prima
const RUN_REF := 5.5
const RUN_TS_MIN := 0.5        # velocità della corsa al minimo (prima 0,6) ...
const RUN_TS_MAX := 1.45       # ... e al massimo (prima 1,6)
const SPRINT_REF := 9.0        # m/s: lo stesso per lo scatto (prima 8, velocità tra 0,8 e 1,3)
const SPRINT_TS_MIN := 0.7
const SPRINT_TS_MAX := 1.2
const CORSA_MAGLIA_V := 8.0    # m/s: maglia che ondeggia del tutto (parametro "corsa" dello shader; era SPRINT_REF)
const SPRINT_FROM := 7.6       # sprintMix: senza scatto il clip di scatto arriva solo a velocità altissime...
const SPRINT_FULL := 9.5
const SPRINT_ON_FROM := 5.0    # ... col giocatore che scatta davvero (p.sprint) arriva presto
const SPRINT_ON_FULL := 6.6
const KICK_T := 0.35           # durata di kickAnim nel motore
const HEAD_H := 1.3            # palla sopra questa altezza al momento del colpo = colpo di testa
const HEAD_NEAR := 4.0         # nel replay basta il pallone più vicino di tanto (m): il salto parte prima del contatto
const IDLE_FIX_LEGS := 0.12    # rad: nel clip "fermo" si chiudono un po' le gambe...
const IDLE_FIX_ARMS := 0.02    # ... e le braccia scendono appena verso i fianchi (2026-11-26: prima si aprivano di 0,05; con 0,1
                               # e i gomiti a 0,18 la mano faceva ombra sulla coscia: macchia scura sui calzoncini)
const IDLE_FIX_GOMITI := 0.08  # gomiti un po' piegati in avanti: braccia morbide, non due pali
const IDLE_FIX_TESTA := 0.13   # testa su (nel clip guarda per terra) ...
const IDLE_FIX_COLLO := 0.08   # ... e collo meno proteso in avanti
const IDLE_FIX_SCHIENA := 0.05 # schiena più dritta
const TRICK_BLEND := 0.12      # s: entrata e uscita dal movimento calcolato del giochetto
# raggio del pallone a schermo (m del gioco; vista.gd BALL_R). 2026-11-22: da 0,21 a 0,16 (Luis: "palla leggermente
# troppo grande rispetto ai giocatori", alti 2,3 m a schermo). I giochetti restano misurati col pallone del web (0,21,
# mosse/giochetti.gd MATCH_R: stesse pose del JS), cambia solo quanto è grande quello disegnato
const PALLA_R := 0.16
# portiere "pronto" (gambe piegate, braccia avanti e aperte) a gioco fermo solo se difende su questi calci da fermo
const GK_PRONTO_SU := ["penalty", "corner", "freekick"]
# rilancio dalle mani (ripresa "gk" del motore): il portiere tiene il pallone davanti al petto (metri del modello,
# riferimento del corpo: +X sinistra, +Y su, +Z avanti); polsi ai lati del pallone, gomiti in basso, fuori e indietro
const MANO_PALLA := Vector3(0, 1.16, 0.28)
const MANO_POLSO := Vector3(0.05, -0.03, -0.05)    # polso rispetto al lato del pallone (x verso fuori)
const MANO_GOMITO := Vector3(0.6, -0.6, -0.5)      # verso dei gomiti (x verso fuori)
const MANO_ENTRA := 0.2        # s: il pallone arriva nelle mani
const MANO_ESCE := 0.3         # s: dopo il rilancio torna sul pallone vero
const CHINO_S := 0.18          # s: il battitore si china (raccoglie o appoggia il pallone, sim/riprese.gd) e si rialza
const RETRO_V := 0.3           # m/s: sopra questa velocità, andando all'indietro rispetto allo sguardo, la corsa va al contrario
# portatore di corsa (Luis 2026-11-26: "piegato, con le braccia larghe e ferme"): busto più dritto e braccia che
# vanno a tempo con le gambe (quella opposta alla gamba avanti), sopra il clip di corsa
const PALLA_BUSTO := 0.02      # rad: inclinazione in avanti del corpo (gli altri di corsa: 0,08)
const PALLA_DRITTO := 0.1      # rad: la schiena si raddrizza di tanto
const PALLA_BRACCIA := 0.55    # rad: oscillazione delle braccia avanti e indietro
const PALLA_STRETTE := 0.16    # rad: braccia più vicine al corpo
const PALLA_GOMITO := 0.35     # rad: gomiti un po' più piegati
const AX_X := 0
const AX_Y := 1
const AX_Z := 2
const TRUNK := ["pelvis", "spine_01", "spine_02", "spine_03", "neck_01", "Head"]
const P_SALTO := &"parameters/salto/blend_amount"
const P_MOTO := &"parameters/moto/blend_amount"
const P_CORSA := &"parameters/corsa/blend_amount"
const P_TS_RUN := &"parameters/ts_run/scale"
const P_TS_SPRINT := &"parameters/ts_sprint/scale"
const P_TS_JUMP := &"parameters/ts_jump/scale"
const P_SEEK_SPRINT := &"parameters/sk_sprint/seek_request"
const P_POS_RUN := &"parameters/run/current_position"
const PARAM_EPS := 0.004       # sotto questa differenza un parametro dell'albero non si riscrive
# fluidità (Luis 2026-12-03, "il movimento dei giocatori deve essere più fluido"; misure: tools/misura_fluidita.gd)
const SALTO_S := 0.12          # s di gioco: il clip del salto (colpo di testa, festa) entra o esce in tanto (prima subito)
const MOTO_S := 0.15           # s: da fermo a corsa piena al massimo così in fretta (scivolata, tuffo: prima subito)
const CORSA_S := 0.3           # s: corsa ↔ scatto (prima saltava quando il motore accendeva o spegneva lo scatto)
const FREQ_ACC := 6.0          # cicli/s²: la frequenza dei passi cambia al massimo così (all'indietro: prima subito)
const VEL_TAU := 0.08          # s: velocità del motore lisciata per pesi e velocità delle clip (fermo/corsa non tremola)
const PRONTO_V_ENTRA := 1.1    # m/s: il portiere si mette pronto sotto questa velocità...
const PRONTO_V_ESCE := 1.35    # ... e smette sopra questa (prima 1,2 esatti: a cavallo cambiava posa a ogni passo)
const YAW_W := 24.0            # 1/s: molla del giro del corpo (smorzata critica: un giro secco si fa in ~0,2 s)
const YAW_VMAX := 12.0         # rad/s: il corpo gira al massimo così (mezzo giro in 0,26 s)
const TELETRASPORTO := 1.5     # m del motore in un fotogramma: giocatore messo a posto (o replay): niente molla
const INERZIA_S := 0.18        # s di gioco: una posa calcolata che arriva di colpo si raggiunge in tanto (_inerzia)
const INERZIA_CALCIO := 0.05   # ... ma nel calcio senza carica (figura_mocap.gd secco) il piede deve arrivare sul
                               # pallone subito: il pallone parte adesso (con 0,18 s la gamba arrivava a calcio finito)
const GAMBA_CALCIO_S := 0.034  # ... la gamba che calcia ancora più in fretta (2 fotogrammi: a metà strada nel fotogramma
                               # in cui parte il pallone; in uno solo lo strappo sarebbe quattro volte tanto), mentre il
                               # giro del corpo resta dolce in INERZIA_S (tests/test_fluidita.gd)
const FRUSTA_S := 0.02         # s di gioco: dopo la carica col dito il calcio parte quando il dito si alza; la gamba
                               # carica va sul pallone in questo tempo (a velocità normale poco più di un fotogramma,
                               # nel rallenty 4-5: prima saltava di mezzo metro in un fotogramma)
# ossa che le pose calcolate muovono: quelle che l'inerzia porta dolci dalla posa di prima
# piede d'appoggio del calcio piantato sul campo (Lees 2010: appoggio ~0,45 s prima del contatto nel passo, a terra
# dalla carica del ginocchio all'accompagnamento): la clip ha il bacino fermo, il motore sposta il giocatore, così il
# piede scivolerebbe; da APP_DA a APP_A s di clip dal contatto la caviglia resta dove si è appoggiata (IK della
# gamba), finché la gamba ci arriva (APP_ALLUNGO): oltre, il punto la segue
const APP_DA := -0.12
const APP_A := 0.1
const APP_ENTRA := 0.04
const APP_ALLUNGO := 0.97
const OSSA_INERZIA := ["pelvis", "spine_01", "spine_02", "spine_03", "neck_01", "Head", "clavicle_l", "clavicle_r",
	"upperarm_l", "upperarm_r", "lowerarm_l", "lowerarm_r", "hand_l", "hand_r", "thigh_l", "thigh_r", "calf_l", "calf_r",
	"foot_l", "foot_r"]
# rami di posa() (quale posa calcolata comanda)
enum { R_FERMO, R_CORSA, R_PALLA, R_COREO, R_MOCAP, R_SCIVOLATA, R_A_TERRA, R_TUFFO, R_FESTA, R_GIOCHETTO, R_TESTA,
	R_CALCIO, R_CHINO, R_MANO, R_PRONTO, R_ESULTANZA, R_ACRO }
const CLIP_LISCE := ["idle", "run", "sprint", "jump"]   # clip con l'interpolazione cubica (clip_lisce)

# risorse e misure condivise (costruite una volta)
static var _pronto := false
static var _albero: AnimationNodeBlendTree
static var _fix_yaw := 0.0
static var _fix_scale := 1.0
static var _fix_y := 0.0
static var _fix_q := Quaternion.IDENTITY
static var _rest_q := {}       # osso → orientamento in posa di legame nel riferimento del corpo
static var _limbs := {}        # "leg_l"... → {up, mid, end, dU, dL, h}
static var _len_run := 0.933   # s: durata delle clip di corsa e di scatto (dal modello)
static var _len_sprint := 0.667
static var _fase_run := 0.0    # punto del ciclo (0..1) col piede sinistro più basso, nella corsa e nello scatto
static var _fase_sprint := 0.0

var corpo: Node3D
var _fix: Node3D
var _scheletro: Skeleton3D
var _anim: AnimationTree
var _ossa := {}                # nome → indice
var _todo: Array = []          # [osso, asse, angolo] da applicare sopra il clip
var _saved: Array = []         # [osso, tipo (0 rotazione, 1 posizione), valore] per rimettere la posa del clip
var _w_idle := 0.0
var _params := PackedFloat32Array([0.0, 0.0, 0.0, -1.0, -1.0, -1.0])   # ultimi valori scritti (_param)
var _pesi := PackedFloat32Array([-1.0, -1.0, -1.0])   # salto, fermo/corsa, corsa/scatto adesso (_peso; −1 = mai scritti)
var _freq := NAN               # cicli al secondo dei passi di corsa e scatto (_mescola)
var _vel := Vector2.INF        # velocità del motore lisciata (_liscia_vel)
var _gk_pronto := false        # portiere in posa "pronto" (con margine sulla velocità)
var _ramo := -1                # ramo di posa() del fotogramma prima (−1 = nessuno)
var _acro := {}                # tiro acrobatico in corso {tipo, t (s dal contatto)} o {} (_acro_di, mosse/acrobazia.gd)
var _kick_prima := 0.0
var _yaw := 0.0                # verso del corpo a schermo (gira) e sua velocità
var _yaw_v := 0.0
var _gira_pronto := false
var _pos_motore := Vector2.ZERO
var _inerzia_t := -1.0         # s da quando è cambiata la posa (−1 = nessuna inerzia in corso)
var _inerzia_s := INERZIA_S    # durata dell'inerzia in corso (ossa)
var _inerzia_cs := INERZIA_S   # ... del giro e dello spostamento del corpo intero
var _in_presa := false         # posa di prima presa in questo fotogramma
var _in_idx: Array[int] = []   # ossa di OSSA_INERZIA
var _in_q: Array = []          # per osso: rotazione di prima, poi differenza (Quaternion)
var _in_pel := Vector3.ZERO    # bacino: posizione di prima, poi differenza
var _in_corpo := Transform3D.IDENTITY
var _in_cq := Quaternion.IDENTITY   # corpo intero: differenza di rotazione e di posizione
var _in_cp := Vector3.ZERO
var _in_gamba := ""            # "l"/"r": gamba fuori dall'inerzia (calcio senza carica), "" = nessuna
var _in_solo := ""             # "l"/"r": inerzia solo su questa gamba (frusta dopo la carica), "" = tutto il corpo
var _mc_prima := ""            # tipo della clip mocap nel fotogramma prima (carica → calcio = frusta)
var _in_nomi: Array[String] = []   # nomi delle ossa di _in_idx
var _app_mondo := Vector3.INF # piede d'appoggio del calcio: dove è piantato (riferimento della figura nel padre)
var _gcache := {}              # osso → posa globale calcolata in questo fotogramma (vedi _glob)
var _avviso: Sprite3D
var _mesh: MeshInstance3D
var _capelli: MeshInstance3D   # capelli (Capelli.mesh_per), sotto l'osso della testa
var _stile_kit := Vector4.ZERO   # maniche, colletto, motivo, calzettoni (stile di divisa.gdshader)
var _larga := 0.0
var _stile2 := Vector4(2, 0, 0, 0)   # taglio, barba, sopracciglia, calzoncini (come stile2 di divisa.gdshader)
var _corsa := 0.0              # ultimo valore di "corsa" dato allo shader (la maglia ondeggia)
## clip mocap di questa figura (figura_mocap.gd); null solo prima di prepara()
var mocap: FiguraMocap
## pallone tra le mani del portiere nel rilancio dalle mani (0..1, entra ed esce dolce)
var mano_gk := 0.0
## battitore chinato sul pallone nella scena della ripresa (0..1)
var chino := 0.0
## esultanza del campione in corso: null, oppure {fr, corsa, vel, corpo, braccia} di mosse/esultanza.gd posa() più
## w (peso 0..1, entrata e uscita). La mette chi la guida (esultanza_regia.gd in partita, l'anteprima nell'editor)
## prima di posa(): finché c'è, comanda lei (niente clip mocap né pose del motore)
var esultanza: Variant = null


## a fine programma (Uscita.libera_cache_grafiche): lascia l'albero delle animazioni condiviso; la prossima figura
## (se il programma va avanti) rifà le risorse condivise
static func libera_condivisi() -> void:
	_albero = null
	_pronto = false


## kit: maglia, calzoncini, calzettoni, bordino (Color) e se c'è stile, numero (Vector4); aspetto: pelle, capelli
## (Color) e se ci sono iride, scarpe (Color), stile2 (Vector4): parametri di shaders/divisa.gdshader
func prepara(kit: Dictionary, aspetto: Dictionary, sfasa: float, tex_avviso: Texture2D) -> void:
	corpo = Node3D.new()
	corpo.name = "Corpo"
	add_child(corpo)
	_fix = Node3D.new()
	_fix.name = "Fix"
	corpo.add_child(_fix)
	if Giocatore._scena == null:
		Giocatore._scena = load(MODELLO_PATH) as PackedScene
	var modello := Giocatore._scena.instantiate() as Node3D
	modello.name = "Modello"
	_fix.add_child(modello)
	var mesh := modello.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D
	_scheletro = modello.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	var player := modello.find_children("*", "AnimationPlayer", true, false)[0] as AnimationPlayer
	Giocatore.Proporzioni.applica(_scheletro, mesh.skin)   # prima di tutto: le misure dopo si leggono dalle ossa
	# anche se Giocatore ha già lasciato le sue risorse (partita di prova ricaricata dopo libera_condivisi)
	if not _pronto or Giocatore._mesh_divisa == null:
		_prepara_condivisi(mesh, _scheletro, player)
	# loop su ogni modello: se il modello è stato ricaricato le clip sono nuove (Luis 2026-11-24, "scivolano")
	Giocatore._metti_loop(player)
	if player.has_animation("jump"):
		player.get_animation("jump").loop_mode = Animation.LOOP_LINEAR
	clip_lisce(player)
	mesh.mesh = Giocatore._mesh_divisa
	_stile_kit = kit.get("stile", Vector4.ZERO)
	_larga = (kit.get("numero", Vector4.ZERO) as Vector4).w
	mesh.material_override = Giocatore._materiale
	for k: String in kit:
		mesh.set_instance_shader_parameter(k, kit[k])
	_mesh = mesh
	_capelli = Capelli.attacca(_scheletro, mesh.skin)
	metti_aspetto(aspetto)
	_fix.rotation.y = _fix_yaw
	_fix.scale = Vector3.ONE * _fix_scale
	_fix.position.y = _fix_y
	for i in _scheletro.get_bone_count():
		_ossa[_scheletro.get_bone_name(i)] = i
	_anim = AnimationTree.new()
	_anim.name = "Animazioni"
	modello.add_child(_anim)
	_anim.anim_player = _anim.get_path_to(player)
	_anim.tree_root = _albero
	_anim.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	mocap = FiguraMocap.new(self, player, _anim)   # [mocap] libreria "mocap" nel suo AnimationPlayer
	_anim.active = true
	_anim.set(P_MOTO, 0.0)
	_anim.set(P_SALTO, 0.0)
	_anim.set(P_CORSA, 0.0)
	_anim.advance(sfasa)   # i giocatori non corrono tutti col passo uguale
	_avviso = Sprite3D.new()
	_avviso.texture = tex_avviso
	_avviso.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_avviso.no_depth_test = true
	_avviso.pixel_size = 0.7 / 64.0
	_avviso.position.y = 2.25
	_avviso.render_priority = 20
	_avviso.visible = false
	add_child(_avviso)


## pelle, capelli (Color) e, se ci sono, iride, scarpe, stile2, occhi_forma (Aspetto.parametri_figura): parametri
## dello shader della divisa (barba, sopracciglia, occhi, cute dipinti) e mesh dei capelli del taglio. Si può
## richiamare per cambiare aspetto (anteprima dell'editor: il modellino cambia subito)
func metti_aspetto(aspetto: Dictionary) -> void:
	for k: String in aspetto:
		if k != "punte":   # punte: solo i capelli (sfumati)
			_mesh.set_instance_shader_parameter(k, aspetto[k])
	if aspetto.has("stile2"):
		_stile2 = aspetto.stile2
	Giocatore.vesti(_mesh, _stile_kit, _larga, _stile2.w)
	var m := Capelli.mesh_per(int(_stile2.x + 0.5))
	if _capelli.mesh != m:
		_capelli.mesh = m
	_capelli.visible = m != null
	var ciocche: MeshInstance3D = _capelli.get_node("ciocche")
	ciocche.mesh = Capelli.ciocche_per(int(_stile2.x + 0.5))
	for mi: MeshInstance3D in [_capelli, ciocche]:
		if aspetto.has("capelli"):
			mi.set_instance_shader_parameter(&"colore", aspetto.capelli)
		if aspetto.has("pelle"):
			mi.set_instance_shader_parameter(&"pelle", aspetto.pelle)
		if aspetto.has("punte"):
			mi.set_instance_shader_parameter(&"punte", aspetto.punte)


## clip fermo/corsa/scatto/salto con l'interpolazione cubica (Luis 2026-12-03, "movimento più fluido"): nel modello
## hanno una chiave ogni 1/30 s e l'interpolazione lineare, quindi le ossa vanno a tratti dritti con uno spigolo a ogni
## chiave; a 60 fotogrammi si sente come un tremolio e nel rallenty (8-30%) ogni tratto dura mezzo secondo e si vede.
## Le clip sono le stesse per tutti i modelli caricati dalla stessa scena: si cambiano una volta (meta CLIP_LISCE)
static func clip_lisce(player: AnimationPlayer) -> void:
	for nome: String in CLIP_LISCE:
		if not player.has_animation(nome):
			continue
		var a := player.get_animation(nome)
		if a.has_meta(&"lisce"):
			continue
		a.set_meta(&"lisce", true)
		for t in a.get_track_count():
			var tipo := a.track_get_type(t)
			if (tipo == Animation.TYPE_ROTATION_3D or tipo == Animation.TYPE_POSITION_3D) and not a.track_is_compressed(t):
				a.track_set_interpolation_type(t, Animation.INTERPOLATION_CUBIC)
				a.track_set_interpolation_loop_wrap(t, true)


## peso del clip di scatto (0..1) a velocità v (m/s); sprinting = il motore dice che il giocatore sta scattando
static func sprint_mix(v: float, sprinting: bool) -> float:
	return smoothstep(SPRINT_ON_FROM, SPRINT_ON_FULL, v) if sprinting else smoothstep(SPRINT_FROM, SPRINT_FULL, v)


## Posa a ogni fotogramma (dt = tempo di gioco). p = giocatore del motore; ctx = {t, phase, flip, yaw, ball, trick}
## con trick = null oppure {id, q (0..1), side (±1)}.
func posa(p: Object, dt: float, ctx: Dictionary) -> void:
	_avviso.visible = p.warn
	_liscia_vel(p, dt)
	if esultanza != null:
		_rimetti()
		_ramo = R_ESULTANZA   # l'esultanza entra ed esce dolce da sola (w): niente inerzia
		_inerzia_t = -1.0
		_posa_esultanza(esultanza, dt, ctx)
		return
	var mc := mocap.aggiorna(p, dt, ctx)   # [mocap] peso della clip mocap (0 = nessuna)
	_acro = _acro_di(p, ctx.get("m"))
	if not _acro.is_empty() and mc > 0.0:
		mocap._ferma()   # rovesciata / mezza rovesciata: posa calcolata, niente clip del calcio
	# velocità per le animazioni: quella del motore lisciata (_liscia_vel), così fermo/corsa/scatto non tremolano
	var v := _vel.length()
	var run := clampf((v - 0.25) / RUN_FULL, 0.0, 1.0)
	var corsa := clampf(v / CORSA_MAGLIA_V, 0.0, 1.0)
	if absf(corsa - _corsa) > 0.06:
		_corsa = corsa
		_mesh.set_instance_shader_parameter(&"corsa", corsa)
	var bx := 0.0
	var by := 0.0
	var bz := 0.0
	var px := 0.0
	var py := 0.0
	var pz := 0.0
	var w_idle := 1.0 - run
	var w_run := run
	var w_jump := 0.0
	var st: String = p.state
	var cele: bool = p.cele > 0 and ctx.phase == "goal"
	var b: Object = ctx.ball
	var near_ball: bool = b != null and Vector2(b.x - p.x, b.y - p.y).length() < 2.2
	# colpo di testa: nel replay il salto parte prima del contatto (replay.gd TESTA_ANTICIPO), col pallone un po' più in là
	var near_testa: bool = near_ball or (bool(ctx.get("replay", false)) and b != null and Vector2(b.x - p.x, b.y - p.y).length() < HEAD_NEAR)
	# colpo di testa: segnato dal motore (kickTesta, anche col pallone colpito sotto HEAD_H) o pallone alto vicino
	var header: bool = p.kickAnim > 0.0 and p.pos != "R" and (p.get("kickTesta") == true or near_testa and b.h > HEAD_H)   # R = raccattapalle: lancia
	var trick: Variant = ctx.get("trick")
	var co: Variant = ctx.get("coreo") if st == "play" else null   # {fr, w}: coreografia del dribbling (mosse/coreo.gd)
	var m: Object = ctx.get("m")
	var in_mano := palla_in_mano(p, m)
	mano_gk = move_toward(mano_gk, 1.0 if in_mano else 0.0, dt / (MANO_ENTRA if in_mano else MANO_ESCE)) if dt > 0.0 else (1.0 if in_mano else mano_gk)
	var giu := chinato(p, m)
	chino = move_toward(chino, 1.0 if giu else 0.0, dt / CHINO_S) if dt > 0.0 else (1.0 if giu else chino)
	# portiere pronto con un po' di margine sulla velocità (prima a 1,2 m/s esatti: a cavallo cambiava posa a ogni passo)
	_gk_pronto = portiere_pronto(p, m, String(ctx.phase), b) and v < (PRONTO_V_ESCE if _gk_pronto else PRONTO_V_ENTRA)
	var col_palla: bool = b != null and b.owner == p and st == "play"
	var ramo := _ramo_di(st, p, co != null and not cele, cele, trick != null and st == "play", header, in_mano, run, col_palla)
	# posa nuova arrivata di colpo (un altro ramo qui sotto, o un calcio che riparte): la si raggiunge dolce (_inerzia)
	var calcio_nuovo: bool = p.kickAnim > _kick_prima + 0.05
	_kick_prima = p.kickAnim
	if ramo != _ramo or (ramo == R_CALCIO and calcio_nuovo):
		if _ramo >= 0 and _ramo != R_ESULTANZA and dt > 0.0:
			_inerzia_s = INERZIA_CALCIO if ramo == R_MOCAP and mocap.secco and calcio_nuovo else INERZIA_S
			_inerzia_prendi()   # lo scheletro ha ancora la posa del fotogramma prima
			# calcio senza carica: la gamba che calcia arriva in GAMBA_CALCIO_S, il giro del corpo resta dolce
			_in_gamba = ("l" if mocap.piede() == "sx" else "r") if _inerzia_s == INERZIA_CALCIO else ""
			_inerzia_cs = INERZIA_S
			_in_solo = ""
		else:
			_inerzia_t = -1.0
	elif ramo == R_MOCAP and _mc_prima == "carica" and mocap.tipo == "calcio" and dt > 0.0:
		# frusta: dalla gamba carica al contatto in FRUSTA_S, solo la gamba che calcia (il resto è già lì)
		_inerzia_s = FRUSTA_S
		_inerzia_cs = FRUSTA_S
		_inerzia_prendi()
		_in_gamba = ""
		_in_solo = "l" if mocap.piede() == "sx" else "r"
	_mc_prima = mocap.tipo if ramo == R_MOCAP else ""
	_ramo = ramo
	_rimetti()
	if st == "slide" or st == "down" or (st == "dive" and p.dive != null) or ramo == R_ACRO:
		w_idle = 1.0
		w_run = 0.0
	elif cele or header:
		w_idle = 0.0
		w_run = 0.0
		w_jump = 1.0
	_mescola(w_idle, w_run, w_jump, v, cele, p.sprint, v > RETRO_V and _vel.x * p.fx + _vel.y * p.fy < -0.5 * v, dt)
	_w_idle *= 1.0 - mc   # [mocap] le correzioni del clip "fermo" non vanno sopra la clip mocap
	_anim.advance(dt)
	_gcache.clear()
	var s := Coord.SCALE
	match ramo:
		R_COREO:
			pass   # coreografia del dribbling: tutto il corpo, dopo _applica_rot (la clip mocap della difesa la toglie mocap)
		R_MOCAP:   # [mocap] la clip fa tutto il corpo: niente pose calcolate, solo il giro (e la postura del calcio)
			by = mocap.yaw
			var rc := mocap.ritocchi()
			if not rc.is_empty():
				by += _ritocchi_calcio(rc)
		R_ACRO:   # rovesciata / mezza rovesciata (mosse/acrobazia.gd)
			var ac := Acrobazia.posa(String(_acro.tipo), float(_acro.t), _lato_acro(p, m), float(_acro.get("h", -1.0)))
			bx = ac.bx
			bz = ac.bz
			py = float(ac.py) / s
			pz = float(ac.pz) / s
			for r: Array in ac.rot:
				_rot(String(r[0]), int(r[1]), float(r[2]))
		R_SCIVOLATA:
			bx = -1.2
			py = 0.36 / s
			pz = -0.3
			_rot("thigh_l", AX_X, -0.3); _rot("thigh_r", AX_X, -1.05); _rot("calf_l", AX_X, 0.5)
			_rot("upperarm_l", AX_Z, 0.9); _rot("upperarm_r", AX_Z, -0.9)
		R_A_TERRA:
			bx = -1.42
			py = 0.26 / s
			pz = -0.4
			_rot("thigh_l", AX_X, -0.25); _rot("thigh_r", AX_X, -0.45); _rot("calf_l", AX_X, 0.6); _rot("calf_r", AX_X, 0.25)
			_rot("upperarm_l", AX_Z, 0.7); _rot("upperarm_r", AX_Z, -0.7)
		R_TUFFO:
			var d: Object = p.dive
			var pr := minf(1.0, p.t / 0.35)
			var lx := 1.0 if float(ctx.flip) * d.dirx * cos(float(ctx.yaw)) >= 0.0 else -1.0
			var reach := 1.0 if absf(d.tx - d.x0) > 0.9 else 0.35
			bz = -lx * pr * 1.35 * reach
			py = (maxf(0.25, d.hh - 0.6) * pr * reach + sin(pr * 3.14) * 0.3) / s
			_rot("upperarm_l", AX_Z, 2.7 * pr + 0.2); _rot("upperarm_r", AX_Z, -2.7 * pr - 0.2)
			_rot("thigh_l", AX_Z, 0.2 * pr); _rot("thigh_r", AX_Z, -0.2 * pr)
			_rot("calf_l", AX_X, 0.3); _rot("calf_r", AX_X, 0.4)
		R_FESTA:
			var t: float = ctx.t
			py = absf(sin(t * 7.0 + p.i)) * 0.3
			# braccia a V larghe: dritte in alto sparirebbero dietro la testa
			var w := 0.2 * sin(t * 9.0 + p.i)
			_rot("upperarm_l", AX_Z, 1.05 + w); _rot("upperarm_r", AX_Z, -1.05 - w)
			_rot("lowerarm_l", AX_Z, 0.4); _rot("lowerarm_r", AX_Z, -0.4)
		R_GIOCHETTO:
			pass   # movimento calcolato, dopo _applica_rot
		R_TESTA:
			var q: float = 1.0 - p.kickAnim / KICK_T
			py = sin(q * PI) * 0.35
			_rot("spine_02", AX_X, 0.5 * sin(q * PI * 2.0 - 0.6))
			_rot("upperarm_l", AX_Z, 1.0); _rot("upperarm_r", AX_Z, -1.0)
		R_CALCIO:
			var q: float = 1.0 - p.kickAnim / KICK_T
			_rot("thigh_r", AX_X, 0.5 - 1.9 * sin(q * PI))
			_rot("calf_r", AX_X, 1.1 * (1.0 - q))
			_rot("spine_02", AX_X, -0.18)
			_rot("upperarm_l", AX_Z, 0.8); _rot("upperarm_r", AX_X, -0.7)
		R_CHINO:
			# chinato sul pallone (raccoglie o appoggia): ginocchia piegate, busto e braccia verso il pallone
			var w := chino
			py = -0.3 * w / s
			_rot("spine_01", AX_X, 0.3 * w); _rot("spine_02", AX_X, 0.7 * w)
			_rot("thigh_l", AX_X, -1.1 * w); _rot("thigh_r", AX_X, -1.1 * w)
			_rot("calf_l", AX_X, 1.5 * w); _rot("calf_r", AX_X, 1.5 * w)
			_rot("upperarm_l", AX_X, -0.9 * w); _rot("upperarm_r", AX_X, -0.9 * w)
		R_MANO:
			pass   # braccia col pallone, dopo _applica_rot (_tieni_palla)
		R_PRONTO:
			# portiere pronto: gambe piegate, braccia avanti e aperte
			py = -0.06
			_rot("spine_02", AX_X, 0.25)
			_rot("thigh_l", AX_X, -0.45); _rot("thigh_r", AX_X, -0.45)
			_rot("calf_l", AX_X, 0.75); _rot("calf_r", AX_X, 0.75)
			_rot("upperarm_l", AX_Z, 0.7); _rot("upperarm_r", AX_Z, -0.7)
			_rot("upperarm_l", AX_X, -0.6); _rot("upperarm_r", AX_X, -0.6)
		R_CORSA:
			bx = 0.08 * run
		R_PALLA:
			bx = PALLA_BUSTO * run
			_corsa_col_pallone(run)
	# rotazione del corpo come Euler "XYZ" di three.js (Rx · Ry · Rz)
	corpo.basis = Basis(Vector3.RIGHT, bx) * Basis(Vector3.UP, by) * Basis(Vector3.BACK, bz)
	corpo.position = Vector3(px, py, pz)
	_applica_rot()
	_appoggio_calcio(ramo == R_MOCAP)
	if ramo == R_COREO:
		applica_mossa(co.fr, co.w)
	elif ramo == R_GIOCHETTO and mc <= 0.0:
		_giochetto(trick)
	if mano_gk > 0.0 and mc <= 0.0:
		_tieni_palla(mano_gk)
	_inerzia(dt)


## tiro acrobatico di p: {tipo, t} con t = s dal contatto (dopo: p.acro del motore finché è a terra; prima: il colpo
## previsto dal motore sul volo del pallone, SimMatch.acroPrevisto), {} = nessuno
func _acro_di(p: Object, m: Object) -> Dictionary:
	var a: Variant = p.get("acro")
	if not (a is String):
		return {}   # raccattapalle e figure senza i campi del motore
	if a != "" and p.state == "down":
		var hv: Variant = p.get("acroH")
		return {"tipo": a, "t": float(p.acroT), "h": float(hv) if hv != null else -1.0}
	if m != null and p.state == "play" and m.has_method("acroPrevisto"):
		var pr: Dictionary = m.acroPrevisto(p)
		if not pr.is_empty():
			return {"tipo": pr.tipo, "t": -float(pr.t), "h": float(pr.get("h", -1.0))}
	return {}


## mezza rovesciata: +1 / −1 = da che parte si inclina il corpo (lontano dalla porta, la gamba che calcia verso di lei)
func _lato_acro(p: Object, m: Object) -> float:
	if m == null:
		return 1.0
	var gy: float = (-1.0 if p.team else 1.0) * 50.0
	var cr: float = p.fx * (gy - p.y) - p.fy * (0.0 - p.x)   # > 0: porta alla sinistra di chi guarda (fx, fy)
	return -1.0 if cr > 0.0 else 1.0


# quale posa calcolata comanda adesso (stesso ordine di prima: la prima che vale vince)
func _ramo_di(st: String, p: Object, coreo: bool, cele: bool, trick: bool, header: bool, in_mano: bool, run: float, col_palla: bool) -> int:
	if coreo:
		return R_COREO
	if not _acro.is_empty():
		return R_ACRO
	if mocap.al_posto_delle_pose():
		return R_MOCAP
	if st == "slide":
		return R_SCIVOLATA
	if st == "down":
		return R_A_TERRA
	if st == "dive" and p.dive != null:
		return R_TUFFO
	if cele:
		return R_FESTA
	if trick:
		return R_GIOCHETTO
	if header:
		return R_TESTA
	if p.kickAnim > 0.0:
		return R_CALCIO
	if chino > 0.0:
		return R_CHINO
	if in_mano:
		return R_MANO
	if _gk_pronto:
		return R_PRONTO
	if run > 0.3:
		return R_PALLA if col_palla else R_CORSA
	return R_FERMO


## verso del corpo (rad, come rotation.y) che va verso `yaw` con una molla smorzata (Luis 2026-12-03, "più fluido"):
## il verso del motore può scattare (giro sul posto: il vettore passa vicino a zero e si ribalta in un passo; faceTo
## sui calci da fermo; guardare il pallone o la corsa a cavallo di 0,8 m/s), a schermo il corpo gira al massimo di
## YAW_VMAX e senza strappi. (x, y) = punto del motore: se salta di più di TELETRASPORTO (messo a posto, replay) il
## verso va subito lì. dt = tempo di gioco (0 = fermo: non gira)
func gira(yaw: float, dt: float, x: float, y: float) -> void:
	var dove := Vector2(x, y)
	if not _gira_pronto or dove.distance_to(_pos_motore) > TELETRASPORTO:
		_gira_pronto = true
		_yaw = yaw
		_yaw_v = 0.0
		_vel = Vector2.INF   # anche la velocità lisciata riparte da quella del motore
	elif dt > 0.0:
		# molla smorzata critica, passo esatto (stabile anche con dt grandi)
		var e := exp(-YAW_W * dt)
		var x0 := -wrapf(yaw - _yaw, -PI, PI)   # dove sta rispetto alla meta
		var k := (_yaw_v + YAW_W * x0) * dt
		var v1 := (_yaw_v - YAW_W * k) * e
		var passo := clampf((x0 + k) * e - x0, -YAW_VMAX * dt, YAW_VMAX * dt)
		_yaw = wrapf(_yaw + passo, -PI, PI)
		_yaw_v = clampf(v1, -YAW_VMAX, YAW_VMAX)
	_pos_motore = dove
	rotation = Vector3(0.0, _yaw, 0.0)


## verso deciso da altri (coreografia del dribbling, che gira dolce da sola): la molla riparte da lì
func gira_fisso(yaw: float, x: float, y: float) -> void:
	_gira_pronto = true
	_yaw = wrapf(yaw, -PI, PI)
	_yaw_v = 0.0
	_pos_motore = Vector2(x, y)
	rotation = Vector3(0.0, _yaw, 0.0)


# velocità del motore lisciata (VEL_TAU) per pesi e velocità delle clip; dt 0 (pausa, prove) = quella del motore
func _liscia_vel(p: Object, dt: float) -> void:
	var v := Vector2(p.vx, p.vy)
	if _vel == Vector2.INF or dt <= 0.0:
		_vel = v
	else:
		_vel += (v - _vel) * (1.0 - exp(-dt / VEL_TAU))


# ---------------------------------------------------------------- inerzia: una posa che cambia di colpo
# Quando cambia la posa calcolata (fermo → calcio, corsa → scivolata, portiere pronto, braccia del portatore, clip
# mocap che entra o esce...) le ossa salterebbero da un fotogramma all'altro. Si prende la posa del fotogramma prima
# (_inerzia_prendi, prima di _rimetti), e alla fine della posa nuova la differenza (per osso, nel riferimento del padre,
# più quella del corpo intero) si toglie piano in INERZIA_S: si parte da dov'era e si arriva alla posa nuova senza
# scatti, mentre la posa nuova intanto fa il suo movimento. Costa solo nei INERZIA_S dopo un cambio.
func _inerzia_prendi() -> void:
	if _in_idx.is_empty():
		for n: String in OSSA_INERZIA:
			if _ossa.has(n):
				_in_idx.append(_ossa[n])
				_in_nomi.append(n)
		_in_q.resize(_in_idx.size())
	for k in _in_idx.size():
		_in_q[k] = _scheletro.get_bone_pose_rotation(_in_idx[k])
	_in_pel = _scheletro.get_bone_pose_position(_ossa["pelvis"])
	_in_corpo = corpo.transform
	_in_presa = true


func _inerzia(dt: float) -> void:
	if _in_presa:
		# differenza tra la posa di prima e quella nuova (prima = differenza · nuova)
		_in_presa = false
		for k in _in_idx.size():
			_in_q[k] = (_in_q[k] as Quaternion) * _scheletro.get_bone_pose_rotation(_in_idx[k]).inverse()
			if _in_solo != "" and not (_in_nomi[k] in ["thigh_" + _in_solo, "calf_" + _in_solo, "foot_" + _in_solo]):
				_in_q[k] = Quaternion.IDENTITY
		_in_pel -= _scheletro.get_bone_pose_position(_ossa["pelvis"])
		_in_cq = _in_corpo.basis.get_rotation_quaternion() * corpo.basis.get_rotation_quaternion().inverse()
		_in_cp = _in_corpo.origin - corpo.position
		if _in_solo != "":
			_in_pel = Vector3.ZERO
			_in_cq = Quaternion.IDENTITY
			_in_cp = Vector3.ZERO
		_inerzia_t = 0.0
	if _inerzia_t < 0.0:
		return
	_inerzia_t += dt   # (anche nel fotogramma del cambio: la posa nuova si vede già un poco)
	if _inerzia_t >= maxf(_inerzia_s, _inerzia_cs):
		_inerzia_t = -1.0
		return
	var w := 1.0 - smoothstep(0.0, _inerzia_s, _inerzia_t)
	var wg := 1.0 - smoothstep(0.0, GAMBA_CALCIO_S, _inerzia_t)   # gamba che calcia (calcio senza carica)
	var gamba := ["thigh_" + _in_gamba, "calf_" + _in_gamba, "foot_" + _in_gamba] if _in_gamba != "" else []
	if w > 0.0 or wg > 0.0:
		for k in _in_idx.size():
			var wk := wg if not gamba.is_empty() and _in_nomi[k] in gamba else w
			if wk <= 0.0:
				continue
			var b: int = _in_idx[k]
			var q := _scheletro.get_bone_pose_rotation(b)
			_saved.append([b, 0, q])
			_scheletro.set_bone_pose_rotation(b, Quaternion.IDENTITY.slerp(_in_q[k], wk) * q)
		if w > 0.0:
			var pb: int = _ossa["pelvis"]
			var pp := _scheletro.get_bone_pose_position(pb)
			_saved.append([pb, 1, pp])
			_scheletro.set_bone_pose_position(pb, pp + _in_pel * w)
	var wc := 1.0 - smoothstep(0.0, _inerzia_cs, _inerzia_t)
	corpo.basis = Basis(Quaternion.IDENTITY.slerp(_in_cq, wc)) * corpo.basis
	corpo.position += _in_cp * wc
	_gcache.clear()


## portiere col pallone in mano: rilancio dalle mani (ripresa "gk" del motore) finché non calcia
static func palla_in_mano(p: Object, m: Object) -> bool:
	if p.pos == "R":   # raccattapalle (sim/raccatta.gd): col pallone davanti al petto; sopra la testa lo tiene la clip
		return p.palla and p.stato != "lancia"
	if m == null or m.phase != "restart" or m.restart == null:
		return false
	var r: Object = m.restart
	if r.taker == p and (r.scena == "porta" or (r.scena == "posa" and not r.posato)):
		return true   # scena della ripresa (sim/riprese.gd): porta il pallone al posto
	return r.type == "gk" and r.taker == p and p.kickAnim <= 0.0


## battitore chinato sul pallone nella scena della ripresa: lo raccoglie o lo appoggia (sim/riprese.gd)
static func chinato(p: Object, m: Object) -> bool:
	if p.pos == "R":   # raccattapalle che raccoglie il pallone
		return p.stato == "raccogli"
	if m == null or m.phase != "restart" or m.restart == null or m.restart.taker != p:
		return false
	var r: Object = m.restart
	return r.scena == "raccogli" or (r.scena == "posa" and r.posato)


## portiere in posa "pronto" (gambe piegate, braccia avanti e aperte): solo quando può arrivare un tiro. A gioco fermo
## (rinvio dal fondo, rimesse, calcio d'inizio, gol, intervallo) sta dritto e rilassato come gli altri, tranne quello
## che difende su rigore, angolo o punizione; col pallone tra i piedi mai. Senza partita (m = null) conta solo la fase.
static func portiere_pronto(p: Object, m: Object, fase: String, ball: Object) -> bool:
	if p.pos != "P" or (ball != null and ball.owner == p):
		return false
	if fase == "play":
		return true
	if fase != "restart" or m == null or m.restart == null:
		return false
	return m.restart.team != p.team and GK_PRONTO_SU.has(m.restart.type)


## caviglie adesso (posa dell'ultimo fotogramma) nel riferimento del genitore della figura (come position):
## {l, r: Vector3}. Servono a far partire una coreografia del dribbling dai piedi dove sono (mosse/coreo.gd)
func caviglie_mondo() -> Dictionary:
	_gcache.clear()
	var out := {}
	for s: String in ["l", "r"]:
		out[s] = transform * (corpo.transform * pos_corpo("foot_" + s))
	return out


## osso della testa adesso (posa dell'ultimo fotogramma) nel riferimento del genitore della figura (come position):
## il replay ci porta il pallone nel colpo di testa (replay.gd _testa_sul_pallone)
func testa_mondo() -> Vector3:
	_gcache.clear()
	return transform * (corpo.transform * pos_corpo("Head"))


## pallone tra le mani: Vector4(x, y, z del mondo, peso 0..1), peso 0 = il pallone resta dov'è. Rimessa laterale
## (clip mocap) o rilancio del portiere dalle mani (mano_gk)
func pallone_in_mano() -> Vector4:
	if mano_gk <= 0.0:
		return mocap.pallone_in_mano() if mocap != null else Vector4.ZERO
	_gcache.clear()
	var c := (pos_corpo("hand_l") + pos_corpo("hand_r")) * 0.5 + Vector3(0, -MANO_POLSO.y, -MANO_POLSO.z)
	var w: Transform3D = global_transform if is_inside_tree() else transform
	var g := w * (corpo.transform * c)
	return Vector4(g.x, g.y, g.z, mano_gk)


# polsi ai lati del pallone davanti al petto (IK delle braccia), peso w
func _tieni_palla(w: float) -> void:
	var r := PALLA_R / Coord.SCALE   # raggio del pallone a schermo nelle misure del modello
	for s: String in ["l", "r"]:
		var x := 1.0 if s == "l" else -1.0
		var polso := MANO_PALLA + Vector3(x * (r + MANO_POLSO.x), MANO_POLSO.y, MANO_POLSO.z)
		_arto(_limbs["arm_" + s], polso, Vector3(x * MANO_GOMITO.x, MANO_GOMITO.y, MANO_GOMITO.z), null, w)


# pesi e velocità dei clip (Athlete3D.blend): sopra SPRINT_FROM lo scatto prende il posto della corsa. I pesi vanno
# verso quelli voluti con un limite di velocità (SALTO_S, MOTO_S, CORSA_S): prima saltavano in un fotogramma (scatto
# acceso o spento dal motore, scivolata, colpo di testa). Corsa e scatto hanno sempre la stessa frequenza dei passi
# (_freq, in cicli al secondo, che cambia al massimo di FREQ_ACC al secondo) e la stessa fase (_allinea_scatto): così
# mescolate non fanno due passi diversi insieme (gambe che si incrociano a metà tra corsa e scatto)
func _mescola(w_idle: float, w_run: float, w_jump: float, v: float, cele: bool, sprinting: bool, retro: bool, dt: float) -> void:
	_peso(0, P_SALTO, w_jump, SALTO_S, dt)
	_peso(1, P_MOTO, w_run if w_jump < 1.0 else 0.0, MOTO_S, dt)
	var ws_prima := _pesi[2]
	_peso(2, P_CORSA, sprint_mix(v, sprinting), CORSA_S, dt)
	_w_idle = 0.0 if w_jump > 0.0 else w_idle * (1.0 - _pesi[0])
	var f_corsa := clampf(v / RUN_REF, RUN_TS_MIN, RUN_TS_MAX) / _len_run
	var f_scatto := clampf(v / SPRINT_REF, SPRINT_TS_MIN, SPRINT_TS_MAX) / _len_sprint
	var f := lerpf(f_corsa, f_scatto, _pesi[2]) * (-1.0 if retro else 1.0)   # all'indietro: passi al contrario
	_freq = move_toward(_freq, f, FREQ_ACC * dt) if dt > 0.0 and not is_nan(_freq) else f
	if ws_prima <= 0.0 and _pesi[2] > 0.0:
		_allinea_scatto(dt)
	_param(3, P_TS_RUN, _freq * _len_run)
	_param(4, P_TS_SPRINT, _freq * _len_sprint)
	_param(5, P_TS_JUMP, 1.3 if cele else 1.6)


# peso k dell'albero verso `voluto`, da 0 a 1 in `tempo` s di gioco (dt 0: resta; la prima volta va subito lì)
func _peso(k: int, nome: StringName, voluto: float, tempo: float, dt: float) -> void:
	if _pesi[k] < 0.0:
		_pesi[k] = voluto
	elif dt > 0.0:
		_pesi[k] = move_toward(_pesi[k], voluto, dt / tempo)
	_param(k, nome, _pesi[k])


# lo scatto riparte (peso da 0): la sua clip va nello stesso punto del passo della corsa (stesso piede a terra)
func _allinea_scatto(dt: float) -> void:
	var pos_corsa: float = _anim.get(P_POS_RUN)
	var fase := pos_corsa / _len_run - _fase_run + _fase_sprint + _freq * dt   # (la corsa intanto va avanti di dt)
	_anim.set(P_SEEK_SPRINT, fposmod(fase, 1.0) * _len_sprint)


# parametro dell'albero delle animazioni, scritto solo se cambia davvero (scriverlo costa: 6 × 22 a fotogramma)
func _param(k: int, nome: StringName, val: float) -> void:
	if absf(_params[k] - val) > PARAM_EPS:
		_params[k] = val
		_anim.set(nome, val)


# rotazione di un osso attorno a un asse del corpo (x = di lato, y = su, z = avanti), sopra la posa del clip
func _rot(nome: String, ax: int, ang: float) -> void:
	if ang == 0.0 or not _ossa.has(nome):
		return
	_todo.append([_ossa[nome], ax, ang])


# tutte le correzioni calcolate sulla posa del clip, poi applicate (i figli "seguono" il padre). Senza altre pose,
# nel clip "fermo" gambe e braccia si chiudono un po' (in proporzione al peso del clip).
func _applica_rot() -> void:
	if _todo.is_empty() and _w_idle > 0.05:
		var w := _w_idle
		_rot("thigh_l", AX_Z, -IDLE_FIX_LEGS * w); _rot("thigh_r", AX_Z, IDLE_FIX_LEGS * w)
		_rot("upperarm_l", AX_Z, -IDLE_FIX_ARMS * w); _rot("upperarm_r", AX_Z, IDLE_FIX_ARMS * w)
		_rot("lowerarm_l", AX_X, -IDLE_FIX_GOMITI * w); _rot("lowerarm_r", AX_X, -IDLE_FIX_GOMITI * w)
		_rot("spine_02", AX_X, -IDLE_FIX_SCHIENA * w); _rot("neck_01", AX_X, -IDLE_FIX_COLLO * w)
		_rot("Head", AX_X, -IDLE_FIX_TESTA * w)
	if _todo.is_empty():
		return
	var out: Array = []
	for e: Array in _todo:
		var b: int = e[0]
		var asse := Vector3.RIGHT if e[1] == AX_X else (Vector3.UP if e[1] == AX_Y else Vector3.BACK)
		var pq := _fix_q * _rot_globale(_scheletro.get_bone_parent(b))
		# D = P⁻¹ · R · P  (P = orientamento del padre nel riferimento del corpo)
		out.append([b, pq.inverse() * Quaternion(asse, e[2]) * pq])
	for e: Array in out:
		var b: int = e[0]
		var q := _scheletro.get_bone_pose_rotation(b)
		_saved.append([b, 0, q])
		_scheletro.set_bone_pose_rotation(b, (e[1] as Quaternion) * q)
	_gcache.clear()
	_todo.clear()


func _rot_globale(b: int) -> Quaternion:
	if b < 0:
		return Quaternion.IDENTITY
	return _glob(b).basis.orthonormalized().get_rotation_quaternion()


# posa globale di un osso (nello spazio dello scheletro) calcolata dalle pose locali di adesso: quella che dà lo
# Skeleton3D si aggiorna solo al disegno, e qui serve subito dopo ogni osso cambiato (i figli seguono il padre)
func _glob(b: int) -> Transform3D:
	if b < 0:
		return Transform3D.IDENTITY
	var c: Variant = _gcache.get(b)
	if c != null:
		return c
	var loc := Transform3D(Basis(_scheletro.get_bone_pose_rotation(b)).scaled(_scheletro.get_bone_pose_scale(b)), _scheletro.get_bone_pose_position(b))
	var g := _glob(_scheletro.get_bone_parent(b)) * loc
	_gcache[b] = g
	return g


# rimette la posa del clip delle ossa toccate al fotogramma prima (le correzioni non si sommano)
func _rimetti() -> void:
	for i in range(_saved.size() - 1, -1, -1):
		var e: Array = _saved[i]
		if e[1] == 0:
			_scheletro.set_bone_pose_rotation(e[0], e[2])
		else:
			_scheletro.set_bone_pose_position(e[0], e[2])
	_saved.clear()


# portatore di corsa: schiena più dritta, braccia strette al corpo che oscillano a tempo con le gambe (la fase si
# legge dalle cosce del clip: avanti il braccio opposto alla gamba avanti)
func _corsa_col_pallone(run: float) -> void:
	var sw := clampf((_coscia_avanti("l") - _coscia_avanti("r")) / 0.45, -1.0, 1.0) * run   # > 0: gamba sinistra avanti
	_rot("spine_02", AX_X, -PALLA_DRITTO * run)
	_rot("upperarm_r", AX_X, -PALLA_BRACCIA * sw); _rot("upperarm_l", AX_X, PALLA_BRACCIA * sw)
	_rot("upperarm_l", AX_Z, -PALLA_STRETTE * run); _rot("upperarm_r", AX_Z, PALLA_STRETTE * run)
	_rot("lowerarm_l", AX_X, -PALLA_GOMITO * run * maxf(0.0, -sw)); _rot("lowerarm_r", AX_X, -PALLA_GOMITO * run * maxf(0.0, sw))


# postura del calcio per stile sopra la clip mocap (mosse/calcio_posa.gd ritocchi, segni per un destro: il mancino
# specchia). Ritorna il giro in più del corpo (rad, come rotation.y: > 0 verso la sinistra del giocatore)
func _ritocchi_calcio(r: Dictionary) -> float:
	var k := -1.0 if r.sx else 1.0            # destro 1, mancino −1
	var calcia := "l" if r.sx else "r"
	var opposto := "r" if r.sx else "l"
	var av: float = r.avanti
	_rot("spine_01", AX_X, av * 0.5); _rot("spine_02", AX_X, av * 0.5)
	# busto verso il piede d'appoggio: per un destro verso la sua sinistra (+X), cioè giro negativo intorno a +Z
	var la: float = r.lato
	_rot("spine_01", AX_Z, -k * la * 0.5); _rot("spine_02", AX_Z, -k * la * 0.5)
	# coscia che calcia: attraverso il corpo (verso l'altro lato) e aperta di lato al volo
	_rot("thigh_" + calcia, AX_Z, k * (float(r.coscia) - float(r.anca)))
	# braccio opposto più largo (sinistro: +Z lo alza di lato)
	_rot("upperarm_" + opposto, AX_Z, k * float(r.braccio))
	return -k * float(r.giro)


# piede d'appoggio del calcio fermo sul campo (APP_*): IK della gamba verso il punto dove si è appoggiato
func _appoggio_calcio(attivo: bool) -> void:
	var a: Dictionary = mocap.appoggio() if attivo else {}
	var u: float = a.get("u", 99.0)
	var w := smoothstep(APP_DA, APP_DA + APP_ENTRA, u) * (1.0 - smoothstep(APP_A - APP_ENTRA, APP_A, u))
	if a.is_empty() or w <= 0.0:
		_app_mondo = Vector3.INF
		return
	if _app_mondo == Vector3.INF and _inerzia_t >= 0.0 and _inerzia_t < _inerzia_s:
		return   # si pianta dove lo mette la clip, non a metà del passaggio dalla posa di prima (_inerzia)
	var s: String = a.lato
	_gcache.clear()
	var tr := transform * corpo.transform
	var cav := pos_corpo("foot_" + s)
	if _app_mondo == Vector3.INF:
		_app_mondo = tr * cav
	var b := tr.affine_inverse() * _app_mondo
	b.y = cav.y   # altezza della clip (tallone e punta come appoggia lei)
	var anca := pos_corpo("thigh_" + s)
	var gin := pos_corpo("calf_" + s)
	var lmax := (anca.distance_to(gin) + gin.distance_to(cav)) * APP_ALLUNGO
	if b.distance_to(anca) > lmax:
		# la gamba non ci arriva: il punto la segue solo per terra (scivola il meno possibile), mai tirato su
		var dy := b.y - anca.y
		var oriz := Vector3(b.x - anca.x, 0.0, b.z - anca.z)
		var r := sqrt(maxf(lmax * lmax - dy * dy, 0.0))
		if oriz.length() > r:
			oriz = oriz.normalized() * r
		b = anca + oriz + Vector3(0.0, dy, 0.0)
		_app_mondo = tr * b
	_arto(_limbs["leg_" + s], b, gin - anca, null, w * float(a.peso))
	_gcache.clear()


# quanto la coscia del lato s va in avanti (m del modello, riferimento del corpo)
func _coscia_avanti(s: String) -> float:
	return (pos_corpo("calf_" + s) - pos_corpo("thigh_" + s)).z


# ---------------------------------------------------------------- giochetti: movimento calcolato + IK
# tutto il corpo nella posa del movimento (col sinistro, side −1, specchiato); entra ed esce sfumando dal clip
func _giochetto(tr: Dictionary) -> void:
	var mv := Giochetti.trick_move(tr.id)
	var u := clampf(float(tr.q), 0.0, 1.0) * mv.T
	var fr := mv.at(u)
	if float(tr.side) < 0.0:
		fr = Mossa.mirror_frame(fr)
	applica_mossa(fr, clampf(minf(u / TRICK_BLEND, (mv.T - u) / TRICK_BLEND), 0.0, 1.0))


## mette lo scheletro nella posa fr di una Mossa (src/move-pose.js applyMove): bacino, busto, collo e testa con la
## rotazione voluta rispetto alla posa di legame, braccia e gambe con la IK, piede orientato. w = peso (0..1);
## w_corpo (se >= 0) = peso diverso per bacino, busto e gambe (esultanze: correndo le gambe le fa il clip di corsa);
## w_braccia e w_busto (se >= 0) = pesi diversi per le braccia e per il busto (bacino girato, schiena, collo, testa)
func applica_mossa(fr: Dictionary, w: float, w_corpo: float = -1.0, w_braccia: float = -1.0, w_busto: float = -1.0) -> void:
	var wc := w if w_corpo < 0.0 else w_corpo
	var wb := w if w_braccia < 0.0 else w_braccia
	var wt := wc if w_busto < 0.0 else w_busto
	if wc > 0.0:
		_set_pos("pelvis", fr.pelvis.p, wc)
	if wt > 0.0:
		for n: String in TRUNK:
			_set_quat(n, (fr.rot[n] as Quaternion) * _rest_q[n], wt)
	if wb > 0.0:
		for s: String in ["l", "r"]:
			_set_quat("clavicle_" + s, (fr.rot.spine_03 as Quaternion) * _rest_q["clavicle_" + s], wb)
			var a: Variant = fr.arms.get(s)
			if a != null:
				_arto(_limbs["arm_" + s], a.hand, a.pole, null, wb)
				# verso della mano (esultanze): hq = giro rispetto alla posa di legame, hw = suo peso
				var hw: float = wb * float(a.get("hw", 0.0))
				if hw > 0.0 and a.get("hq") != null:
					_set_quat("hand_" + s, (a.hq as Quaternion) * _rest_q["hand_" + s], hw)
	if wc > 0.0:
		for s: String in ["l", "r"]:
			var l: Variant = fr.legs.get(s)
			if l != null:
				_arto(_limbs["leg_" + s], l.ankle, l.pole, l.fq, wc)


# esultanza del campione (mosse/esultanza.gd): clip di fermo o di corsa sotto, corpo intero spostato e girato,
# posa calcolata sopra (le gambe solo fuori dalla corsa)
func _posa_esultanza(e: Dictionary, dt: float, ctx: Dictionary) -> void:
	mocap.spegni(ctx.get("m"))
	var w: float = e.get("w", 1.0)
	var corsa: float = e.corsa
	_mescola(1.0 - corsa, corsa, 0.0, e.vel, false, false, false, dt)
	_w_idle = 0.0
	_anim.advance(dt)
	_gcache.clear()
	corpo.transform = Transform3D.IDENTITY.interpolate_with(e.corpo, w) if w < 1.0 else e.corpo
	applica_mossa(e.fr, w, w * (1.0 - corsa), w * float(e.braccia), w * float(e.get("busto", 1.0 - corsa)))


# due ossa verso il bersaglio: radice, metà e fine
func _arto(lm: Dictionary, target: Vector3, pole: Vector3, fq: Variant, w: float) -> void:
	var a := pos_corpo(lm.up)
	var k := pos_corpo(lm.mid)
	var e := pos_corpo(lm.end)
	var s := IK.two_bone(a, target, a.distance_to(k), k.distance_to(e), pole)
	var hinge: Vector3 = s.hinge
	_set_quat(lm.up, Corpo.q_align(lm.dU, lm.h, ((s.knee as Vector3) - a).normalized(), hinge) * _rest_q[lm.up], w)
	_set_quat(lm.mid, Corpo.q_align(lm.dL, lm.h, ((s.end as Vector3) - (s.knee as Vector3)).normalized(), hinge) * _rest_q[lm.mid], w)
	if fq != null:
		_set_quat(lm.end, (fq as Quaternion) * _rest_q[lm.end], w)


## verso della mano s adesso, nel riferimento del corpo: x = dal polso verso la punta delle dita, y = palmo
func verso_mano(s: String) -> Basis:
	var r := _fix_q * _rot_globale(_ossa["hand_" + s]) * (_rest_q["hand_" + s] as Quaternion).inverse()
	var x := 1.0 if s == "l" else -1.0
	var d := r * Vector3(x, 0, 0)
	var n := r * Vector3(0, -1, 0)
	return Basis(d, n, d.cross(n))


## lunghezza della mano dal polso alla punta delle dita (modello a T: mezza larghezza meno il polso)
func lunghezza_mano() -> float:
	var polso := _fix_q * (_scheletro.get_bone_global_rest(_ossa["hand_l"]).origin * _fix_scale)
	return Giocatore._mesh_divisa.get_aabb().size.x * 0.5 * _fix_scale - absf(polso.x)


## punta delle dita della mano s adesso (riferimento del corpo)
func punta_mano(s: String) -> Vector3:
	return pos_corpo("hand_" + s) + verso_mano(s).x * lunghezza_mano()


## posizione di un osso nel riferimento del corpo (metri del modello: +X sinistra, +Y su, +Z avanti)
func pos_corpo(nome: String) -> Vector3:
	var o := _glob(_ossa[nome]).origin
	return Vector3(0, _fix_y, 0) + _fix_q * (o * _fix_scale)


# osso con orientamento q nel riferimento del corpo; w < 1 = mescolato con la posa che ha già
func _set_quat(nome: String, q: Quaternion, w: float) -> void:
	var b: int = _ossa[nome]
	var qs := _fix_q.inverse() * q
	var loc := _rot_globale(_scheletro.get_bone_parent(b)).inverse() * qs
	var cur := _scheletro.get_bone_pose_rotation(b)
	_saved.append([b, 0, cur])
	_scheletro.set_bone_pose_rotation(b, cur.slerp(loc, w) if w < 1.0 else loc)
	_gcache.clear()


# osso nel punto p (riferimento del corpo)
func _set_pos(nome: String, p: Vector3, w: float) -> void:
	var b: int = _ossa[nome]
	var ps := _fix_q.inverse() * (p - Vector3(0, _fix_y, 0)) / _fix_scale
	var par := _scheletro.get_bone_parent(b)
	var loc := _glob(par).affine_inverse() * ps
	var cur := _scheletro.get_bone_pose_position(b)
	_saved.append([b, 1, cur])
	_scheletro.set_bone_pose_position(b, cur.lerp(loc, w) if w < 1.0 else loc)
	_gcache.clear()


# ---------------------------------------------------------------- risorse condivise
static func _prepara_condivisi(mi: MeshInstance3D, sk: Skeleton3D, player: AnimationPlayer) -> void:
	_pronto = true
	if Giocatore._mesh_divisa == null:
		Giocatore._prepara_condivisi(mi, sk, player)
	if player.has_animation("jump"):
		player.get_animation("jump").loop_mode = Animation.LOOP_LINEAR
	# verso: la punta del piede guarda +Z (il "davanti" del corpo, come nel web); altezza MODEL_H coi piedi a terra
	var gr := func(nome: String) -> Transform3D: return sk.get_bone_global_rest(sk.find_bone(nome))
	var punta: Vector3 = gr.call("ball_r").origin - gr.call("foot_r").origin
	_fix_yaw = -atan2(punta.x, punta.z)
	var aabb := Giocatore._mesh_divisa.get_aabb()
	_fix_scale = MODEL_H / aabb.size.y
	_fix_y = -aabb.position.y * _fix_scale
	_fix_q = Quaternion(Vector3.UP, _fix_yaw)
	for i in sk.get_bone_count():
		_rest_q[sk.get_bone_name(i)] = _fix_q * sk.get_bone_global_rest(i).basis.orthonormalized().get_rotation_quaternion()
	var rp := func(nome: String) -> Vector3: return _fix_q * ((gr.call(nome) as Transform3D).origin * _fix_scale)
	for s: String in ["l", "r"]:
		_limbs["leg_" + s] = {"up": "thigh_" + s, "mid": "calf_" + s, "end": "foot_" + s,
			"dU": (rp.call("calf_" + s) - rp.call("thigh_" + s)).normalized(), "dL": (rp.call("foot_" + s) - rp.call("calf_" + s)).normalized(),
			"h": Vector3(1, 0, 0)}
		_limbs["arm_" + s] = {"up": "upperarm_" + s, "mid": "lowerarm_" + s, "end": "hand_" + s,
			"dU": (rp.call("lowerarm_" + s) - rp.call("upperarm_" + s)).normalized(), "dL": (rp.call("hand_" + s) - rp.call("lowerarm_" + s)).normalized(),
			"h": Vector3(0, -1 if s == "l" else 1, 0)}
	if player.has_animation("run") and player.has_animation("sprint"):
		_len_run = player.get_animation("run").length
		_len_sprint = player.get_animation("sprint").length
		_fase_run = _fase_appoggio(sk, player.get_animation("run"), "ball_l")
		_fase_sprint = _fase_appoggio(sk, player.get_animation("sprint"), "ball_l")
	_albero = _costruisci_albero()


# punto del ciclo (0..1) in cui l'osso (punta del piede) è più basso nella clip a: posizioni rifatte dalle tracce
# (posa di legame dove manca la traccia)
static func _fase_appoggio(sk: Skeleton3D, a: Animation, osso: String) -> float:
	if a.length <= 0.0 or a.get_track_count() == 0 or sk.find_bone(osso) < 0:
		return 0.0
	var pref := String(a.track_get_path(0)).get_slice(":", 0)
	var catena: Array[int] = []
	var b := sk.find_bone(osso)
	while b >= 0:
		catena.push_front(b)
		b = sk.get_bone_parent(b)
	var tr_r: Array[int] = []
	var tr_p: Array[int] = []
	for k in catena:
		var np := NodePath(pref + ":" + sk.get_bone_name(k))
		tr_r.append(a.find_track(np, Animation.TYPE_ROTATION_3D))
		tr_p.append(a.find_track(np, Animation.TYPE_POSITION_3D))
	var meglio := 0.0
	var basso := INF
	var n := 60
	for i in n:
		var t := a.length * i / n
		var g := Transform3D.IDENTITY
		for j in catena.size():
			var rest := sk.get_bone_rest(catena[j])
			var q := a.rotation_track_interpolate(tr_r[j], t) if tr_r[j] >= 0 else rest.basis.get_rotation_quaternion()
			var o := a.position_track_interpolate(tr_p[j], t) if tr_p[j] >= 0 else rest.origin
			g = g * Transform3D(Basis(q), o)
		if g.origin.y < basso:
			basso = g.origin.y
			meglio = float(i) / n
	return meglio


# fermo / corsa / scatto / salto, ognuno con la sua velocità (come le azioni del mixer di three)
static func _costruisci_albero() -> AnimationNodeBlendTree:
	var t := AnimationNodeBlendTree.new()
	var x := 0.0
	for nome: String in ["idle", "run", "sprint", "jump"]:
		var a := AnimationNodeAnimation.new()
		a.animation = nome
		t.add_node(nome, a, Vector2(x, 0))
		x += 200.0
	for nome: String in ["run", "sprint", "jump"]:
		t.add_node("ts_" + nome, AnimationNodeTimeScale.new(), Vector2(200, 200))
		t.connect_node("ts_" + nome, 0, nome)
	# scatto: si può mettere nello stesso punto del passo della corsa (_allinea_scatto)
	t.add_node("sk_sprint", AnimationNodeTimeSeek.new(), Vector2(200, 400))
	t.disconnect_node("ts_sprint", 0)
	t.connect_node("sk_sprint", 0, "sprint")
	t.connect_node("ts_sprint", 0, "sk_sprint")
	t.add_node("corsa", AnimationNodeBlend2.new(), Vector2(400, 300))
	t.connect_node("corsa", 0, "ts_run")
	t.connect_node("corsa", 1, "ts_sprint")
	t.add_node("moto", AnimationNodeBlend2.new(), Vector2(600, 300))
	t.connect_node("moto", 0, "idle")
	t.connect_node("moto", 1, "corsa")
	t.add_node("salto", AnimationNodeBlend2.new(), Vector2(800, 300))
	t.connect_node("salto", 0, "moto")
	t.connect_node("salto", 1, "ts_jump")
	t.connect_node("output", 0, "salto")
	FiguraMocap.estendi_albero(t, "salto")   # [mocap] output ← Blend2 "mocap" (salto, clip mocap)
	return t
