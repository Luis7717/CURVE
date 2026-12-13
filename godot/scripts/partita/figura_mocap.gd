# Animazioni mocap vere nelle figure della partita: esultanze, parate, piatto, collo pieno e rigore, rimessa laterale,
# difesa. Clip del "Free mocap pack 05: Soccer" di Anderson Rohr, reindirizzate sul nostro scheletro da
# tools/converti_mocap.gd in assets/mocap/mocap.res (una AnimationLibrary chiamata "mocap" nell'AnimationPlayer).
#
# Come si innesta in figura.gd (pochi agganci, tutto il resto sta qui):
#   - estendi_albero(t, "salto"): in fondo all'albero delle animazioni (fermo/corsa/scatto/salto) un Blend2 "mocap"
#     mescola sopra la clip mocap scelta (Transition "mc_clip" → TimeSeek "mc_seek" → TimeScale "mc_ts");
#   - new(figura, player, albero): una per figura, aggiunge la libreria al suo AnimationPlayer;
#   - aggiorna(p, dt, ctx) a ogni posa, prima di advance: sceglie la clip, la fa partire nel punto giusto e ritorna
#     il peso (0..1); con peso > 0 la figura non mette le pose calcolate (al_posto_delle_pose) e gira il corpo di yaw.
# Le clip avanzano con l'AnimationTree della figura, quindi col tempo di gioco: rallentano col rallenty.
#
# Quando parte cosa (le regole del motore non cambiano: la vista guarda e basta):
#   - gol: il marcatore e fino a 3 compagni entro ESULTA_RAGGIO fanno esulta1..3, scelta col seme (stessa partita =
#     stesse esultanze); gli altri compagni restano con l'esultanza calcolata;
#   - tuffo del portiere: parata_alta/media/bassa del lato giusto se distanza e altezza del tuffo somigliano a quelle
#     della clip, altrimenti resta il tuffo calcolato; la clip parte poco prima dello slancio (a velocità vera, così
#     i piedi non scivolano mentre il motore sposta il portiere) e arriva al punto più lontano quando il tuffo del
#     motore è a pieno (TUFFO_PIENO);
#   - calcio (p.kickAnim che riparte): lo stile lo dice il calcio del motore (mosse/calcio_posa.gd stile_calcio):
#     passaggio a terra = piatto, lancio e cross = collo, tiro dritto = collo, tiro a giro = collo mescolato col
#     piatto (mc_mix), rasoterra = piatto, al volo = collo con la gamba alzata, rigore = rigore1/2, rimessa =
#     rimessa; il pallone parte adesso, quindi la clip è sul fotogramma del contatto e il corpo si gira verso dove va
#     il pallone; i ritocchi della postura per stile li mette figura.gd (calcio_posa.gd ritocchi). Piede: destro,
#     mancino un giocatore su cinque (fisso per nome); colpo di testa = posa calcolata;
#   - carica (Luis 2026-12-04, "migliora le animazioni di tiro"): quando si sa che un calcio sta per partire la clip
#     parte prima del contatto, così si vedono l'ultimo passo, il piede d'appoggio e la gamba caricata: col dito che
#     disegna dal pallone (ctx.carica, messo da gioco.gd: il calcio parte quando si alza il dito, quindi la clip si
#     ferma con la gamba carica, CARICA_FERMA prima del contatto, e aspetta), nella rincorsa dei calci da fermo
#     (restart.pend: arrivo stimato dalla distanza) e nel calcio di prima (pallone in arrivo al compagno, m.queued);
#     quando il motore calcia la clip va sul contatto: piede sul pallone nel fotogramma in cui il pallone parte;
#   - rimessa: chi batte prende il pallone e lo tiene sopra la testa (avanti e indietro nel tratto "presa") finché
#     il motore non lancia, poi parte dal rilascio; intanto il pallone sta tra le mani (pallone_in_mano);
#   - difesa1/2 in loop per chi è vicino al portatore avversario, lo guarda e va piano (peso che cala con la velocità).
extends RefCounted

const Coord := preload("res://scripts/coord.gd")
const CalcioPosa := preload("mosse/calcio_posa.gd")
const LIB_PATH := "res://assets/mocap/mocap.res"
const LIB_NOME := &"mocap"

const P_PESO := &"parameters/mocap/blend_amount"
const P_CLIP := &"parameters/mc_clip/transition_request"
const P_SEEK := &"parameters/mc_seek/seek_request"
const P_TS := &"parameters/mc_ts/scale"
const P_CLIP2 := &"parameters/mc_clip2/transition_request"   # seconda clip (piatto) mescolata col collo nel tiro a giro
const P_SEEK2 := &"parameters/mc_seek2/seek_request"
const P_MIX := &"parameters/mc_mix/blend_amount"
const MIX_CLIP := ["piatto_dx", "piatto_sx"]   # clip che possono stare nella seconda catena

const ENTRA := 0.12            # s: la clip arriva a peso pieno
const ENTRA_CALCIO := 0.02     # s: calcio dopo la carica: si entra subito (il pallone parte adesso); senza carica
                               # la clip è subito a peso pieno e figura.gd porta dolce il corpo (INERZIA_CALCIO) ma non
                               # la gamba che calcia: piede sul pallone nel fotogramma in cui parte
