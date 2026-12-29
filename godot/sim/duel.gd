# Duello col difensore, dribbling, fuga con lo Scatto e calo delle statistiche per l'uso (porting di src/sim/duel.js).
extends "base.gd"

# Regolazioni (misurate con test/diag-flow.mjs e i test in test/unit/duel.test.mjs)
const DUEL_R := 7.0       # un avversario davanti più vicino di così al portatore apre il duello (m)
const DUEL_FRONT := 0.35  # "davanti": coseno minimo tra verso di corsa e direzione dell'avversario (~70°)
const DUEL_END_R := 9.5   # il duello si chiude ("lontano") se l'avversario si allontana oltre (m)
const DUEL_BEHIND := -0.2 # ... o se resta alle spalle (coseno sotto questo valore)
const DUEL_GUARD := 0.6   # per questo tempo di partita il difensore del duello non può rubare palla (s)
const DUEL_MAX := 2.5     # durata massima del duello (s)
const DUEL_CD := 1.0      # dopo la fine, lo stesso portatore non apre un nuovo duello per questo tempo (s)
const DRIB_BASE := 0.5    # probabilità di riuscita a pari dribbling e difesa
const DRIB_SKILL := 1.2   # quanto pesa la differenza dribbling - difesa (per punto / 100)
const DRIB_MIN := 0.15    # limiti della probabilità di riuscita
const DRIB_MAX := 0.85
# con "rifiniture" (Luis 2026-12-11, "agilità usala anche per i dribbling... deve scontrarsi con il contrasto
# dell'avversario, miscela bene le 2 cose"): chi dribbla vale Dribbling × DRIB_DRB_K + Agilità × DRIB_AGI_K, contro il
# Contrasto di chi difende (dribbleSkill)
const DRIB_DRB_K := 0.7
const DRIB_AGI_K := 0.3
# riuscita minima dei dribbling della persona (Luis 2026-12-20, report "Il dribling fallisce troppo spesso",
# "Miglioralo": Dribbling e Agilità 94 contro Contrasto 87 riusciva il 58%): da DRIB_FLOOR_DA di bravura (dribbleSkill)
# il minimo sale fino a DRIB_FLOOR a DRIB_FLOOR_A; la CPU resta com'era
const DRIB_FLOOR := 0.7
const DRIB_FLOOR_DA := 70.0
const DRIB_FLOOR_A := 85.0
const DRIB_STUN := 0.8    # dribbling riuscito: il difensore resta sbilanciato (fermo) per questo tempo da quando il portatore lo raggiunge (s)
const DRIB_REACH := 1.0   # ... "raggiunto" = portatore arrivato a questa distanza dal difensore (m)
const DRIB_BEAT := 1.2    # finito lo sbilanciamento, il difensore saltato resta ancora "saltato" per questo tempo (s;
                          # sbilanciato + saltato = 2 s, quanto il giochetto più lungo della grafica, l'arcobaleno):
const DRIB_BEAT_SPD := 0.5 # ... corre a questa frazione della velocità, non contrasta chi l'ha saltato e non gli riapre il duello
const DRIB_PROTECT := 0.35 # ... e il portatore non può essere contrastato da nessuno per questo tempo (s)
const DRIB_PAST := 3.0    # il portatore punta a questa distanza oltre il difensore (m)
const DRIB_SIDE := 2.5    # ... spostato di lato di tanto (m)
const DRIB_WIDE := 1.5    # ... ma di più se serve per passare accanto al difensore ad almeno tanto di lato (m; da vicino
                          # la linea dritta verso il punto oltre gli passava addosso)
