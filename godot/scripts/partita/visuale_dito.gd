# Visuale girata col dito: la parte del gesto (porting della metà "input" di src/camuser.js). Conti puri, niente nodi:
# girano anche nei test senza schermo. L'angolo è uno "yaw" come in src/camfit.js: 0 = verso la porta avversaria,
# + = la telecamera guarda verso destra dello schermo, − = verso sinistra.
# La metà "telecamera" (ritorno dolce a 0, porta tenuta a schermo nell'area di tiro) è della vista
# (scripts/partita/camuser.gd, altro lavoro): qui solo quello che serve al gesto.
extends RefCounted

const SimMatchScript := preload("res://sim/match.gd")
const R := preload("res://sim/records.gd")

const CAM_USER_DEG_PER_SCREEN := 150.0         # dito trascinato per tutta la larghezza dello schermo = la visuale gira di tanto (gradi)
const CAM_USER_MAX := deg_to_rad(100.0)        # limite rispetto alla direzione d'attacco (rad)
const CAM_USER_START := 12.0                   # px in orizzontale prima che il gesto diventi rotazione (sotto è un tocco)
const CAM_USER_GRAB := -1.0                    # −1 = si "afferra" il campo: dito verso destra = la visuale guarda più a sinistra


## il pallone è fermo sulla bandierina per un calcio d'angolo (di chiunque): anche lì la visuale si gira col dito
static func corner_cam_on(m: SimMatchScript) -> bool:
	return m != null and m.phase == "restart" and m.restart != null and m.restart.type == "corner" and m.restart.sulPosto()


## rimessa laterale della squadra tm col battitore pronto sulla linea (Luis 2026-11-23): visuale alle spalle del
## battitore che si gira col dito, come nel calcio d'angolo (le rimesse della CPU no)
static func throw_cam_on(m: SimMatchScript, tm: int) -> bool:
	return m != null and m.phase == "restart" and m.restart != null and m.restart.type == "throw" and m.restart.team == tm and m.restart.sulPosto()


## punizione nostra col battitore pronto (Luis 2026-12-04, "dalle punizioni per girare la telecamera il sistema pensa
## che la voglio passare là e disegna una linea retta fino al tocco"): come nell'angolo e nella rimessa, dito vicino
## al battitore o al pallone = calcio disegnato, lontano = trascinando si gira la visuale (prima ogni dito disegnava
## dal pallone, dovunque si appoggiasse). Le punizioni della CPU no
static func freekick_cam_on(m: SimMatchScript, tm: int) -> bool:
	return m != null and m.phase == "restart" and m.restart != null and m.restart.type == "freekick" and m.restart.team == tm and m.restart.sulPosto()


## calcio d'inizio (di chiunque, Luis 2026-12-02 "calcio d'inizio deve avere telecamera ruotabile"): pallone fermo
## a centrocampo, la visuale si gira col dito (dal battitore nostro si disegna il passaggio)
static func kickoff_cam_on(m: SimMatchScript) -> bool:
	return m != null and m.phase == "restart" and m.restart != null and m.restart.type == "kickoff" and m.restart.scena == ""


## ripresa con la visuale che si gira col dito: calcio d'angolo (di chiunque), nostra rimessa, nostra punizione,
## calcio d'inizio
static func restart_cam_on(m: SimMatchScript, tm: int) -> bool:
	return corner_cam_on(m) or throw_cam_on(m, tm) or freekick_cam_on(m, tm) or kickoff_cam_on(m)


## in difesa (Luis 2026-12-02, "anche quando si difende voglio sia ruotabile"): gioco in corso e il possesso non è
## nostro (pallone agli avversari o libero non da un nostro passaggio). Il dito che parte di lato gira la visuale,
## quello tenuto fermo muove il controllato come prima (gesti.gd)
static func defense_cam_on(m: SimMatchScript, tm: int) -> bool:
	return m != null and m.phase == "play" and not possesso(m, tm)


## visuale che si può girare: calcio d'angolo, oppure rallenty (in gioco, pallone a un giocatore di tm, duello, fuga o area di tiro)
static func user_cam_on(m: SimMatchScript, tm: int) -> bool:
	if restart_cam_on(m, tm):
		return true
	if m == null or m.phase != "play":
		return false
	if m.headFor(tm): # colpo di testa controllato: come nel rallenty col pallone (Luis 2026-11-23)
		return true
	var c: R.Player = m.ball.owner
	if c == null or c.team != tm:
		return false
	return m.duelFor(tm) or m.fleeFor(tm) or m.inZone(tm)


## pallone nostro in gioco, anche fuori dal rallenty, mentre il portatore corre da solo (Luis 2026-11-24): dito
## lontano dal portatore = trascinando di lato si gira la visuale, senza rallentare il gioco
static func ball_cam_on(m: SimMatchScript, tm: int) -> bool:
	if m == null or m.phase != "play":
		return false
	var c: R.Player = m.ball.owner
	return c != null and c.team == tm


## la visuale si può girare col dito: rallenty, riprese e colpo di testa (user_cam_on) o pallone nostro in gioco
static func drag_cam_on(m: SimMatchScript, tm: int) -> bool:
	return user_cam_on(m, tm) or ball_cam_on(m, tm) or defense_cam_on(m, tm)


## possesso nostro in gioco: pallone a un nostro giocatore o nostro passaggio (non tiro) in volo
static func possesso(m: SimMatchScript, tm: int) -> bool:
	if m == null or m.phase != "play":
		return false
	var b: Object = m.ball
	if b.owner != null:
		return b.owner.team == tm
	return b.kick != null and b.kick.team == tm and b.kick.type != "shot"


## angolo mentre si trascina: parte da yaw0 e segue lo spostamento orizzontale dx (px) rispetto alla larghezza w (px)
static func drag_yaw(yaw0: float, dx: float, w: float) -> float:
	var k := deg_to_rad(CAM_USER_DEG_PER_SCREEN) / maxf(1.0, w)
	var lim := maxf(CAM_USER_MAX, absf(yaw0)) # già oltre (calcio d'inizio al contrario, camuser.gd): niente scatto
	return clampf(yaw0 + CAM_USER_GRAB * dx * k, -lim, lim)


## il dito si è spostato abbastanza, e più di lato che in verticale, per girare la visuale?
static func is_cam_drag(dx: float, dy: float) -> bool:
	return absf(dx) >= CAM_USER_START and absf(dx) > absf(dy)