const CARICA_DA := 0.26        # s prima del contatto: da qui parte la clip nella carica (stacco del piede che calcia,
                               # ultimo passo e slancio indietro: 0,11 + 0,07 + 0,07 s nel collo pieno, Langhout 2015)
const CARICA_FERMA := 0.07     # s prima del contatto: gamba carica (ginocchio piegato al massimo), qui aspetta il dito
const ARRIVA_PRIMA := 0.012    # s: a tempo (rincorsa, di prima) la clip punta a questo poco prima del contatto e lì
                               # aspetta il calcio (se arriva un attimo dopo, il piede è già quasi sul pallone)
const ENTRA_CARICA := 0.1      # s: la carica entra sopra la corsa
const CARICA_VA := 0.12        # s senza più carica né calcio: la clip esce
const CARICA_V := 1.5          # m/s: col dito la gamba resta carica solo se il portatore è quasi fermo (punizione,
                               # angolo, palla protetta): di corsa una posa ferma scivolerebbe sul campo, e resta la corsa
const ANTICIPA := 0.6          # s: stima d'arrivo sotto la quale parte la clip (rincorsa, calcio di prima)
const TS_MIN := 0.35           # velocità della clip nella carica a tempo (per arrivare al contatto col calcio)
const TS_MAX := 2.5
const ESCE := 0.25             # s: uscita dolce verso fermo/corsa
const REAZ_ESCE := 0.08        # s: uscita veloce quando parte una coreografia del dribbling (mosse/coreo.gd)
const XFADE := 0.08            # s: passaggio tra due clip mocap
const HEAD_H := 1.3            # pallone sopra questa altezza vicino al giocatore = colpo di testa (come figura.gd)
const NEAR_BALL := 2.2
const CALCIO_CORSA := 3.5      # m/s: dopo il contatto, se il motore lo fa già correre così, la clip esce prima
const CALCIO_DOPO := 0.35      # s di clip dopo il contatto prima di poter uscire per la corsa
const YAW_MAX := 1.7           # rad: al massimo si gira così verso il pallone calciato
const YAW_CONTATTO := 0.35     # parte del giro verso il pallone già fatta al contatto: il piede deve essere sul
                               # pallone (girando tutto il corpo intorno al centro il piede andava fino a 0,8 m più in
                               # là nei passaggi di lato); il resto lo fa l'accompagnamento, in YAW_GIRA_S
const YAW_GIRA_S := 0.25
const CAMBIA_PIEDE_S := 0.2     # s al contatto: fin qui nella carica a tempo il piede si può ancora cambiare
const LATO_PIEDE := 0.3         # m: pallone più di lato di così = calcia col piede di quel lato (_scegli_piede)
# stile del calcio (piatto, collo, giro, ...): mosse/calcio_posa.gd stile_calcio
const ESULTA_RAGGIO := 14.0    # m dal marcatore
const ESULTA_COMPAGNI := 3
const TUFFO_PIENO := 0.35      # s: il tuffo calcolato del motore è a pieno dopo questo tempo (figura.gd: p.t / 0.35)
const TUFFO_ANTICIPO := 0.05   # s di clip prima dello stacco (prima non si parte mai)
const PARATA_TOLL_X := 1.0     # m: scarto di distanza accettato tra tuffo e clip...
const PARATA_TOLL_H := 0.8     # ... e di altezza (pesati: costo = dx/TOLL_X + dh/TOLL_H < PARATA_COSTO)
const PARATA_COSTO := 1.6
const PARATA_CENTRALE := 0.35  # m: una clip che si sposta meno di così va bene per tutti e due i lati
const DIFESA_DA := 3.5         # m dal portatore: difesa piena sotto, nulla sopra DIFESA_A
const DIFESA_A := 5.5
const DIFESA_V_DA := 1.2       # m/s: difesa piena sotto, nulla sopra DIFESA_V_A (sopra si vede la corsa: la clip
const DIFESA_V_A := 3.0        # sta sul posto, più veloce i piedi scivolerebbero)
const DIFESA_PESO := 0.9
const PRESA_TS := 0.45         # velocità del tratto "presa" della rimessa (avanti e indietro)
const MANO_ENTRA := 0.2        # s: il pallone arriva nelle mani
const MANO_ESCE := 0.35        # s: dopo il rilascio torna sul pallone vero
const EPS := 0.003

## true = niente mocap (prove di confronto con le pose calcolate: prova_vista --senza-mocap)
static var spento := false
static var _lib: AnimationLibrary = null
static var _info := {}
static var _caricata := false

var clip := ""                 # clip in corso ("" = nessuna)
var tipo := ""                 # esulta, parata, calcio, presa (rimessa in attesa), difesa
var t := 0.0                   # tempo nella clip (s)
var peso := 0.0                # peso attuale (0..1)
var yaw := 0.0                 # rad: giro del corpo verso il pallone calciato
var _yaw_calcio := 0.0         # rad: giro del corpo a fine accompagnamento (verso il pallone calciato)