const DRIB_STEAL_R := 2.0 # dribbling fallito: entro questa distanza il difensore può prendere il pallone (m)
const DRIB_STEAL := 0.6   # ... e lo prende con questa probabilità (altrimenti lo devia)
const DRIB_CD := 1.2      # tempo tra due tentativi di dribbling dello stesso giocatore (s)
const AI_DRIB_R := 3.2    # l'IA tenta il dribbling solo con l'avversario davanti entro questa distanza (m)
const AI_DRIB_TRY := 0.22 # probabilità di tentare a pari dribbling e difesa (cresce col vantaggio)
const WEAR_DRI := 0.03    # ogni dribbling riuscito: -3% di dribbling, fino all'80%
const WEAR_DRI_MIN := 0.8
const ZONE_DIST := 20.0   # negli ultimi metri prima della porta avversaria: area di tiro (rallenty, si può passare)
const WEAR_TES := 0.02    # ogni colpo di testa vinto: -2% di colpi di testa, fino all'85%
const WEAR_TES_MIN := 0.85
# Davanti o dietro "per linee" (Luis 2026-11-21): si divide il campo in linee parallele alle linee di porta. L'avversario
# è davanti solo se sta su una linea più avanti (verso la porta avversaria) di almeno LEVEL_TOL; altrimenti è alla pari o
# dietro. Davanti = duello (Dribbling o passaggio disegnato); alla pari o dietro = fuga (Scatto o passaggio disegnato).
const LEVEL_TOL := 0.5    # "alla pari": fino a tanto più avanti del portatore conta ancora come stessa linea (m)
const FLEE_R := 4.0       # avversario alla pari o dietro più vicino di così al portatore apre la fuga (m)
const FLEE_END_R := 7.0   # la fuga si chiude se l'avversario si allontana oltre (m)
const FLEE_MAX := 2.5     # durata massima della fuga (s)
const FLEE_CD := 1.5      # dopo la fine, lo stesso portatore non apre una nuova fuga per questo tempo (s)
const BURST_T := 1.2      # Scatto: per questo tempo il portatore corre più veloce (s)
const BURST_SPD := 1.15   # ... di questo fattore (sopra lo scatto normale)
const BURST_SHAKE := 0.6  # ... e l'avversario resta indietro: corre piano e non lo contrasta per questo tempo (s)
const BURST_RUN := 14.0   # ... poi il portatore prosegue dritto fino a questa distanza (m)
const BURST_FWD_MIN := 0.5 # con portaAuto e rifiniture: corsa meno in avanti di così (coseno) = lo Scatto va in avanti in diagonale ...
const BURST_LOOK := 10.0  # con rifiniture, per la persona: strada dello Scatto guardata fin qui (m) ...
const BURST_LIBERO_OK := 5.0 # ... libera se nessun avversario sta più vicino di tanto alla linea (m) ...
const BURST_GIRO_PEN := 2.0 # ... e a parità meglio poco girato (m di strada libera per unità di seno)
const BURST_ROT := [[1.0, 0.0], [0.9396926, 0.3420201], [0.9396926, -0.3420201], [0.7660444, 0.6427876], [0.7660444, -0.6427876]]
const BURST_SIDE := 0.6    # ... con tanto di lato per metro in avanti (~31°), lontano dall'avversario
# Dopo lo Scatto (Luis 2026-11-23: "dopo lo scatto il giocatore si blocca"): con portaAuto e rifiniture la corsa dritta
# dura quanto lo scatto (non BURST_T + 1 s fino a fermarsi sulla meta), poi il portatore torna subito alla guida
# automatica secondo lo stile; e la fuga non si riapre per BURST_FLEE_CD s di partita (prima tornava dopo FLEE_CD,
# quando il portatore fermo sulla meta veniva ripreso, e il rallenty lo lasciava lì).
const BURST_FLEE_CD := 3.5
# Luis 2026-12-04: "dopo uno scatto il giocatore viene facilmente raggiunto di nuovo dagli avversari, ci sta che lo
# raggiungano ma non così in fretta... fallo continuare ad una velocità leggermente superiore". Finito lo scatto la
# guida automatica tornava subito all'andatura normale (AUTO_SPD) e, con l'avversario di nuovo vicino, a quella di chi
# protegge palla (AUTO_SPD_SHIELD, anche di lato o indietro): veniva ripreso in un attimo. Ora per BURST_T +
# SCATTO_SLANCIO s (p.dopoScatto, solo portaAuto e rifiniture) dopo lo scatto corre con l'andatura che scende piano
# da SCATTO_DOPO_SPD (piena, senza scatto) ad AUTO_SPD e senza mettersi a proteggere palla (ai.gd humanCarrierAuto)
const SCATTO_SLANCIO := 2.5
const SCATTO_DOPO_SPD := 1.0
# Avversario davanti ma decentrato (Luis 2026-12-01: "se il difensore non mi sbarra la strada vorrei avere lo scatto per
# passarlo", con "rifiniture"): poco più avanti (fino a SCATTO_AVANTI per linee) e fuori dalla linea di corsa di almeno
# SCATTO_LATO (anche dove sarà fra SCATTO_ANTICIPO s, se si sposta per chiudere) = fuga con lo Scatto, non duello.
const SCATTO_AVANTI := 2.5
const SCATTO_LATO := 1.6
const SCATTO_ANTICIPO := 0.25
# ... e lo Scatto (con "rifiniture") si allunga il pallone col primo tocco: parte avanti più veloce del portatore di
# ALLUNGO_V m/s e lui non lo può riprendere per ALLUNGO_T s: chi sta subito dietro il difensore saltato può rubarlo.
const ALLUNGO_V := 3.0
# ... e (Luis 2026-12-02, "il controllo palla voglio che determina quanto un giocatore si allunga il pallone in uno
# scatto") quel di più dipende dal Controllo palla (`ctl`): ALLUNGO_V a ALLUNGO_CTL0, ALLUNGO_CTL_K m/s in meno per
# punto sopra (in più sotto), tra ALLUNGO_V_MIN e ALLUNGO_V_MAX (ctl 95 ≈ 1,25 m/s, ctl 45 ≈ 3,75 m/s)
const ALLUNGO_CTL0 := 60.0
const ALLUNGO_CTL_K := 0.05
const ALLUNGO_V_MIN := 1.0
const ALLUNGO_V_MAX := 4.5
const ALLUNGO_T := 0.3
const ALLUNGO_MIRA := 0.3   # ... e corre verso dove sarà il pallone fra tanto (s)
const ALLUNGO_CORSA := 1.22 # = 1 + SPRINT_BONUS di motion.gd: il portatore nello Scatto corre di scatto
const DRIB_CARRY := 6.0     # dopo il giochetto (portaAuto) la corsa punta così più avanti, per non frenare (m)
# ... e per tanto (s) dopo lo scatto la guida automatica non rallenta ad aspettare i compagni (finito lo slancio
# scendeva a ~3,7 m/s e sembrava fermarsi, Luis 2026-11-25 "sembra ancora che si fermi"); pressato protegge palla
const DRIB_SLANCIO := 2.5
# Rallenty scaduto (userCalm: il gioco lo chiama dopo 10 s veri senza linea né tasto): per lo stesso portatore duello e
# fuga non si riaprono per tanto tempo di partita (s); l'area di tiro, se è scaduta lì, finché non perde il pallone.
const CALM_CD := 4.0
# Dribbling prenotato (Luis 2026-11-21: "il dribbling lo deve fare vicino all'avversario"): il tasto non decide subito,
# il portatore corre verso il difensore puntando il lato scelto e il dribbling vero scatta solo quando gli arriva vicino.
const DRIB_NEAR := 2.0    # il dribbling prenotato scatta quando il portatore arriva a questa distanza dal difensore (m)
const DRIB_BOOK_MAX := 1.2 # ... o comunque dopo questo tempo di partita dal tocco, anche se non si è avvicinato (s)
const DRIB_AIM := 1.2     # ... intanto corre verso il difensore puntando un punto spostato di tanto dal lato scelto (m)
const SIDE_LEAN := 1.5    # scelta del lato: peso dello sbilanciamento del difensore rispetto alla linea di corsa (per m)
const SIDE_LEAN_T := 0.3  # ... in cui conta anche dove sta andando il difensore (velocità di lato per questo tempo, s)
const SIDE_FREE := 0.25   # ... peso dello spazio libero da altri avversari oltre il difensore (per m)
const SIDE_FREE_MAX := 8.0 # ... spazio contato fino a tanto (m)
const SIDE_EDGE := 8.0    # ... entro tanto dalla linea laterale si va sempre verso il centro (m)
# Giochetto del dribbling prenotato riuscito (Luis 2026-11-24: "falli vedere bene"), solo con "rifiniture" e solo per
# il tasto della persona: invece di partire subito di corsa oltre il difensore, il portatore rallenta col pallone al
# piede, sposta peso e pallone dal lato opposto (la finta: il difensore si sbilancia da quella parte) e dopo
# DRIB_SHOW_T cambia direzione e scatta dal lato scelto (la corsa di prima). L'esito è già deciso: stessa probabilità.
const DRIB_SHOW_T := 0.35   # durata del giochetto prima dello scatto (s di partita)
# Luis 2026-11-26: "il portatore si ferma sul posto prima del giochetto: deve arrivare in corsa e farlo mantenendo lo
# slancio (rallenta, non si pianta)". Era 2,5 m/s con frenata 24 m/s²: ora rallenta dolce e continua ad avanzare (il
# difensore, tenuto a distanza da dribGap, indietreggia davanti a lui)
const DRIB_SHOW_V := 4.2    # ... il portatore va a questa velocità (m/s; × `vel` del giochetto) ...
const DRIB_SHOW_DEC := 10.0 # ... rallentando così (m/s²)
const DRIB_KO_V := 2.5      # fallito: della corsa verso il difensore resta al massimo tanto (non gli finisce addosso)
const DRIB_LEAN_V := 1.2    # il difensore si sbilancia verso la finta a questa velocità (m/s), poi resta fermo
# Giochetti veri (Luis 2026-11-26, skill.gd): il giochetto lo sceglie il motore (skillRng, non rnd()) e ognuno dura il
# suo tempo prima dello scatto (evento 'dribble': skill, show). I due corpi a schermo si compenetravano (il difensore
# arrivava di corsa addosso al portatore, nel fallito sembravano un corpo solo; le figure sono grandi 1,25 volte): dal
# dribbling prenotato in poi (deciso l'esito: il numero casuale è lo stesso di prima) il difensore resta ad almeno una
# certa distanza dal portatore: viene spostato lui (indietreggia), mai il portatore, e non gli corre addosso.
const DRIB_GAP := 2.6       # distanza minima tra i centri durante il giochetto (m) ...
const DRIB_GAP_GO := 1.9    # ... e dopo lo scatto, mentre il portatore gli passa accanto
const DRIB_GAP_KO_R := 2.3  # fallito: il portatore cade in avanti, il difensore affonda col piede
const DRIB_GAP_RATE := 9.0  # la sovrapposizione si toglie così in fretta (frazione per s)
const DRIB_GAP_OK := 0.9    # riuscito: dura il giochetto più tanto (s, il sorpasso)
const DRIB_GAP_KO := 0.9    # fallito: dura tanto (s, contrasto e caduta)
# Tunnel e pallonetti (Luis 2026-11-26: "la palla torna magneticamente al mio: deve essere naturale, è lui che va a
# prenderla"): il pallone che si vede (ball.finto) parte dritto con la fisica del pallone vero (attrito, gravità,
# rimbalzo: C.ballPhys) e il portatore gli corre dietro girando intorno al difensore (dribChaseStep). Per le regole
# il pallone resta suo (nessun numero casuale, esito già deciso).
const DRIB_CHASE_LAT := 2.5   # gira intorno al difensore passando a tanto di lato (m)
const DRIB_CHASE_GAP := 1.5   # ... e i due corpi restano staccati almeno tanto (m)
const DRIB_CHASE_R := 0.55    # il pallone è ripreso quando quello ai suoi piedi arriva a tanto da quello che si vede (m) ...
const DRIB_CHASE_H := 0.75    # ... e quello è più basso di tanto (m: lo controlla sul rimbalzo)
const DRIB_CHASE_MAX := 2.8   # sicurezza: dopo tanto dal lancio il pallone torna comunque ai suoi piedi (s)
const DRIB_CHASE_VMIN := 2.6  # sotto il pallonetto non va più piano di così (m/s)
const DRIB_CHASE_STUN := 1.3  # il difensore resta sbilanciato tanto dallo scatto (s)
const DRIB_KO_STUN := 0.6   # fallito: il portatore resta fermo tanto (cade su un ginocchio e si rialza; senza: 0,35 s)


