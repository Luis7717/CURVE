# Visuale girata dalla persona nel rallenty in attacco (duello, area di tiro) e nel calcio d'angolo: conti puri,
# porting di src/camuser.js (stessi nomi e numeri). L'angolo è uno "yaw" nello spazio orientato di camfit.gd:
# 0 = verso la porta avversaria, + = la telecamera guarda verso destra dello schermo, − = verso sinistra.
# Il gesto (dito che trascina) lo gestisce chi fa l'input: qui ci sono dragYaw e isCamDrag pronti da usare.
extends RefCounted

const CAM_USER_DEG_PER_SCREEN := 150.0         # dito per tutta la larghezza dello schermo = la visuale gira di tanto (gradi)
const CAM_USER_MAX := deg_to_rad(100.0)        # limite rispetto alla direzione d'attacco (rad)
const CAM_USER_START := 12.0                   # px in orizzontale prima che il gesto diventi rotazione (sotto è un tocco)
const CAM_USER_RETURN := 2.5                   # finito il rallenty l'angolo torna a 0 con questa velocità (1/s, tempo vero)
const CAM_USER_GRAB := -1.0                    # −1 = si "afferra" il campo (dito verso destra = la visuale guarda più a sinistra)
const CAM_USER_GOAL_YAW := deg_to_rad(40.0)    # area di tiro: oltre questo angolo la porta avversaria non si tiene più a schermo
const CAM_USER_GOAL_ISTERESI := deg_to_rad(8.0) # ... con questo margine prima di cambiare idea (Luis 2026-12-10: girando
#                                                 la visuale intorno a 40° la porta entrava e usciva e lo zoom andava avanti e indietro)
const CAM_USER_RETURN_DIF := 1.2               # in difesa, lasciato il dito, l'angolo torna a 0 più piano (1/s, Luis 2026-12-04)
const CAM_USER_PASS_HOLD := 4.0                # s veri: lasciato il pallone (passaggio a un compagno), la visuale girata resta
                                               # ancora tanto finché il possesso è nostro, poi torna dritta piano


## il pallone è fermo sulla bandierina per un calcio d'angolo (di chiunque): anche lì la visuale si gira col dito
static func corner_cam_on(m: Object) -> bool:
	return m != null and m.phase == "restart" and m.restart != null and m.restart.type == "corner" and m.restart.sulPosto()


## rimessa laterale della squadra tm col battitore pronto sulla linea (Luis 2026-11-23): visuale alle spalle del
## battitore che si gira col dito, come nel calcio d'angolo (le rimesse della CPU no)
static func throw_cam_on(m: Object, tm: int) -> bool:
	return m != null and m.phase == "restart" and m.restart != null and m.restart.type == "throw" and m.restart.team == tm and m.restart.sulPosto()


## punizione nostra col battitore pronto (Luis 2026-12-04, "dalle punizioni per girare la telecamera il sistema pensa
## che la voglio passare là e disegna una linea retta fino al tocco"): come nell'angolo e nella rimessa, dito vicino
## al battitore o al pallone = calcio disegnato, lontano = trascinando si gira la visuale (prima ogni dito disegnava
## dal pallone, dovunque si appoggiasse). Le punizioni della CPU no
static func freekick_cam_on(m: Object, tm: int) -> bool:
	return m != null and m.phase == "restart" and m.restart != null and m.restart.type == "freekick" and m.restart.team == tm and m.restart.sulPosto()


## calcio d'inizio (di chiunque, Luis 2026-12-02 "calcio d'inizio deve avere telecamera ruotabile"): pallone fermo
## a centrocampo, la visuale si gira col dito (dal battitore nostro si disegna il passaggio)
## Calcio d'inizio nostro: visuale al contrario (Luis 2026-12-15, report "calcio d'inizio la telecamera deve essere al
## contrario (la palla si passa indietro), dopo il primo passaggio la telecamera ruota lentamente e torna quella
## standard"): finché si aspetta il calcio la visuale va a KICKOFF_YAW (guarda verso la nostra metà), poi torna dritta
## con KICKOFF_RITORNO (vista.gd _yaw_inizio)
const KICKOFF_YAW := PI
const KICKOFF_GIRA := 4.0       # 1/s (tempo vero): quanto in fretta si gira al contrario
# Luis 2026-12-17, report "deve tornare dritta più velocemente, almeno del 30%": 1,3 invece di 0,9 = sotto i 10° in
# 2,2 s invece di 3,2 (30% di tempo in meno)
const KICKOFF_RITORNO := 1.3    # 1/s (tempo vero): dopo il calcio torna dritta

static func kickoff_mio(m: Object, tm: int) -> bool:
	return kickoff_cam_on(m) and m.restart.team == tm


## angolo dopo il calcio d'inizio: scende piano verso 0
static func kickoff_ritorno(yaw: float, rdt: float) -> float:
	var y := yaw * exp(-KICKOFF_RITORNO * maxf(0.0, rdt))
	return 0.0 if absf(y) < 1e-3 else y


static func kickoff_cam_on(m: Object) -> bool:
	return m != null and m.phase == "restart" and m.restart != null and m.restart.type == "kickoff" and m.restart.scena == ""


## ripresa con la visuale che si gira col dito: calcio d'angolo (di chiunque), nostra rimessa, nostra punizione,
## calcio d'inizio
static func restart_cam_on(m: Object, tm: int) -> bool:
	return corner_cam_on(m) or throw_cam_on(m, tm) or freekick_cam_on(m, tm) or kickoff_cam_on(m)