var _fig                       # figura.gd (dinamico: serve pos_corpo, corpo, _gcache)
var _albero: AnimationTree
var _bersaglio := 0.0
var _entra := ENTRA
var _ts := 1.0
var _dur := 0.0
var _scritto := PackedFloat32Array([-1.0, -9.0, -1.0])   # peso, velocità e miscela scritti nell'albero
var _kick_prima := 0.0
var _stato_prima := "play"
var _gol_visto := -1
var _ripresa := ""             # tipo della ripresa di cui questa figura è il battitore (fotogramma prima)
var _piede := ""               # piede del calcio in corso
var _preferito := ""           # piede preferito (fisso per nome): si cambia solo col pallone ben di lato (_scegli_piede)
var _n_calci := 0
var _mano := 0.0               # peso del pallone tra le mani (rimessa)
var _contatto := 0.0
var stile := ""                # stile del calcio (calcio_posa.gd): collo, giro, piatto, rasoterra, lancio, volo, rigore
var salita := 0.0              # rad: angolo del pallone calciato sopra l'orizzonte (ritocchi del collo)
var hv := 0.0                  # m del modello: altezza del centro del pallone al volo
var secco := false             # calcio partito senza carica (figura.gd: inerzia corta)
var _mix := 0.0                # peso della seconda clip (piatto nel tiro a giro)
var _senza_carica := 0.0       # s da quando la carica non c'è più


## a fine programma (Uscita.libera_cache_grafiche): lascia la libreria delle clip (si ricarica se serve ancora)
static func libera_condivisi() -> void:
	_lib = null
	_info = {}
	_caricata = false


## carica la libreria una volta; false se manca (allora niente mocap e il gioco va avanti come prima)
static func carica() -> bool:
	if _caricata:
		return _lib != null
	_caricata = true
	if not ResourceLoader.exists(LIB_PATH):
		push_warning("mocap: manca " + LIB_PATH)
		return false
	_lib = load(LIB_PATH) as AnimationLibrary
	if _lib != null:
		_info = _lib.get_meta("info", {})
	return _lib != null


static func libreria() -> AnimationLibrary:
	carica()
	return _lib


## dati di una clip misurati dal convertitore: {tipo, contatto, piede, stacco, lato, raggio_x, raggio_h, presa_da, presa_a}
static func info(nome: String) -> Dictionary:
	carica()
	return _info.get(nome, {})


## da dove parte una clip di parata: TUFFO_PIENO prima del punto più lontano (velocità vera), mai prima dello stacco
static func inizio_parata(inf: Dictionary) -> float:
	return maxf(maxf(0.0, float(inf.stacco) - TUFFO_ANTICIPO), float(inf.contatto) - TUFFO_PIENO)


static func durata(nome: String) -> float:
	carica()
	return _lib.get_animation(nome).length if _lib != null and _lib.has_animation(nome) else 0.0


## aggiunge in fondo all'albero (output ← sorgente) il ramo mocap. Senza libreria non cambia niente
static func estendi_albero(t: AnimationNodeBlendTree, sorgente: StringName) -> void:
	if not carica():
		return
	var tr := AnimationNodeTransition.new()
	tr.xfade_time = XFADE
	tr.allow_transition_to_self = true
	var nomi := _lib.get_animation_list()
	for i in nomi.size():
		tr.add_input(String(nomi[i]))
		tr.set_input_reset(i, false)   # il punto di partenza lo decide mc_seek
	t.add_node("mc_clip", tr, Vector2(800, 600))
	var x := 0.0
	for i in nomi.size():
		var a := AnimationNodeAnimation.new()
		a.animation = String(LIB_NOME) + "/" + String(nomi[i])
		t.add_node("mc_" + String(nomi[i]), a, Vector2(x, 700))
		t.connect_node("mc_clip", i, "mc_" + String(nomi[i]))
		x += 150.0
	t.add_node("mc_seek", AnimationNodeTimeSeek.new(), Vector2(1000, 600))
	t.connect_node("mc_seek", 0, "mc_clip")
	# seconda catena (solo le clip di MIX_CLIP): mescolata sopra la prima nel tiro a giro (mc_mix), stesso tempo
	var tr2 := AnimationNodeTransition.new()
	tr2.xfade_time = XFADE
	tr2.allow_transition_to_self = true
	var k := 0
	for n: String in MIX_CLIP:
		if not _lib.has_animation(n):
			continue
		tr2.add_input(n)
		tr2.set_input_reset(k, false)
		var a2 := AnimationNodeAnimation.new()
		a2.animation = String(LIB_NOME) + "/" + n
		t.add_node("mc2_" + n, a2, Vector2(x + k * 150.0, 900))
		k += 1
	t.add_node("mc_clip2", tr2, Vector2(800, 900))
	for i in k:
		t.connect_node("mc_clip2", i, "mc2_" + String(tr2.get_input_name(i)))
	t.add_node("mc_seek2", AnimationNodeTimeSeek.new(), Vector2(1000, 900))
	t.connect_node("mc_seek2", 0, "mc_clip2")
	t.add_node("mc_mix", AnimationNodeBlend2.new(), Vector2(1100, 700))
	t.connect_node("mc_mix", 0, "mc_seek")
	t.connect_node("mc_mix", 1, "mc_seek2")
	t.add_node("mc_ts", AnimationNodeTimeScale.new(), Vector2(1200, 600))
	t.connect_node("mc_ts", 0, "mc_mix")
	t.add_node("mocap", AnimationNodeBlend2.new(), Vector2(1400, 300))
	t.disconnect_node("output", 0)
	t.connect_node("mocap", 0, sorgente)
	t.connect_node("mocap", 1, "mc_ts")
	t.connect_node("output", 0, "mocap")