func duelFor(tm: int) -> bool:
	return duel != null and duel.team == tm


# la squadra T ha toccato Dribbling e il portatore sta andando verso il difensore (il tasto non serve più)
func dribBooked(tm: int) -> bool:
	return duel != null and duel.team == tm and duel.side != 0.0


# area di tiro: il portatore controllato della squadra umana T è negli ultimi ZONE_DIST m prima della porta avversaria
func inZone(tm: int) -> bool:
	var c := ball.owner
	if c == null or c.team != tm or not human[tm] or ctrl[tm] != c or phase != "play" or c.state != "play":
		return false
	if calmZone[tm] and calmP[tm] == c:
		return false # rallenty dell'area di tiro scaduto per questo portatore (userCalm)
	return zoneDist(c) <= ZONE_DIST


# metri tra il portatore c e la linea della porta che attacca
func zoneDist(c: R.Player) -> float:
	return HL - c.y if c.team == 0 else c.y + HL


# rallenty scaduto per il portatore c (userCalm): duello e fuga non si riaprono ancora
func calmed(c: R.Player) -> bool:
	return calmP[c.team] == c and calmT[c.team] > 0.0


# passo del "rallenty scaduto": finisce quando il portatore perde il pallone (il tempo di CALM_CD scorre a parte)
func updateCalm(dt: float) -> void:
	for tm in 2:
		if calmP[tm] == null:
			continue
		calmT[tm] -= dt
		if ball.owner != calmP[tm]:
			calmP[tm] = null
			calmT[tm] = 0.0
			calmZone[tm] = false


# si può passare (duello col difensore, fuga o area di tiro)
func passFor(tm: int) -> bool:
	return duelFor(tm) or fleeFor(tm) or inZone(tm)


# il difensore del duello non può ancora rubare palla
func duelGuard(o: R.Player) -> bool:
	var d := duel
	return d != null and d.o == o and d.t < DUEL_GUARD


# o è stato saltato col dribbling da c e non si è ancora ripreso: non può contrastarlo né riaprirgli il duello
func beaten(o: R.Player, c: R.Player) -> bool:
	return o.beat > 0.0 and o.beatBy == c


# verso di corsa del portatore (fermo: verso cui guarda)
func runDir(c: R.Player) -> PackedFloat64Array:
	var v: float = C.hyp(c.vx, c.vy)
	return PackedFloat64Array([c.vx / v, c.vy / v]) if v > 1.5 else PackedFloat64Array([c.fx, c.fy])


func frontDot(c: R.Player, o: R.Player) -> float:
	var rd := runDir(c)
	var dx: float = o.x - c.x
	var dy: float = o.y - c.y
	var d: float = C.orf(C.hyp(dx, dy), 1.0)
	return (dx * rd[0] + dy * rd[1]) / d


# o sta su una linea più avanti di c (verso la porta che attacca c) di almeno LEVEL_TOL
func aheadLine(c: R.Player, o: R.Player) -> bool:
	return (o.y - c.y) * (1.0 if c.team == 0 else -1.0) > LEVEL_TOL


# o sbarra la strada a c: più avanti per linee e (con "rifiniture") non decentrato rispetto alla corsa di c. Se o è
# poco più avanti ma fuori dalla linea di corsa, per la persona è una fuga (Scatto), non un duello.
func sbarra(c: R.Player, o: R.Player) -> bool:
	if not aheadLine(c, o):
		return false
	if not rifiniture:
		return true
	var dir: float = 1.0 if c.team == 0 else -1.0
	if (o.y - c.y) * dir > SCATTO_AVANTI:
		return true
	var rd := runDir(c)
	var lat: float = absf((o.x - c.x) * rd[1] - (o.y - c.y) * rd[0])
	var lat2: float = absf((o.x + o.vx * SCATTO_ANTICIPO - c.x) * rd[1] - (o.y + o.vy * SCATTO_ANTICIPO - c.y) * rd[0])
	return minf(lat, lat2) < SCATTO_LATO


# avversario più vicino davanti al portatore entro `Rr` (lines: anche più avanti "per linee", per il duello della persona)
func frontOpp(c: R.Player, Rr: float, lines: bool = false) -> R.Player:
	var best: R.Player = null
	var bd: float = Rr
	for o: R.Player in players:
		if o.team == c.team or o.off or o.stun > 0.0 or beaten(o, c) or (o.state != "play" and o.state != "prep"):
			continue
		var d: float = C.hyp(o.x - c.x, o.y - c.y)
		if d < bd and frontDot(c, o) > DUEL_FRONT and (not lines or sbarra(c, o)):
			bd = d
			best = o
	return best


# c sta facendo il giochetto del dribbling o sta inseguendo il pallone staccato (tunnel, pallonetti): niente duello né
# fuga nuovi finché non ha finito (il rallenty a metà inseguimento lo lasciava fermo col pallone ancora lontano)
func dribBusy(c: R.Player) -> bool:
	return (dribShow != null and dribShow.p == c) or (dribChase != null and dribChase.p == c)


# apre e chiude il duello del portatore della squadra umana (chiamato a ogni passo prima dei contrasti)
func updateDuel(dt: float) -> void:
	for tm in 2:
		if duelCd[tm] > 0.0:
			duelCd[tm] -= dt
	var b := ball
	var d := duel
	if d != null:
		d.t += dt
		var why := ""
		if phase != "play":
			why = "gioco fermo"
		elif b.owner != d.p:
			why = "passaggio" if (b.owner == null and b.kick != null and b.kick.kicker == d.p) else "palla persa"
		elif d.o.off or C.hyp(d.o.x - d.p.x, d.o.y - d.p.y) > DUEL_END_R or frontDot(d.p, d.o) < DUEL_BEHIND or not (aheadLine(d.p, d.o) if d.side != 0.0 else sbarra(d.p, d.o)):
			why = "lontano"
		elif d.t >= DUEL_MAX and d.side == 0.0: # col dribbling prenotato decide DRIB_BOOK_MAX
			why = "tempo"
		if why != "":
			endDuel(why) # anche la prenotazione del dribbling finisce qui (palla persa, difensore lontano, ...)
		elif d.side != 0.0:
			dribBookStep(d, dt)
		return
	if phase != "play":
		return
	var c := b.owner
	if c == null or not human[c.team] or ctrl[c.team] != c or c.state != "play":
		return
	if duelCd[c.team] > 0.0 and duelCdP[c.team] == c:
		return
	if calmed(c) or dribBusy(c):
		return # (giochetto del dribbling in corso: niente duello nuovo finché non è passato)
	var o := frontOpp(c, DUEL_R, true)
	if o == null:
		return
	if rifiniture:
		# un avversario decentrato più vicino di chi sbarra la strada più avanti: prima si passa lui con lo Scatto
		var f := sideOpp(c, FLEE_R)
		if f != null and C.hyp(f.x - c.x, f.y - c.y) < C.hyp(o.x - c.x, o.y - c.y):
			return
	duel = R.Duel.new()
	duel.team = c.team
	duel.p = c
	duel.o = o
	duel.t = 0.0
	duel.side = 0.0 # 0 = niente dribbling prenotato, ±1 = prenotato da quel lato (bt = tempo dal tocco)
	duel.bt = 0.0
	ev("duel_start", {"p": c, "o": o})