## in difesa (Luis 2026-12-02, "anche quando si difende voglio sia ruotabile"): gioco in corso e il possesso non è
## nostro (pallone agli avversari o libero non da un nostro passaggio). Il dito che parte di lato gira la visuale,
## quello tenuto fermo muove il controllato come prima (gesti.gd)
static func defense_cam_on(m: Object, tm: int) -> bool:
	return m != null and m.phase == "play" and not possesso(m, tm)


## visuale che si può girare: calcio d'angolo, oppure rallenty (gioco, pallone a un giocatore di tm, duello, fuga o area di tiro)
static func user_cam_on(m: Object, tm: int) -> bool:
	if restart_cam_on(m, tm):
		return true
	if m == null or m.phase != "play":
		return false
	if m.headFor(tm): # colpo di testa controllato: come nel rallenty col pallone (Luis 2026-11-23)
		return true
	var c: Object = m.ball.owner
	if c == null or c.team != tm:
		return false
	return m.duelFor(tm) or m.fleeFor(tm) or m.inZone(tm)


## pallone nostro in gioco, anche fuori dal rallenty, mentre il portatore corre da solo (Luis 2026-11-24): la visuale
## si gira col dito per guardarsi intorno e vedere subito il passaggio dopo; il gioco non rallenta
static func ball_cam_on(m: Object, tm: int) -> bool:
	if m == null or m.phase != "play":
		return false
	var c: Object = m.ball.owner
	return c != null and c.team == tm


## la visuale si può girare trascinando il dito lontano dal portatore: rallenty, riprese, colpo di testa, o semplicemente
## col pallone nostro in gioco
static func drag_cam_on(m: Object, tm: int) -> bool:
	return user_cam_on(m, tm) or ball_cam_on(m, tm) or defense_cam_on(m, tm)


## possesso nostro in gioco: pallone a un nostro giocatore o nostro passaggio (non tiro) in volo
static func possesso(m: Object, tm: int) -> bool:
	if m == null or m.phase != "play":
		return false
	var b: Object = m.ball
	if b.owner != null:
		return b.owner.team == tm
	return b.kick != null and b.kick.team == tm and b.kick.type != "shot"


## la visuale girata resta? same = il pallone ce l'ha ancora chi lo aveva quando si è girata la visuale (restano
## anche rallenty e riprese, come prima); dopo = secondi veri da quando quel portatore ha lasciato il pallone: finché
## il possesso è nostro (passaggio a un compagno) resta per CAM_USER_PASS_HOLD, così si vede il passaggio dopo
## dif = la visuale è stata girata in difesa o sul calcio d'inizio: sul calcio d'inizio resta finché non parte; in
## difesa no (Luis 2026-12-04: "in fase difensiva la visuale che sposto deve tornare dolcemente dritta"): lasciato il
## dito torna dritta piano (CAM_USER_RETURN_DIF, ritorno_yaw)
static func hold_yaw(m: Object, tm: int, same: bool, dopo: float, dif: bool = false) -> bool:
	if same and (user_cam_on(m, tm) or ball_cam_on(m, tm)):
		return true
	if dif and kickoff_cam_on(m):
		return true
	if dif and defense_cam_on(m, tm):
		return false
	return possesso(m, tm) and dopo < CAM_USER_PASS_HOLD


## angolo mentre si trascina: parte da yaw0 (angolo quando il dito si è appoggiato) e segue lo spostamento orizzontale
## dx (px) in proporzione alla larghezza dello schermo w (px), entro ±CAM_USER_MAX
static func drag_yaw(yaw0: float, dx: float, w: float) -> float:
	var k := deg_to_rad(CAM_USER_DEG_PER_SCREEN) / maxf(1.0, w)
	var lim := maxf(CAM_USER_MAX, absf(yaw0)) # già oltre (calcio d'inizio al contrario): niente scatto indietro
	return clampf(yaw0 + CAM_USER_GRAB * dx * k, -lim, lim)


## il dito si è spostato abbastanza, e più di lato che in verticale, per girare la visuale?
static func is_cam_drag(dx: float, dy: float) -> bool:
	return absf(dx) >= CAM_USER_START and absf(dx) > absf(dy)


## angolo a ogni fotogramma: nel rallenty (o mentre si disegna) resta quello scelto; fuori torna dolcemente a 0
## (rdt = tempo vero in secondi), e del tutto: al rallenty dopo si riparte dritti
static func relax_yaw(yaw: float, hold: bool, rdt: float, ritorno: float = CAM_USER_RETURN) -> float:
	if not is_finite(yaw): # sicurezza: un angolo NaN resterebbe per sempre (e la telecamera con lui)
		return 0.0
	if hold:
		return clampf(yaw, -CAM_USER_MAX, CAM_USER_MAX)
	var y := yaw * exp(-ritorno * maxf(0.0, rdt))
	return 0.0 if absf(y) < 1e-3 else y


## velocità del ritorno a dritta: più piano se la visuale è stata girata in difesa e si difende ancora
static func ritorno_yaw(m: Object, tm: int, dif: bool) -> float:
	return CAM_USER_RETURN_DIF if dif and defense_cam_on(m, tm) else CAM_USER_RETURN


## nell'area di tiro la porta avversaria resta a schermo solo con la visuale poco girata
static func keep_goal(zone: bool, yaw: float) -> bool:
	return zone and absf(yaw) <= CAM_USER_GOAL_YAW


## come keep_goal, ma con la scelta di prima: la porta esce oltre CAM_USER_GOAL_YAW + ISTERESI e rientra sotto
## CAM_USER_GOAL_YAW − ISTERESI
static func keep_goal_isteresi(prima: bool, zone: bool, yaw: float) -> bool:
	if not zone:
		return false
	return absf(yaw) <= CAM_USER_GOAL_YAW + (CAM_USER_GOAL_ISTERESI if prima else -CAM_USER_GOAL_ISTERESI)