func _init(figura: Node3D, player: AnimationPlayer, albero: AnimationTree) -> void:
	_fig = figura
	_albero = albero
	if carica() and not player.has_animation_library(LIB_NOME):
		player.add_animation_library(LIB_NOME, _lib)


## true se la clip mocap sta comandando il corpo (le pose calcolate non servono)
func al_posto_delle_pose() -> bool:
	return peso > 0.0


## Una volta per fotogramma, prima di advance. ctx = quello di figura.posa (t, phase, ball, ...) più m (SimMatch).
## Ritorna il peso della clip (0..1).
func aggiorna(p: Object, dt: float, ctx: Dictionary) -> float:
	if _lib == null or spento or _albero == null or ctx.get("m") == null: # senza partita (sfondo del menu): niente mocap
		return 0.0
	var m: Object = ctx.get("m")
	var b: Object = ctx.get("ball")
	if _preferito == "":
		_preferito = "sx" if absi(hash(str(p.team) + ":" + str(p.name))) % 5 == 0 else "dx"
		_piede = _preferito
	var st: String = p.state
	var calcio_nuovo: bool = p.kickAnim > _kick_prima + 0.05
	_kick_prima = p.kickAnim
	var tuffo_nuovo := st == "dive" and _stato_prima != "dive" and p.dive != null
	_stato_prima = st
	var ripresa_prima := _ripresa
	_ripresa = ""
	if m != null and m.phase == "restart" and m.restart != null and m.restart.taker == p and m.restart.scena == "":
		_ripresa = m.restart.type   # (durante la scena della ripresa, sim/riprese.gd, il battitore non è ancora al posto)
	elif p.pos == "R" and p.stato == "lancia":
		_ripresa = "throw"          # raccattapalle (sim/raccatta.gd): pallone sopra la testa, poi lo lancia come una rimessa
	_avanza_tempo(dt)
	# ---- esultanza
	if ctx.phase == "goal" and p.cele > 0 and m != null:
		if _gol_visto != m.goalsLog.size():
			_gol_visto = m.goalsLog.size()
			var e := _scegli_esultanza(p, m)
			if e != "":
				_avvia(e, "esulta", 0.0, ENTRA, 1.0)
	elif tipo == "esulta":
		_ferma()
	# ---- tuffo del portiere
	if tuffo_nuovo:
		var v := _scegli_parata(p)
		if v != "":
			var inf := info(v)
			_contatto = float(inf.contatto)
			var t0 := inizio_parata(inf)
			_avvia(v, "parata", t0, ENTRA, clampf((_contatto - t0) / TUFFO_PIENO, 0.7, 2.2))
			yaw = _giro_verso_il_campo(p)
	if tipo == "parata":
		if st != "dive" and st != "down":
			_ferma()
		elif t >= _contatto:
			_imposta_ts(1.0)
	# ---- carica: il calcio sta per partire (dito che disegna, rincorsa, calcio di prima)
	if not calcio_nuovo and (tipo == "" or tipo == "difesa" or tipo == "carica"):
		_carica(p, m, b, ctx, dt)
	# ---- calcio
	if calcio_nuovo and tipo != "esulta" and tipo != "parata":
		var testa: bool = p.get("kickTesta") == true or b != null and Vector2(b.x - p.x, b.y - p.y).length() < NEAR_BALL and b.h > HEAD_H
		var acro: Variant = p.get("acro")
		if not testa and not (acro is String and acro != ""):   # rovesciata / mezza: posa calcolata (figura.gd R_ACRO)
			_calcio(p, b, ripresa_prima)
		elif tipo == "carica":
			_ferma()
	if tipo == "calcio":
		yaw = _yaw_calcio * lerpf(YAW_CONTATTO, 1.0, smoothstep(0.0, YAW_GIRA_S, t - _contatto))
		var v := sqrt(p.vx * p.vx + p.vy * p.vy)
		if t >= _dur - ESCE or (t > _contatto + CALCIO_DOPO and v > CALCIO_CORSA):
			_ferma()
	# ---- rimessa: il battitore prende il pallone e aspetta
	if _ripresa == "throw" and tipo != "calcio" and tipo != "presa":
		_avvia("rimessa", "presa", 0.0, ENTRA, 1.0)
	if tipo == "presa":
		if _ripresa != "throw":
			_ferma()
		else:
			var inf := info("rimessa")
			if t >= float(inf.presa_a) and _ts > 0.0:
				_imposta_ts(-PRESA_TS)
			elif t <= float(inf.presa_da) and _ts < 0.0:
				_imposta_ts(PRESA_TS)
	# ---- difesa (non durante una coreografia del dribbling: lì comanda quella, mosse/coreo.gd)
	var reaz: bool = ctx.get("coreo") != null
	if reaz and tipo == "carica":
		_ferma()
	var wd := 0.0 if reaz else _peso_difesa(p, m, ctx)
	if wd > 0.0 and (tipo == "" or tipo == "difesa"):
		if tipo == "":
			var nome := "difesa1" if p.i % 2 == 0 else "difesa2"
			_avvia(nome, "difesa", fmod(p.i * 0.77, durata(nome)), ENTRA * 2.0, 1.0)
		_bersaglio = wd
	elif tipo == "difesa":
		_ferma()
	# ---- pallone tra le mani nella rimessa
	var mano_su := tipo == "presa" or (tipo == "calcio" and clip == "rimessa" and t < _contatto)
	_mano = move_toward(_mano, 1.0 if mano_su else 0.0, dt / (MANO_ENTRA if mano_su else MANO_ESCE))
	# ---- peso
	var rate := _entra if _bersaglio > peso else (REAZ_ESCE if reaz else ESCE)
	peso = move_toward(peso, _bersaglio, dt / rate) if dt > 0.0 else peso
	if peso <= 0.0 and _bersaglio <= 0.0 and tipo == "":
		clip = ""
		yaw = 0.0
		stile = ""
		secco = false
		_imposta_mix(0.0)
	elif _bersaglio <= 0.0:
		yaw = move_toward(yaw, 0.0, dt * 3.0)
	_scrivi(0, P_PESO, peso)
	return peso