func endDuel(reason: String) -> void:
	var d := duel
	if d == null:
		return
	duel = null
	duelCd[d.team] = DUEL_CD
	duelCdP[d.team] = d.p
	ev("duel_end", {"p": d.p, "o": d.o, "reason": reason})


func fleeFor(tm: int) -> bool:
	return flee != null and flee.team == tm


# avversario più vicino alla pari o dietro il portatore (per linee) entro `Rr`
func sideOpp(c: R.Player, Rr: float) -> R.Player:
	var best: R.Player = null
	var bd: float = INF
	for o: R.Player in players:
		if o.team == c.team or o.off or o.stun > 0.0 or beaten(o, c) or o.state != "play":
			continue
		var d: float = C.hyp(o.x - c.x, o.y - c.y)
		# avversario davanti ma decentrato (con "rifiniture"): lo Scatto si apre da dove si sarebbe aperto il duello
		var r: float = maxf(Rr, DUEL_R) if (rifiniture and aheadLine(c, o)) else Rr
		if d < minf(bd, r) and not sbarra(c, o):
			bd = d
			best = o
	return best


# apre e chiude la fuga del portatore della squadra umana (dopo updateDuel: il duello ha la precedenza)
func updateFlee(dt: float) -> void:
	for tm in 2:
		if fleeCd[tm] > 0.0:
			fleeCd[tm] -= dt
	var b := ball
	var f := flee
	if f != null:
		f.t += dt
		var why := ""
		if phase != "play":
			why = "gioco fermo"
		elif b.owner != f.p:
			why = "passaggio" if (b.owner == null and b.kick != null and b.kick.kicker == f.p) else "palla persa"
		elif duel != null:
			why = "duello"
		elif f.o.off or f.o.stun > 0.0 or C.hyp(f.o.x - f.p.x, f.o.y - f.p.y) > FLEE_END_R or sbarra(f.p, f.o):
			why = "lontano"
		elif f.t >= FLEE_MAX:
			why = "tempo"
		if why != "":
			endFlee(why)
		return
	if phase != "play" or duel != null:
		return
	var c := b.owner
	if c == null or not human[c.team] or ctrl[c.team] != c or c.state != "play" or c.burst > 0.0:
		return
	if (fleeCd[c.team] > 0.0 and fleeCdP[c.team] == c) or calmed(c) or dribBusy(c):
		return
	var o := sideOpp(c, FLEE_R)
	if o == null:
		return
	flee = R.Duel.new()
	flee.team = c.team
	flee.p = c
	flee.o = o
	flee.t = 0.0
	ev("flee_start", {"p": c, "o": o})


func endFlee(reason: String) -> void:
	var f := flee
	if f == null:
		return
	flee = null
	fleeCd[f.team] = FLEE_CD
	fleeCdP[f.team] = f.p
	ev("flee_end", {"p": f.p, "o": f.o, "reason": reason})


# Scatto: il portatore si stacca dall'avversario e prosegue dritto nel verso di corsa
func burst(p: R.Player, o: R.Player) -> void:
	var tm := p.team
	var rd := burstDir(p, o)
	if rifiniture and human[tm]:
		rd = burstLibero(p, o, rd)
	var rx: float = rd[0]
	var ry: float = rd[1]
	var tx: float = C.clamp_(p.x + rx * BURST_RUN, -HW + 1.0, HW - 1.0)
	var ty: float = C.clamp_(p.y + ry * BURST_RUN, -HL + 1.0, HL - 1.0)
	var sp: float = vmax(p)
	var auto: bool = portaAuto and rifiniture and human[tm]
	p.burst = BURST_T
	p.fx = rx
	p.fy = ry
	if p.vx * rx + p.vy * ry < sp: # parte subito, senza la rincorsa
		p.vx = rx * sp
		p.vy = ry * sp
	if o != null and o.state == "play":
		o.beat = maxf(o.beat, BURST_SHAKE)
		o.beatBy = p
	if human[tm] and ctrl[tm] == p:
		var mv := R.Move.new()
		mv.x = tx
		mv.y = ty
		mv.ttl = BURST_T if auto else BURST_T + 1.0 # portaAuto: finito lo scatto riprende subito la guida automatica
		mv.held = false
		mv.sprint = true
		move[tm] = mv
	if auto:
		p.aiT = 0.0 # la guida automatica, ripresa, sceglie subito una direzione nuova (non quella di prima dello scatto)
		p.dopoScatto = BURST_T + SCATTO_SLANCIO
	if rifiniture and ball.owner == p:
		allungo(p, o, rx, ry)
	ev("burst", {"p": p, "o": o})


# primo tocco dello Scatto (con "rifiniture"): il pallone parte avanti nel verso dello scatto, più veloce del portatore;
# lui lo riprende correndo (non prima di ALLUNGO_T), il difensore saltato no (BURST_SHAKE), gli altri sì
func allungo(p: R.Player, o: R.Player, rx: float, ry: float) -> void:
	var b := ball
	var v: float = vmax(p) * BURST_SPD * ALLUNGO_CORSA + allungoV(p)
	b.owner = null
	b.vx = rx * v
	b.vy = ry * v
	b.vh = 0.0
	b.h = 0.0
	b.ct = 0.0
	b.shot = null
	b.kick = R.Kick.make(p.team, p, "allungo", 0.0, [], true)
	b.kick.x0 = b.x
	b.kick.y0 = b.y
	if b.last != p:
		b.prev = b.last
		b.last = p
	if o != null:
		b.noP = o
		b.noT = BURST_SHAKE


# quanto il pallone dello Scatto va più veloce del portatore (m/s): meno col Controllo palla alto
func allungoV(p: R.Player) -> float:
	var ctl: float = p.st.sv("ctl") if p.st != null else ALLUNGO_CTL0
	return C.clamp_(ALLUNGO_V + (ALLUNGO_CTL0 - ctl) * ALLUNGO_CTL_K, ALLUNGO_V_MIN, ALLUNGO_V_MAX)


# finché il pallone allungato dallo Scatto è libero, chi l'ha toccato ci corre sopra di scatto (dopo il pensiero dell'IA)
func allungoStep() -> void:
	var b := ball
	var k := b.kick
	if b.owner != null or k == null or k.type != "allungo" or phase != "play":
		return
	var p := k.kicker
	if p == null or p.off or p.state != "play" or p.stun > 0.0:
		return
	p.tx = b.x + b.vx * ALLUNGO_MIRA
	p.ty = b.y + b.vy * ALLUNGO_MIRA
	p.sprint = true
	p.spdF = 1.0
	p.aiT = maxf(p.aiT, 0.2)


# Verso dello Scatto: quello di corsa. Col portatore umano automatico (portaAuto, con "rifiniture") che protegge palla, si correva
# spesso di lato o all'indietro (1 Scatto su 4 verso la propria porta, controllo del gameplay 2026-11-23): lì si
# scatta in avanti in diagonale, lontano dall'avversario (verso il centro vicino alla linea laterale).
func burstDir(p: R.Player, o: R.Player) -> PackedFloat64Array:
	var rd := runDir(p)
	var dir: float = -1.0 if p.team else 1.0
	if not (portaAuto and rifiniture) or not human[p.team] or rd[1] * dir >= BURST_FWD_MIN:
		return rd
	var side: float = C.sign_(p.x - o.x) if (o != null and absf(p.x - o.x) > 0.3) else -C.sign_(p.x)
	if absf(p.x) > HW - SIDE_EDGE:
		side = -C.sign_(p.x)
	var bx: float = side * BURST_SIDE
	var n: float = C.hyp(bx, 1.0)
	return PackedFloat64Array([bx / n, dir / n])