## stato per i test e le prove: {clip, tipo, t, peso, yaw, stile, mix, contatto}
func stato() -> Dictionary:
	return {"clip": clip, "tipo": tipo, "t": t, "peso": peso, "yaw": yaw, "bersaglio": _bersaglio, "stile": stile,
		"mix": _mix, "contatto": _contatto, "ts": _ts}


## piede che calcia nella clip in corso ("dx", "sx"; "" prima del primo calcio)
func piede() -> String:
	return _piede


## piede d'appoggio del calcio in corso: {lato ("l"/"r"), u (s di clip dal contatto), peso} o {} se non c'è
## (al volo si gira sul piede e la rimessa ha i due piedi: lì niente blocco)
func appoggio() -> Dictionary:
	if stile == "" or stile == "volo" or clip == "" or clip == "rimessa" or peso <= 0.0:
		return {}
	if not (tipo in ["calcio", "carica"]):
		return {}
	return {"lato": "r" if _piede == "sx" else "l", "u": t - _contatto, "peso": peso}


## ritocchi della postura del calcio adesso (calcio_posa.gd ritocchi, già pesati col peso della clip); {} = nessuno.
## "sx" = true se calcia col sinistro (chi li applica li specchia)
func ritocchi() -> Dictionary:
	if stile == "" or clip == "" or peso <= 0.0 or not (tipo in ["calcio", "carica", ""]):
		return {}
	var r := CalcioPosa.ritocchi(stile, t - _contatto, salita, hv)
	for k: String in r:
		r[k] = float(r[k]) * peso
	r["sx"] = _piede == "sx"
	return r


## pallone nella rimessa: Vector4(x, y, z del mondo tra le mani, peso 0..1); peso 0 = il pallone resta dov'è
func pallone_in_mano() -> Vector4:
	if _mano <= 0.0 or not _fig.has_method("pos_corpo"):
		return Vector4.ZERO
	_fig._gcache.clear()
	var c: Vector3 = (_fig.pos_corpo("hand_l") + _fig.pos_corpo("hand_r")) * 0.5 + Vector3(0, 0.12, 0.06)
	var corpo: Node3D = _fig.corpo
	var w: Transform3D = _fig.global_transform if _fig.is_inside_tree() else _fig.transform
	var g := w * (corpo.transform * c)
	return Vector4(g.x, g.y, g.z, _mano)


# ---------------------------------------------------------------- scelte
func _calcio(p: Object, b: Object, ripresa: String) -> void:
	_n_calci += 1
	var k: Object = b.kick if b != null else null
	var tk: String = k.type if k != null and k.kicker == p else "shot"
	# angolo tra lo sguardo e la velocità del pallone calciato (col segno: verso dove si gira il corpo)
	var a := 0.0
	var vo := 0.0
	if b != null and absf(b.vx) + absf(b.vy) > 0.5:
		a = atan2(p.fx * b.vy - p.fy * b.vx, p.fx * b.vx + p.fy * b.vy)
		vo = Vector2(b.vx, b.vy).length()
	var curl: float = Vector2(b.cax, b.cay).length() if b != null else 0.0
	var h_palla: float = b.h if b != null else 0.0
	var st := CalcioPosa.stile_calcio(tk, a, b.vh if b != null else 0.0, vo, curl, h_palla, ripresa)
	if tipo != "carica" and tipo != "presa" and b != null:
		_scegli_piede(p, b.x, b.y)   # (dopo la carica resta il piede della carica: la gamba è già lì)
	var cm := CalcioPosa.clip_di(st)
	var n: String = cm[0]
	if n == "rigore1":
		n = "rigore" + str(1 + (_n_calci + p.i) % 2)
	if n != "rimessa":
		n += "_" + _piede
	if not _lib.has_animation(n):
		return
	stile = st
	salita = atan2(b.vh, maxf(vo, 0.1)) if b != null else 0.0
	hv = (h_palla + 0.16) / Coord.SCALE   # centro del pallone a schermo (vista.gd BALL_R), misure del modello
	var c_nuovo := float(info(n).get("contatto", 0.0))
	if n == "rimessa" and tipo == "presa":
		# era già col pallone sopra la testa: dal rilascio
		_contatto = c_nuovo
		tipo = "calcio"
		t = _contatto
		_albero.set(P_SEEK, t)
		_imposta_ts(1.0)
	elif tipo == "carica":
		# la gamba era già carica: la clip va sul contatto (stessa clip = un salto in avanti di CARICA_FERMA; altra clip
		# = mc_clip la cambia con la dissolvenza di XFADE)
		secco = false
		_contatto = c_nuovo
		tipo = "calcio"
		if n != clip:
			clip = n
			_dur = durata(n)
			_albero.set(P_CLIP, n)
		t = _contatto
		_albero.set(P_SEEK, t)
		_bersaglio = 1.0
		_entra = ENTRA_CALCIO
		_imposta_ts(1.0)
	else:
		secco = true
		_contatto = c_nuovo
		_avvia(n, "calcio", _contatto, ENTRA_CALCIO, 1.0)
		peso = 1.0   # subito a peso pieno anche nel rallenty (il resto del corpo lo porta dolce l'inerzia di figura.gd)
	_mescola_piatto(float(cm[1]))
	# il corpo si gira verso dove va il pallone (in campo l'angolo tra lo sguardo e la velocità del pallone)
	_yaw_calcio = clampf(a, -YAW_MAX, YAW_MAX)
	yaw = _yaw_calcio * YAW_CONTATTO


# seconda clip (piatto dello stesso piede) sopra la prima, allineata sul contatto
func _mescola_piatto(w: float) -> void:
	if w <= 0.0:
		_imposta_mix(0.0)
		return
	var n2 := "piatto_" + _piede
	if not _lib.has_animation(n2):
		return
	_albero.set(P_CLIP2, n2)
	_albero.set(P_SEEK2, maxf(0.0, float(info(n2).get("contatto", 0.0)) + (t - _contatto)))
	_imposta_mix(w)


## calcio che sta per partire: {stile, rem = stima del tempo al contatto (s, < 0 = non si sa: col dito si aspetta con
## la gamba carica)} oppure {} se nessun calcio è in arrivo
func _attesa_calcio(p: Object, m: Object, b: Object, ctx: Dictionary) -> Dictionary:
	# di solito il pallone è di un altro e si gioca: niente da caricare (uscita svelta, gira per tutti a ogni fotogramma)
	if m == null or b == null or (b.owner != null and b.owner != p and m.phase != "restart") or ctx.get("replay", false):
		return {}
	var cc: Variant = ctx.get("carica")
	var fermo := Vector2(p.vx, p.vy).length() < CARICA_V
	if cc is Dictionary and (cc as Dictionary).get("p") == p and b.owner == p and p.state == "play" and fermo:
		var st: String = (cc as Dictionary).get("stile", "collo")
		return {"stile": st, "rem": -1.0}
	# rincorsa di un calcio da fermo (sim/riprese.gd): il battitore corre sul pallone e calcia arrivato (runupDone)
	if m.phase == "restart" and m.restart != null and m.restart.taker == p and m.restart.get("pend") != null \
			and m.restart.type != "throw" and m.has_method("runupHit"):
		var h: Vector2 = m.runupHit(m.restart)
		var d := maxf(0.0, Vector2(h.x - p.x, h.y - p.y).length() - 0.45)
		var v := maxf(2.0, Vector2(p.vx, p.vy).length())
		var stf := "rigore" if m.restart.type == "penalty" else ("lancio" if m.restart.type != "freekick" else "collo")
		return {"stile": stf, "rem": d / v}
	# calcio di prima (sim/match.gd userQueue): il compagno calcia appena gli arriva il pallone
	var qq: Variant = m.get("queued")
	if qq is Array and p.team < (qq as Array).size():
		var q: Variant = qq[p.team]
		if q is Dictionary and (q as Dictionary).get("p") == p and b.owner == null:
			var bx: float = p.x + p.fx * 0.6 - b.x
			var by: float = p.y + p.fy * 0.6 - b.y
			var vb := Vector2(b.vx, b.vy)
			var avvicina := -(bx * -vb.x + by * -vb.y) / maxf(0.1, Vector2(bx, by).length())
			if avvicina > 1.0:
				var spec: Dictionary = (q as Dictionary).get("spec", {})
				# dove passa il pallone più vicino al giocatore (lì lo calcia: col piede di quel lato)
				var rel := Vector2(b.x - p.x, b.y - p.y)
				var tca := clampf(-rel.dot(vb) / maxf(vb.length_squared(), 0.01), 0.0, 2.0)
				return {"stile": _stile_previsto(p, m, spec), "rem": maxf(0.0, Vector2(bx, by).length() - 0.9) / avvicina,
					"dove": Vector2(b.x, b.y) + vb * tca}
	return {}