# Report di Luis 2026-12-21 ("aveva tanto spazio, come mai è finito contro l'avversario?"): lo Scatto andava dritto e
# un altro avversario più avanti sulla linea prendeva il pallone allungato. Tra il verso di corsa e i versi girati di
# 20° e 40° (coseni e seni fissi, niente sin/cos: partite uguali su ogni telefono) sceglie quello con la strada più
# libera per BURST_LOOK m (avversari tranne quello saltato), un po' meno girato a parità; dritto se è già libero
func burstLibero(p: R.Player, o: R.Player, rd: PackedFloat64Array) -> PackedFloat64Array:
	var best := rd
	var bs: float = -1e9
	for k in BURST_ROT.size():
		var cs: float = BURST_ROT[k][0]
		var sn: float = BURST_ROT[k][1]
		var dx: float = rd[0] * cs - rd[1] * sn
		var dy: float = rd[0] * sn + rd[1] * cs
		if absf(p.x + dx * BURST_LOOK) > HW - 1.0 or absf(p.y + dy * BURST_LOOK) > HL - 1.0:
			continue
		var libero: float = BURST_LIBERO_OK
		for q: R.Player in players:
			if q.team == p.team or q == o or q.off:
				continue
			var t: float = C.clamp_((q.x - p.x) * dx + (q.y - p.y) * dy, 0.0, BURST_LOOK)
			libero = minf(libero, C.hyp(q.x - p.x - dx * t, q.y - p.y - dy * t))
		var sc: float = libero - BURST_GIRO_PEN * absf(sn)
		if k == 0 and libero >= BURST_LIBERO_OK:
			return rd
		if sc > bs:
			bs = sc
			best = PackedFloat64Array([dx, dy])
	return best


# Lato del dribbling di p su o: +1 = alla sinistra di p (guardando il difensore), -1 = alla destra. Dalla parte opposta
# allo sbilanciamento del difensore rispetto alla linea di corsa, verso lo spazio libero da altri avversari, e verso il
# centro se si è vicini alla linea laterale. Niente numeri casuali: a parità vince la sinistra.
func dribSide(p: R.Player, o: R.Player) -> float:
	var rd := runDir(p)
	var rx: float = rd[0]
	var ry: float = rd[1]
	var dx: float = o.x - p.x
	var dy: float = o.y - p.y
	var d: float = C.orf(C.hyp(dx, dy), 1.0)
	var ux: float = dx / d
	var uy: float = dy / d
	# > 0: il difensore sta (o si sposta) a sinistra della linea di corsa del portatore
	var lean: float = (dx * -ry + dy * rx) + (o.vx * -ry + o.vy * rx) * SIDE_LEAN_T
	var best: float = 1.0
	var bs: float = -1e9
	for s: float in [1.0, -1.0]:
		var nx: float = -uy * s
		var ny: float = ux * s
		var qx: float = o.x + ux * DRIB_PAST + nx * DRIB_SIDE
		var qy: float = o.y + uy * DRIB_PAST + ny * DRIB_SIDE
		var free: float = SIDE_FREE_MAX
		for q: R.Player in players:
			if q.team != p.team and q != o and not q.off:
				free = minf(free, C.hyp(q.x - qx, q.y - qy))
		var sc: float = -s * lean * SIDE_LEAN + free * SIDE_FREE
		if absf(p.x) > HW - SIDE_EDGE and nx * p.x > 0.0:
			sc -= 100.0 # verso la linea laterale vicina: mai
		if sc > bs:
			bs = sc
			best = s
	return best


# dribbling prenotato dal tasto (d = duello con d.side scelto): il portatore corre verso il difensore puntando il lato
# scelto; arrivato a DRIB_NEAR (o passato DRIB_BOOK_MAX) parte il dribbling vero. Chiamato a ogni passo da updateDuel.
func dribBookStep(d: R.Duel, dt: float) -> void:
	var p := d.p
	var o := d.o
	var tm := d.team
	d.bt += dt
	var dx: float = o.x - p.x
	var dy: float = o.y - p.y
	var dist: float = C.hyp(dx, dy)
	if dist <= DRIB_NEAR or d.bt >= DRIB_BOOK_MAX:
		dribble(p, o, d.side)
		return
	var ux: float = dx / C.orf(dist, 1.0)
	var uy: float = dy / C.orf(dist, 1.0)
	var x: float = C.clamp_(o.x - uy * d.side * DRIB_AIM, -HW + 0.5, HW - 0.5)
	var y: float = C.clamp_(o.y + ux * d.side * DRIB_AIM, -HL + 0.5, HL - 0.5)
	if human[tm] and ctrl[tm] == p:
		var mv := R.Move.new()
		mv.x = x
		mv.y = y
		mv.ttl = 0.3
		mv.held = false
		mv.sprint = true
		move[tm] = mv


func dribbleChance(p: R.Player, o: R.Player) -> float:
	var sk: float = dribbleSkill(p)
	var ch: float = C.clamp_(DRIB_BASE + DRIB_SKILL * (sk - o.st.sv("ctr")) / 100.0, DRIB_MIN, DRIB_MAX)
	if rifiniture and human[p.team]:
		ch = maxf(ch, DRIB_FLOOR * C.clamp_((sk - DRIB_FLOOR_DA) / (DRIB_FLOOR_A - DRIB_FLOOR_DA), 0.0, 1.0))
	return ch


## bravura nel dribbling di p: Dribbling (senza "rifiniture") o Dribbling + Agilità mescolati (DRIB_DRB_K, DRIB_AGI_K)
func dribbleSkill(p: R.Player) -> float:
	if not rifiniture:
		return p.st.sv("drb")
	return p.st.sv("drb") * DRIB_DRB_K + p.st.sv("agi") * DRIB_AGI_K


# Tentativo di dribbling del portatore p contro o (stessa regola per umano e IA). Ritorna true se riesce.
# side_: lato già scelto (dribbling prenotato dal tasto), altrimenti lo sceglie dribSide.
func dribble(p: R.Player, o: R.Player, side_: float = 0.0) -> bool:
	var tm := p.team
	var side: float = side_
	var ok: bool = rnd() < dribbleChance(p, o)
	p.dribCd = DRIB_CD
	# dribbling prenotato dal tasto della persona, con "rifiniture": frena davanti al difensore (riuscito: giochetto e poi
	# scatto; fallito: non gli finisce addosso)
	var booked: bool = rifiniture and side_ != 0.0 and human[tm] and ctrl[tm] == p
	var show: bool = ok and booked
	if booked and not ok:
		dribBrake(p, o)
	var sk: Dictionary = {}
	if show:
		# lato: quanto il difensore è spostato rispetto al verso del portatore (tunnel e pallonetti solo se è davanti,
		# e solo se oltre il difensore c'è campo per andare a riprendere il pallone)
		var lato: float = (o.x - p.x) * p.fy - (o.y - p.y) * p.fx
		var dd: float = C.orf(C.hyp(o.x - p.x, o.y - p.y), 1.0)
		if absf(o.x + (o.x - p.x) / dd * 9.0) > HW - 1.5 or absf(o.y + (o.y - p.y) / dd * 9.0) > HL - 1.5:
			lato = 99.0
		sk = Skill.scegli(p.st.sv("drb"), skillRng.next(), lato, skillForza)
		dribShowStart(p, o, side, sk)
	elif ok:
		side = dribbleRun(p, o, side)
	else:
		dribbleLost(p, o)
	if ok:
		wearDown(p, "dri", WEAR_DRI, WEAR_DRI_MIN)
	# side va anche alla grafica: il giochetto va da quel lato (+1 = sinistra del portatore)
	# show = durata del giochetto prima dello scatto (dribShowStart), 0 = corsa subito (IA, o senza "rifiniture")
	if booked:
		dribGapStart(p, o, (float(sk.show) + DRIB_GAP_OK) if show else DRIB_GAP_KO, DRIB_GAP if show else DRIB_GAP_KO_R)
		if not ok:
			p.stun = maxf(p.stun, DRIB_KO_STUN)
	ev("dribble", {"p": p, "o": o, "ok": ok, "side": side if side != 0.0 else dribSide(p, o),
		"show": float(sk.show) if show else 0.0, "skill": String(sk.id) if show else ""})
	if duel != null and duel.p == p:
		endDuel("dribbling" if ok else "palla persa")
	return ok