# piede del calcio: il preferito, ma col pallone ben di lato (oltre LATO_PIEDE m dalla linea dello sguardo: calcio di
# prima, al volo) quello di quel lato, come fa chi calcia di prima (il piede lontano dovrebbe incrociare davanti al corpo)
func _scegli_piede(p: Object, bx: float, by: float) -> void:
	var lat: float = (bx - p.x) * p.fy - (by - p.y) * p.fx   # > 0 = a destra dello sguardo
	if lat > LATO_PIEDE:
		_piede = "dx"
	elif lat < -LATO_PIEDE:
		_piede = "sx"
	else:
		_piede = _preferito


# stile del calcio di prima che partirà: il volo che il motore darebbe adesso (launch senza errore, non cambia niente
# della partita) letto come in _calcio, così la carica è già sulla clip giusta (senza motore: dal tipo chiesto)
func _stile_previsto(p: Object, m: Object, spec: Dictionary) -> String:
	if not m.has_method("launch"):
		return "collo" if spec.get("type", "") == "shot" else "piatto"
	var L: Dictionary = m.launch(p, spec, false)
	var v := Vector2(float(L.vx), float(L.vy))
	var a := atan2(p.fx * v.y - p.fy * v.x, p.fx * v.x + p.fy * v.y)
	return CalcioPosa.stile_calcio(String(L.type), a, float(L.vh), v.length(), Vector2(float(L.cax), float(L.cay)).length(),
		0.0, "")


func _carica(p: Object, m: Object, b: Object, ctx: Dictionary, dt: float) -> void:
	var w := _attesa_calcio(p, m, b, ctx)
	if w.is_empty():
		if tipo == "carica":
			_senza_carica += dt
			if _senza_carica > CARICA_VA:
				_ferma()
		return
	_senza_carica = 0.0
	var rem: float = w.rem
	var st: String = w.stile
	var piede_prima := _piede
	if tipo != "carica" or rem > CAMBIA_PIEDE_S:
		# (il pallone che arriva di prima si capisce meglio da vicino: il piede può cambiare finché la gamba non carica)
		var arrivo: Vector2 = w.get("dove", Vector2(b.x, b.y))
		_scegli_piede(p, arrivo.x, arrivo.y)
	var cm := CalcioPosa.clip_di(st)
	var n: String = cm[0]
	if n == "rigore1":
		n = "rigore" + str(1 + (_n_calci + 1 + p.i) % 2)
	n += "_" + _piede
	if not _lib.has_animation(n):
		return
	var cn := float(info(n).get("contatto", 0.0))
	if tipo == "carica" and _piede != piede_prima:
		var t_ora := maxf(0.0, cn - (_contatto - t))
		_contatto = cn
		_avvia(n, "carica", t_ora, ENTRA_CARICA, _ts)   # stesso punto della carica con l'altro piede (dissolvenza XFADE)
		_mescola_piatto(float(cm[1]))
	if tipo != "carica":
		if rem >= ANTICIPA:
			_piede = piede_prima
			return
		var t0 := cn - (CARICA_DA if rem < 0.0 else minf(rem, cn))
		_contatto = cn
		stile = st
		salita = 0.0
		hv = 0.0
		secco = false
		_avvia(n, "carica", maxf(0.0, t0), ENTRA_CARICA, 1.0)
		_mescola_piatto(float(cm[1]))
		yaw = 0.0
		return
	if rem < 0.0:
		# col dito: fino alla gamba carica, poi ferma lì finché il dito non si alza
		_imposta_ts(1.0 if t < _contatto - CARICA_FERMA else 0.0)
	else:
		# a tempo: la clip arriva al contatto quando arriva il calcio (mai oltre la gamba carica prima del calcio)
		var resta := _contatto - ARRIVA_PRIMA - t
		_imposta_ts(clampf(resta / maxf(rem, 0.02), 0.0 if resta <= 0.0 else TS_MIN, TS_MAX))


# marcatore + i compagni più vicini a lui (al massimo ESULTA_COMPAGNI entro ESULTA_RAGGIO); clip scelta col seme
func _scegli_esultanza(p: Object, m: Object) -> String:
	if m.goalsLog.is_empty():
		return ""
	var g: Dictionary = m.goalsLog.back()
	var marcatore: Object = null
	for q: Object in m.players:
		if not q.off and g.get("scorer") != null and q.src == g.scorer:
			marcatore = q
	if marcatore == null:   # autogol: festeggia chi è più vicino al pallone
		var dmin := INF
		for q: Object in m.players:
			if not q.off and q.cele > 0:
				var d := Vector2(q.x - m.ball.x, q.y - m.ball.y).length()
				if d < dmin:
					dmin = d
					marcatore = q
	if marcatore == null or marcatore.team != p.team:
		return ""
	if p != marcatore:
		var d := Vector2(p.x - marcatore.x, p.y - marcatore.y).length()
		if d > ESULTA_RAGGIO:
			return ""
		var piu_vicini := 0
		for q: Object in m.players:
			if q != p and q != marcatore and not q.off and q.team == p.team \
					and Vector2(q.x - marcatore.x, q.y - marcatore.y).length() < d:
				piu_vicini += 1
		if piu_vicini >= ESULTA_COMPAGNI:
			return ""
	var h := absi(hash("%d:%s:%d:%d" % [m.goalsLog.size(), str(g.get("minute", 0)), p.team, p.i]))
	return "esulta%d" % (1 + h % 3)


## clip di parata per il tuffo del motore (p.dive): stesso lato, distanza e altezza vicine; "" = tuffo calcolato
func _scegli_parata(p: Object) -> String:
	var d: Object = p.dive
	# la clip si fa col petto verso il campo (_giro_verso_il_campo): guardando +y la sinistra è −x, guardando −y è +x
	var lato := 1 if d.dirx * _verso_campo(p) < 0.0 else -1
	var r: float = absf(d.tx - d.x0)
	var best := ""
	var costo := PARATA_COSTO
	for nome: String in _info:
		var inf: Dictionary = _info[nome]
		if inf.get("tipo") != "parata":
			continue
		var rx: float = float(inf.raggio_x) * Coord.SCALE
		if rx > PARATA_CENTRALE and int(inf.lato) != lato:
			continue
		var c := absf(r - rx) / PARATA_TOLL_X + absf(float(d.th) - float(inf.raggio_h) * Coord.SCALE) / PARATA_TOLL_H
		if rx <= PARATA_CENTRALE and int(inf.lato) != lato:
			c += 0.01   # centrale: a parità meglio la versione del lato giusto
		if c < costo:
			costo = c
			best = nome
	return best


# il portiere guarda verso il campo: +y se la sua porta è in basso (y < 0), −y altrimenti
func _verso_campo(p: Object) -> float:
	return 1.0 if p.y < 0.0 else -1.0


# giro del corpo (come yaw in _calcio) che mette il petto del portiere verso il campo: il tuffo del motore va lungo
# la linea di porta qualunque sia lo sguardo del portiere in quel momento, la clip va di lato rispetto al petto
func _giro_verso_il_campo(p: Object) -> float:
	var vy := _verso_campo(p)
	return atan2(p.fx * vy, p.fy * vy)


func _peso_difesa(p: Object, m: Object, ctx: Dictionary) -> float:
	if m == null or ctx.phase != "play" or p.pos == "P" or p.pos == "R" or p.state != "play":
		return 0.0
	var o: Object = m.ball.owner
	if o == null or o.team == p.team:
		return 0.0
	var dx: float = o.x - p.x
	var dy: float = o.y - p.y
	var d := sqrt(dx * dx + dy * dy)
	if d > DIFESA_A or d < 0.01 or (p.fx * dx + p.fy * dy) / d < 0.3:
		return 0.0
	var v := sqrt(p.vx * p.vx + p.vy * p.vy)
	return DIFESA_PESO * (1.0 - smoothstep(DIFESA_DA, DIFESA_A, d)) * (1.0 - smoothstep(DIFESA_V_DA, DIFESA_V_A, v))


# ---------------------------------------------------------------- albero
func _avvia(nome: String, tipo_: String, t0: float, entra: float, ts: float) -> void:
	clip = nome
	tipo = tipo_
	t = t0
	_dur = durata(nome)
	_entra = entra
	_bersaglio = 1.0
	_albero.set(P_CLIP, nome)
	_albero.set(P_SEEK, t0)
	_imposta_ts(ts)
	if tipo_ != "calcio" and tipo_ != "carica":   # esultanza, parata, difesa, rimessa: niente postura del calcio
		stile = ""
		_imposta_mix(0.0)


func _ferma() -> void:
	tipo = ""
	_bersaglio = 0.0


## la figura fa altro (esultanza del campione, esultanza_regia.gd): niente clip, peso subito a zero; il gol in corso
## conta come già visto, così finita l'esultanza non parte anche la clip mocap
func spegni(m: Object) -> void:
	if m != null:
		_gol_visto = m.goalsLog.size()
	_mano = 0.0
	if _albero == null or (clip == "" and peso <= 0.0):
		return
	_ferma()
	clip = ""
	peso = 0.0
	yaw = 0.0
	_scrivi(0, P_PESO, 0.0)


func _imposta_ts(ts: float) -> void:
	_ts = ts
	_scrivi(1, P_TS, ts)


func _imposta_mix(w: float) -> void:
	_mix = w
	if _albero != null:
		_scrivi(2, P_MIX, w)


func _avanza_tempo(dt: float) -> void:
	if clip == "":
		return
	t += dt * _ts
	var anim := _lib.get_animation(clip)
	if anim != null and anim.loop_mode != Animation.LOOP_NONE and _dur > 0.0:
		t = fposmod(t, _dur)
	else:
		t = clampf(t, 0.0, _dur)


func _scrivi(k: int, nome: StringName, val: float) -> void:
	if absf(_scritto[k] - val) > EPS or (val == 0.0 and _scritto[k] != 0.0):
		_scritto[k] = val
		_albero.set(nome, val)