# dribbling riuscito: il portatore corre oltre il difensore dal lato `side` (0 = lo sceglie dribSide), il difensore
# resta sbilanciato. Ritorna il lato usato.
func dribbleRun(p: R.Player, o: R.Player, side_: float) -> float:
	var tm := p.team
	var side: float = side_
	var dx: float = o.x - p.x
	var dy: float = o.y - p.y
	var d: float = C.orf(C.hyp(dx, dy), 1.0)
	var ux: float = dx / d
	var uy: float = dy / d
	if side == 0.0:
		side = dribSide(p, o)
	var nx: float = -uy * side
	var ny: float = ux * side
	var lat: float = maxf(DRIB_SIDE, DRIB_WIDE * (d + DRIB_PAST) / d)
	var tx: float = C.clamp_(p.x + ux * (d + DRIB_PAST) + nx * lat, -HW + 1.0, HW - 1.0)
	var ty: float = C.clamp_(p.y + uy * (d + DRIB_PAST) + ny * lat, -HL + 1.0, HL - 1.0)
	var wx: float = tx - p.x
	var wy: float = ty - p.y
	var wn: float = C.orf(C.hyp(wx, wy), 1.0)
	var sp: float = vmax(p) * 1.05
	p.vx = wx / wn * sp
	p.vy = wy / wn * sp
	p.fx = wx / wn
	p.fy = wy / wn
	p.tx = tx
	p.dx = tx
	p.ty = ty
	p.dy = ty
	p.aiT = maxf(p.aiT, 0.35)
	p.protect = maxf(p.protect, DRIB_PROTECT)
	# il tasto si può toccare appena si apre il duello (difensore a 7 m): lo sbilanciamento conta da quando il portatore
	# arriva addosso al difensore, altrimenti finiva prima e il difensore, ancora davanti, gli si attaccava addosso
	o.stun = DRIB_STUN + maxf(0.0, d - DRIB_REACH) / sp
	o.contact = 0.0
	o.vx *= 0.3
	o.vy *= 0.3
	o.beat = o.stun + DRIB_BEAT
	o.beatBy = p
	if o.state == "prep":
		o.state = "play"
		o.warn = false
	if human[tm] and ctrl[tm] == p:
		var mv := R.Move.new()
		mv.x = tx
		mv.y = ty
		mv.ttl = maxf(0.6, wn / sp + 0.15) # la corsa dura finché il portatore non arriva oltre il difensore
		move[tm] = mv
	return side


# dribbling fallito: il portatore resta fermo un attimo; il difensore vicino prende il pallone, sennò lo devia
func dribbleLost(p: R.Player, o: R.Player) -> void:
	var b := ball
	var tm := p.team
	var dx: float = o.x - p.x
	var dy: float = o.y - p.y
	var d: float = C.orf(C.hyp(dx, dy), 1.0)
	var ux: float = dx / d
	var uy: float = dy / d
	p.stun = maxf(p.stun, 0.35)
	p.tackleCd = 0.6
	if human[tm] and ctrl[tm] == p:
		move[tm] = null
	if d < DRIB_STEAL_R and rnd() < DRIB_STEAL:
		b.owner = o
		b.prev = b.last
		b.last = o
		b.kick = null
		lastPass = null
		o.protect = 0.5
		o.contact = 0.0
		o.aiT = 0.25
		o.dx = o.x
		o.dy = o.y
		o.holdN = 0
		ev("tackle", {"p": o, "on": p, "dribble": true})
	else:
		# deviato: il pallone schizza verso il difensore, un po' di lato
		var a: float = F.atan2_(uy, ux) + (rnd() - 0.5) * 1.4
		var v: float = 5.0 + rnd() * 3.0
		b.owner = null
		b.vx = F.cos_(a) * v
		b.vy = F.sin_(a) * v
		b.vh = 0.8
		b.h = 0.05
		b.ct = 0.0
		b.kick = null
		b.shot = null
		b.noP = p
		b.noT = 0.4
		lastPass = null
		predT = 0.0


# giochetto del dribbling prenotato riuscito (solo con "rifiniture"): il difensore, già battuto, si sbilancia verso la
# finta (lato opposto a `side`) e resta fermo; il portatore è protetto finché non è passato. Lo scatto lo fa dribShowStep.
func dribShowStart(p: R.Player, o: R.Player, side: float, sk: Dictionary = {}) -> void:
	var show_t: float = float(sk.get("show", DRIB_SHOW_T))
	var f := R.Duel.new()
	f.team = p.team
	f.p = p
	f.o = o
	f.side = side
	f.t = show_t
	f.bt = 0.0
	f.lat = float(sk.get("lat", 1.0))
	f.vel = float(sk.get("vel", 1.0))
	f.sk = sk
	dribShow = f
	var dx: float = o.x - p.x
	var dy: float = o.y - p.y
	var d: float = C.orf(C.hyp(dx, dy), 1.0)
	# verso la finta: alla destra del portatore se il lato scelto è la sinistra (+1), e viceversa
	var lx: float = dy / d * side
	var ly: float = -dx / d * side
	o.stun = show_t + DRIB_STUN
	o.contact = 0.0
	var lean: float = DRIB_LEAN_V * float(sk.get("lean", 1.0)) # (skill.gd `lean`: nel tunnel resta fermo a gambe larghe)
	o.vx = lx * lean
	o.vy = ly * lean
	o.beat = o.stun + DRIB_BEAT
	o.beatBy = p
	if o.state == "prep":
		o.state = "play"
		o.warn = false
	p.protect = maxf(p.protect, show_t + DRIB_PROTECT)
	p.aiT = maxf(p.aiT, show_t + 0.35)
	dribShowSteer(f, 0.0)


# coppia del dribbling prenotato tenuta staccata per `dur` s (dribGapStep)
func dribGapStart(p: R.Player, o: R.Player, dur: float, raggio: float = DRIB_GAP) -> void:
	var f := R.Duel.new()
	f.team = p.team
	f.p = p
	f.o = o
	f.t = dur
	f.lat = raggio # (lat del duello qui = distanza minima)
	dribGap = f


# a ogni passo: il difensore più vicino di DRIB_GAP al portatore viene spostato via (lui solo) e perde la velocità
# verso il portatore. Finisce col tempo o se il gioco si ferma.
func dribGapStep(dt: float) -> void:
	var f := dribGap
	f.t -= dt
	if f.t <= 0.0 or phase != "play" or f.p.off or f.o.off or f.p.state != "play" or f.o.state != "play":
		dribGap = null
		return
	var p := f.p
	var o := f.o
	var dx: float = o.x - p.x
	var dy: float = o.y - p.y
	var d: float = C.hyp(dx, dy)
	if d >= f.lat or d < 1e-6:
		return
	var ux: float = dx / d
	var uy: float = dy / d
	var push: float = (f.lat - d) * minf(1.0, dt * DRIB_GAP_RATE)
	o.x = C.clamp_(o.x + ux * push, -HW, HW)
	o.y = C.clamp_(o.y + uy * push, -HL, HL)
	var vo: float = o.vx * ux + o.vy * uy
	if vo < 0.0:
		o.vx -= ux * vo
		o.vy -= uy * vo


# frenata davanti al difensore: della corsa verso di lui resta al massimo DRIB_SHOW_V (il giochetto a schermo parte adesso)
func dribBrake(p: R.Player, o: R.Player) -> void:
	var dx: float = o.x - p.x
	var dy: float = o.y - p.y
	var d: float = C.orf(C.hyp(dx, dy), 1.0)
	var ux: float = dx / d
	var uy: float = dy / d
	var vu: float = p.vx * ux + p.vy * uy
	if vu > DRIB_KO_V:
		p.vx -= ux * (vu - DRIB_KO_V)
		p.vy -= uy * (vu - DRIB_KO_V)


# a ogni passo durante il giochetto: il portatore frena e va piano verso la finta; finito il tempo cambia direzione e
# scatta oltre il difensore dal lato scelto (dribbleRun). Se perde il pallone o il gioco si ferma, finisce lì.
func dribShowStep(dt: float) -> void:
	var f := dribShow
	var p := f.p
	if phase != "play" or ball.owner != p or p.off or p.state != "play" or f.o.off:
		dribShow = null
		ball.finto = null
		return
	f.t -= dt
	f.bt += dt
	if not f.lancio and f.sk.has("palla") and f.bt >= float(f.sk.tk) - 1e-6:
		dribPallaLancia(f)
	if f.t > 0.0:
		dribShowSteer(f, dt)
		return
	dribShow = null
	if ball.finto != null:
		dribChaseStart(f) # tunnel e pallonetti: gira intorno al difensore e va a riprendere il pallone
		ev("dribble_go", {"p": p, "o": f.o, "side": f.side, "insegue": true})
		return
	f.o.stun = 0.0 # dribbleRun lo rimette: sbilanciato da adesso fino a quando il portatore lo ha superato
	dribbleRun(p, f.o, f.side)
	# lo scatto dopo il giochetto è più veloce (come lo Scatto, BURST_SPD per BURST_T): recupera il tempo del giochetto,
	# altrimenti gli altri difensori arrivavano a chiudere (controllo del gameplay: gol della persona da 0,9 a 0,4)
	p.burst = maxf(p.burst, BURST_T)
	if portaAuto and human[f.team] and ctrl[f.team] == p:
		dribCarry(p, f.team)
	if dribGap != null and dribGap.p == p:
		dribGap.lat = DRIB_GAP_GO # ora gli passa accanto: basta non toccarsi
	ev("dribble_go", {"p": p, "o": f.o, "side": f.side})


# il pallone che si vede si stacca dal portatore: rasoterra verso le gambe del difensore (si ferma `oltre` m dopo di
# lui per l'attrito; con `palla_lato` gli passa accanto invece che tra le gambe) o pallonetto che gli passa sopra la testa (punto più alto `su`, cade `oltre` m dopo di lui)
func dribPallaLancia(f: R.Duel) -> void:
	var p := f.p
	var o := f.o
	var sk := f.sk
	f.lancio = true
	var s := R.Ball.new()
	var ux: float = o.x - p.x
	var uy: float = o.y - p.y
	var d: float = C.orf(C.hyp(ux, uy), 1.0)
	ux /= d
	uy /= d
	var oltre: float = float(sk.get("oltre", 3.0))
	if String(sk.palla) == "alta":
		var da: float = float(sk.get("da", 0.6))
		var dh: float = float(sk.get("dh", 0.0))
		var su: float = float(sk.get("su", 2.7))
		s.x = p.x + ux * da
		s.y = p.y + uy * da
		s.h = dh
		s.vh = sqrt(2.0 * C.G * (su - dh))
		var tv: float = s.vh / C.G + sqrt(2.0 * su / C.G)
		s.vx = ux * (d - da + oltre) / tv
		s.vy = uy * (d - da + oltre) / tv
		f.tl = tv
	else:
		s.x = ball.x
		s.y = ball.y
		# "ponte" (skill.gd `palla_lato`, Luis 2026-11-27): il pallone non va verso il centro del difensore (quello è il
		# tunnel) ma gli passa accanto, a tanto dal suo centro (m), dal lato opposto a quello da cui passa il portatore
		var pl: float = float(sk.get("palla_lato", 0.0))
		var bx: float = o.x + uy * f.side * pl
		var by: float = o.y - ux * f.side * pl
		var cx: float = ux
		var cy: float = uy
		ux = bx - s.x
		uy = by - s.y
		d = C.orf(C.hyp(ux, uy), 1.0)
		ux /= d
		uy /= d
		var v0: float = sqrt(2.0 * roll * (d + oltre))
		s.vx = ux * v0
		s.vy = uy * v0
		f.tl = 0.0
		if pl != 0.0: # l'inseguimento (dribChaseStep) gira intorno al difensore lungo la corsa, non lungo il pallone
			ux = cx
			uy = cy
	f.ux = ux
	f.uy = uy
	ball.finto = s
	ev("dribble_palla", {"p": p, "o": o, "alta": String(sk.palla) == "alta"})


# a ogni passo: il pallone che si vede va con la fisica del pallone vero
func dribPallaStep(dt: float) -> void:
	var s := ball.finto
	if phase != "play" or ball.owner == null or (dribShow == null and dribChase == null):
		ball.finto = null
		return
	C.ballPhys(s, dt, roll)


# scatto dopo il tunnel o il pallonetto: il difensore resta sbilanciato, il portatore gli gira intorno (dribChaseStep)
func dribChaseStart(f: R.Duel) -> void:
	var p := f.p
	var o := f.o
	f.bt = 0.0
	dribChase = f
	o.stun = DRIB_CHASE_STUN
	o.contact = 0.0
	o.vx *= 0.3
	o.vy *= 0.3
	o.beat = o.stun + DRIB_BEAT
	o.beatBy = p
	if o.state == "prep":
		o.state = "play"
		o.warn = false
	p.protect = maxf(p.protect, DRIB_PROTECT)
	if f.tl <= 0.0:
		p.burst = maxf(p.burst, BURST_T)
	if dribGap != null and dribGap.p == p:
		dribGap.lat = DRIB_CHASE_GAP # (il difensore non va spostato: il pallone gli passa tra le gambe o sopra la testa)
		dribGap.t = maxf(dribGap.t, DRIB_CHASE_MAX)


# a ogni passo: prima accanto al difensore (dal lato scelto), poi verso il pallone; sotto il pallonetto regola la
# corsa per arrivare quando cade. Ripreso (o perso, o passato troppo tempo), il pallone torna quello di sempre.
func dribChaseStep(dt: float) -> void:
	var f := dribChase
	var p := f.p
	var o := f.o
	var s := ball.finto
	f.bt += dt
	f.tl -= dt
	if s == null or phase != "play" or ball.owner != p or p.off or p.state != "play":
		dribChaseEnd(f, false)
		return
	# (solo quando il pallone è oltre il difensore: prima è ancora lì ai suoi piedi)
	var oltre: bool = (s.x - o.x) * f.ux + (s.y - o.y) * f.uy > 0.4
	var preso: bool = oltre and s.h < DRIB_CHASE_H and f.tl <= 0.0 and C.hyp(ball.x - s.x, ball.y - s.y) < DRIB_CHASE_R
	if preso or f.bt >= DRIB_CHASE_MAX or absf(s.x) > HW - 0.3 or absf(s.y) > HL - 0.3:
		dribChaseEnd(f, preso)
		return
	p.protect = maxf(p.protect, 0.15)
	p.aiT = maxf(p.aiT, 0.3)
	var nx: float = -f.uy * f.side
	var ny: float = f.ux * f.side
	var rel: float = (p.x - o.x) * f.ux + (p.y - o.y) * f.uy
	var vfull: float = vmax(p) * 1.05
	# dove sarà il pallone quando ci arriva (in volo: dove cade)
	var tau: float = f.tl if f.tl > 0.0 else clampf(C.hyp(s.x - p.x, s.y - p.y) / maxf(vfull, 1.0), 0.0, 0.5)
	var bx: float = s.x + s.vx * tau
	var by: float = s.y + s.vy * tau
	if f.tl <= 0.0 and s.h <= 0.0: # rasoterra: rallenta mentre ci arriva
		var vb: float = C.hyp(s.vx, s.vy)
		var k: float = minf(tau, vb / maxf(roll, 0.1))
		bx = s.x + s.vx * k - (s.vx / maxf(vb, 1e-6)) * 0.5 * roll * k * k
		by = s.y + s.vy * k - (s.vy / maxf(vb, 1e-6)) * 0.5 * roll * k * k
	var tx: float = bx
	var ty: float = by
	var path: float = C.hyp(bx - p.x, by - p.y)
	if rel < 0.3:
		var giro: float = float(f.sk.get("giro", DRIB_CHASE_LAT)) # (skill.gd `giro`: il ponte gli passa più vicino)
		tx = o.x + nx * giro + f.ux * 0.8
		ty = o.y + ny * giro + f.uy * 0.8
		path = C.hyp(tx - p.x, ty - p.y) + C.hyp(bx - tx, by - ty)
	var wx: float = tx - p.x
	var wy: float = ty - p.y
	var wn: float = C.orf(C.hyp(wx, wy), 1.0)
	var sp: float = vfull
	if f.tl > 0.0: # pallonetto in volo: arriva dove cade quando cade (il pallone ai piedi sta 0,6 m più avanti)
		sp = clampf(maxf(0.0, path - 0.6) / maxf(0.12, f.tl), DRIB_CHASE_VMIN, vfull)
	dribSteer(p, f.team, wx / wn * sp, wy / wn * sp, dt, 24.0)


func dribChaseEnd(f: R.Duel, preso: bool) -> void:
	var p := f.p
	dribChase = null
	ball.finto = null
	if dribGap != null and dribGap.p == p:
		dribGap.t = minf(dribGap.t, 0.3)
	ev("dribble_presa", {"p": p, "o": f.o, "ok": preso})
	if ball.owner != p or phase != "play":
		return
	# come dopo lo scatto: avanti senza frenare, guida automatica subito
	var tm := f.team
	# appena ripreso il pallone, un attimo prima di un duello nuovo (come dopo la fine di un duello: DUEL_CD)
	duelCd[tm] = maxf(duelCd[tm], DUEL_CD)
	duelCdP[tm] = p
	if human[tm] and ctrl[tm] == p:
		var v: float = C.hyp(p.vx, p.vy)
		var wx: float = p.vx / v if v > 0.5 else p.fx
		var wy: float = (p.vy / v if v > 0.5 else p.fy) + (-1.0 if tm else 1.0) # (e verso la porta avversaria)
		var wn: float = C.orf(C.hyp(wx, wy), 1.0)
		wx /= wn
		wy /= wn
		var mv := R.Move.new()
		mv.x = C.clamp_(p.x + wx * DRIB_CARRY, -HW + 1.0, HW - 1.0)
		mv.y = C.clamp_(p.y + wy * DRIB_CARRY, -HL + 1.0, HL - 1.0)
		mv.ttl = 0.5
		move[tm] = mv
		p.tx = mv.x
		p.ty = mv.y
		p.dx = mv.x
		p.dy = mv.y
		if portaAuto:
			p.aiT = 0.0
			p.slancio = BURST_T + DRIB_SLANCIO
			fleeCd[tm] = BURST_FLEE_CD
			fleeCdP[tm] = p


# Luis 2026-11-25 "dopo una skill riuscita il giocatore si ferma": la corsa oltre il difensore frenava fino a ~2 m/s
# sulla meta (DRIB_PAST oltre di lui), poi la fuga si riapriva col difensore battuto alle spalle. Come dopo lo Scatto:
# la meta va DRIB_CARRY m più avanti (stessa durata del comando: niente frenata), la guida automatica riparte subito
# con una direzione nuova e per BURST_FLEE_CD s la fuga non si riapre per lui.
func dribCarry(p: R.Player, tm: int) -> void:
	var mv: R.Move = move[tm]
	if mv != null:
		var wx: float = mv.x - p.x
		var wy: float = mv.y - p.y
		var wn: float = C.orf(C.hyp(wx, wy), 1.0)
		mv.x = C.clamp_(mv.x + wx / wn * DRIB_CARRY, -HW + 1.0, HW - 1.0)
		mv.y = C.clamp_(mv.y + wy / wn * DRIB_CARRY, -HL + 1.0, HL - 1.0)
		p.tx = mv.x
		p.ty = mv.y
		p.dx = mv.x
		p.dy = mv.y
	p.aiT = 0.0
	p.slancio = BURST_T + DRIB_SLANCIO
	fleeCd[tm] = BURST_FLEE_CD
	fleeCdP[tm] = p


# passo del giochetto: velocità portata (rallentando) a DRIB_SHOW_V × vel, avanti verso il difensore (`av`) e di lato
# (`lat`: verso la finta, cioè dalla parte opposta al lato scelto; negativo = dal lato scelto)
func dribShowSteer(f: R.Duel, dt: float) -> void:
	var p := f.p
	var o := f.o
	var dx: float = o.x - p.x
	var dy: float = o.y - p.y
	var d: float = C.orf(C.hyp(dx, dy), 1.0)
	var ux: float = dx / d
	var uy: float = dy / d
	var fw: float = float(f.sk.get("av", 1.0))
	var wx: float = ux * fw + uy * f.side * f.lat
	var wy: float = uy * fw - ux * f.side * f.lat
	# (con av e lat piccoli va più piano, non alla stessa velocità in un'altra direzione)
	var wn: float = maxf(1.0, C.hyp(wx, wy))
	var v: float = DRIB_SHOW_V * f.vel
	if f.lancio: # pallonetto già partito: intanto si sposta dal lato scelto per girare intorno al difensore
		wx = ux * 0.6 - uy * f.side
		wy = uy * 0.6 + ux * f.side
		wn = C.hyp(wx, wy)
	dribSteer(p, f.team, wx / wn * v, wy / wn * v, dt, DRIB_SHOW_DEC)


# porta la velocità di p verso (wx, wy) con l'accelerazione acc (m/s²) e dà al motore un punto vicino da raggiungere
func dribSteer(p: R.Player, tm: int, wx: float, wy: float, dt: float, acc_: float) -> void:
	var ex: float = wx - p.vx
	var ey: float = wy - p.vy
	var e: float = C.hyp(ex, ey)
	var acc: float = acc_ * dt
	if e <= acc:
		p.vx = wx
		p.vy = wy
	else:
		p.vx += ex / e * acc
		p.vy += ey / e * acc
	# il motore lo muove verso un punto vicino (min(vmax, distanza · 3,2)), sempre più avanti
	var tx: float = C.clamp_(p.x + wx * 0.33, -HW + 0.5, HW - 0.5)
	var ty: float = C.clamp_(p.y + wy * 0.33, -HL + 0.5, HL - 0.5)
	p.tx = tx
	p.ty = ty
	p.dx = tx
	p.dy = ty
	if human[tm] and ctrl[tm] == p:
		var mv := R.Move.new()
		mv.x = tx
		mv.y = ty
		mv.ttl = 0.2
		mv.held = false
		mv.sprint = false
		move[tm] = mv


# l'IA (e l'umano simulato) col pallone e un avversario davanti a volte prova il dribbling
func aiDribble(p: R.Player) -> bool:
	if p.dribCd > 0.0 or p.stun > 0.0:
		return false
	var o := frontOpp(p, AI_DRIB_R)
	if o == null:
		return false
	if rnd() >= C.clamp_(AI_DRIB_TRY + (dribbleSkill(p) - o.st.sv("ctr")) / 100.0, 0.05, 0.6):
		return false
	dribble(p, o)
	return true


# calo per l'uso di una statistica dentro la partita (p.wear[key] da 1 fino a `mn`); torna pieno alla partita dopo
func wearDown(p: R.Player, key: String, step_: float, mn: float) -> void:
	var old: float = p.wear[key]
	var nw: float = maxf(mn, old - step_)
	if nw >= old:
		return
	p.st.set(key, float(p.st.get(key)) * (nw / old))
	# le sotto-statistiche di quella grande calano nello stesso modo
	for sk: String in p.st.sub:
		if R.GRANDE_DI.get(sk, "") == key:
			p.st.sub[sk] = float(p.st.sub[sk]) * (nw / old)
	p.wear[key] = nw
