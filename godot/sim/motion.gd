# Movimento dei giocatori, scivolate, tuffi, parate, falli, possesso e contatti col pallone (porting di src/sim/motion.js).
extends "acrobazie.gd"

# Regolazioni (misurate con test/balance.mjs, test/diag-flow.mjs e i test in test/unit)
const SLIDE_T := 0.45       # durata della scivolata (s); sotto la pioggia ×slideK
const GK_AI_SPEED := 2.6    # velocità base del tuffo del portiere comandato dal computer (m/s)
const GK_HUMAN_SPEED := 2.4 # velocità base del tuffo quando lo comanda il giocatore (m/s)
const SHOT_BLOCK_R := 0.6   # un tiro forte si ferma su un difensore solo se lo prende quasi in pieno (m)
const PARRY_OUT := 0.6      # respinte non bloccate che finiscono oltre la linea di fondo
# Presa o respinta (Luis 2026-11-22: "i portieri non tengono mai la palla"), vedi catchChance
const CATCH_BASE := 0.95    # probabilità di presa su un tiro centrale, basso e lento, portiere da 60 di "por"
const CATCH_POR := 0.008    # per ogni punto di "por" sopra (o sotto) 60
const CATCH_V0 := 16.0      # fin qui il tiro è lento (m/s)...
const CATCH_SPD := 0.02     # ... poi per ogni m/s in più la presa cala di tanto
const CATCH_WIDE := 0.35    # parata in tuffo lontano dal corpo (angolata)
const CATCH_HIGH_H := 2.0   # pallone più alto di così (m)...
const CATCH_HIGH := 0.15    # ... presa più difficile di tanto
const CATCH_MIN := 0.03
const CATCH_MAX := 0.97
const PARRY_SIDE_V := 8.0   # respinta in campo: velocità verso l'esterno (m/s, più fino a 3)...
const PARRY_FWD_V := 4.0    # ... e lontano dalla porta (m/s, più fino a 3)
const BLOCK_OUT := 0.4      # tiri ribattuti vicino all'area che finiscono in angolo
const KO_MARGIN := 0.3 # calcio d'inizio con "rifiniture": gli altri stanno almeno così fuori dal cerchio (m)
const KO_HALF := 0.3   # ... e almeno così dentro la propria metà (m)
const KO_DISTANZA := 3.5 # ... e due compagni sul bordo del cerchio almeno a tanto l'uno dall'altro (m, kickoffSparso)
const KO_GIRI := 8       # ... spostandosi lungo il bordo al massimo tante volte
const LARGO_X := 4.6 # battitore della scena di rinvio o angolo (riprese.gd, largoP): arriva fin qui fuori dalla linea
const LARGO_Y := 5.0  # laterale e da quella di porta (m), cioè ai cartelloni dove si ferma il pallone; gli altri 3 e 2,5
const DEFLECT_T_MAX := 1.4  # con "rifiniture": volo massimo della respinta mandata in angolo (s; pallone alto al più ~3 m)
const TACKLE_LOOSE := 0.3   # contrasti vinti in cui la palla schizza via invece di restare al difensore
const PASS_DEFLECT := 0.3   # passaggi intercettati che vengono solo deviati
# raggio difensivo sui passaggi avversari (m): INT_BASE a parità 60 contro 60, più difesa e meno passaggio lo allargano
const INT_BASE := 0.95
const INT_REF := 60.0
const INT_DIF := 0.008
const INT_PAS := 0.008
const INT_MIN := 0.6
const INT_MAX := 1.35
# Controllo palla con "rifiniture" (Luis 2026-12-11, "cambia il 4% con il 10%"): velocità col pallone
# × (CTL_V0 + ctl × CTL_V_K): 0,905 a 50, 0,997 a 90 (prima 0,86 + ctl × 0,001: 0,91 → 0,95)
const CTL_V0 := 0.79
const CTL_V_K := 0.0023
# Stanchezza su tutto con "rifiniture" (Luis 2026-12-11, "la stanchezza deve agire su tutto"): le statistiche calano
# con l'energia, fino a FATICA_MAX in meno all'energia minima (0,2); velocità e accelerazione no (le frena già vmax con
# l'energia), Resistenza no (deciderebbe da sola quanto ci si stanca). Ricalcolate a passi di FATICA_PASSO (faticaStats)
const FATICA_MAX := 0.15
const FATICA_PASSO := 0.005
const FATICA_NO := ["vel", "vmax", "acc", "res"]
const SPRINT_BONUS := 0.22  # velocità in più nello scatto a energia piena (a energia bassa rende meno); era 0,16, poco visibile
const SPRINT_DRAIN := 3.5   # lo scatto consuma energia questo numero di volte più in fretta della corsa
# Portiere che guarda il pallone (Luis 2026-12-02: "il portiere è spesso girato di spalle, deve essere girato solo se
# sta tornando da un'uscita", con "rifiniture"): entro GK_GIRO_M dal centro della sua porta, quando si sposta
# indietro o di lato (meno di GK_AVANTI_COS verso il campo) resta girato verso il pallone (passi indietro e laterali);
# più lontano, tornando verso la porta, si gira e corre come prima.
const GK_GIRO_M := 16.0
const GK_AVANTI_COS := 0.5
const RECOVER_V := 2.5      # sotto questa velocità (camminata, fermo) l'energia si recupera (m/s)
const RECOVER_RATE := 0.004 # energia recuperata al secondo camminando o da fermi
# Stanchezza nel gioco (Luis 2026-12-17, report: "durante la partita si stancano invece (a quello serve la statistica
# della resistenza). Così ha senso avere la panchina"), con "rifiniture": col calo del JS a fine partita (anche coi tempi
# da 2:30) i giocatori erano al 97-99% (tools/misura_stanchezza.gd). Calo e recupero × FATICA_PARTITA / durata della
# partita (2 × halfLen, s): a fine partita la stanchezza è la stessa con ogni durata; la Resistenza pesa di più
# (FATICA_RES_A − res × FATICA_RES_B al posto di 1,3 − res × 0,006)
const FATICA_PARTITA := 300.0 # 600 fino alla 0.1.35: nelle partite vere metà campo a fine primo tempo al 36-53% (Luis 2026-12-21, report "pochissima stamina"), dimezzato
const FATICA_RECUPERO := 0.1 # ... il recupero camminando solo questa parte (sennò in pochi passi si torna al 100%)
const FATICA_RES_A := 1.6
const FATICA_RES_B := 0.012
const ADV_TIME := 2.5       # vantaggio: entro questo tempo, se la squadra perde palla, si torna alla punizione (s)
const HEAD_LO := 1.3        # da questa altezza in su il pallone si colpisce di testa (m)
const HEAD_HI := 2.6        # altezza massima raggiungibile di testa, saltando (m)
const HEAD_GIVE_REACH := 1.3 # testa.gd: chi ha il salto conteso ceduto arriva al pallone da tanto (salta) (m)
const VOLLEY_LO := 0.5      # sotto HEAD_LO e sopra questa altezza: colpo al volo (m)
const AIR_SHOT_RANGE := 17.0 # distanza massima dalla porta per colpire di testa o al volo verso la porta (m)
const HEAD_CLEAR_ZONE := 32.0 # un difensore entro questa distanza dalla propria porta respinge di testa (m)
const HEAD_V0 := 12.0       # velocità base del colpo di testa (m/s), più la bravura
const VOLLEY_V0 := 18.0     # velocità base del tiro al volo (m/s), più la bravura
const AIR_TES_K := 1.5      # contrasto aereo: quanto pesa la differenza di colpi di testa (per punto / 100)
const AIR_DIST_K := 0.6     # ... e quanto pesa essere più vicini al pallone (per metro)
const AIR_WIN_MIN := 0.15   # limiti della probabilità di vincere il contrasto aereo
const AIR_WIN_MAX := 0.85
# Aiuti ai giocatori mossi dalla persona in difesa (controllato, linea, linea appena finita: vedi directed() in ai.gd)
# (richiesta del 2026-11-20: "rendilo un attimino più magnetico")
const HUM_TACKLE_R := 0.3   # raggio di contrasto sul portatore più largo di così (m)
const HUM_REACH_FREE := 0.25 # pallone libero (non calciato da nessuno) agganciato da così più lontano (m)
# Portiere sui cross: contro un attaccante sul pallone alto vince con GK_CLAIM_WIN (+ GK_CLAIM_POR per punto di
# "por" sopra 60, tra MIN e MAX), poi blocca o, con un avversario addosso, a volte respinge di pugno
const GK_CLAIM_WIN := 0.7
const MATE_SHOT_T := 0.3     # con "rifiniture": per tanto dopo il tiro i compagni non toccano il pallone (s)
const MATE_PASS_T := 0.25    # con "rifiniture": per tanto dopo un passaggio per un compagno (Kick.mira) gli altri compagni non lo
                             # fermano (Luis 2026-12-15, report "serie di rimpalli a centrocampo": due della CPU a 0,7 m si
                             # passavano il pallone per un terzo e se lo fermavano a vicenda, 4 volte in mezzo secondo)
const GK_CLAIM_POR := 0.01
const GK_CLAIM_MIN := 0.5
const GK_CLAIM_MAX := 0.9
const GK_BOX_REACH := 1.25  # raggio in cui il portiere nella propria area tocca il pallone (m)
# portiere della CPU in tuffo sul tiro partito vicino a lui (Shot.vicino, match.gd), a vicinanza piena: il pallone va
# preso tanto più vicino alla linea corpo-mano (GK_PARA_R_VICINO, prima 0,72 m + bravura) e alla sua profondità
# (GK_FETTA_VICINO: prima ±0,9 m, il tiro di traverso dal lato ci passava dentro per 3 m buoni)
const GK_PARA_R_VICINO := 0.25
const GK_LONTANO_DA := 16.0
const GK_LONTANO_RAMPA := 6.0
const GK_FETTA_VICINO := 0.4
const GK_PUNCH := 0.35      # pallone alto preso con un avversario a meno di GK_PUNCH_NEAR (m): respinta di pugno
const GK_PUNCH_NEAR := 1.5
# passaggio della persona (Luis 2026-12-14, report "passaggio per Palumbo che si è disinteressato dell'azione"): è
# "per" il compagno più vicino alla fine della linea, entro tanto (m); lui, anche in fuorigioco, il pallone lo gioca
const MIRA_UMANA_M := 18.0

var largoP: R.Player = null # riprese.gd: battitore della scena di rinvio o angolo, arriva fino ai cartelloni (LARGO_*)


# Raggio entro cui p tocca il pallone libero. Sui passaggi avversari è il "raggio difensivo":
# cresce con la difesa di p e cala con il passaggio di chi ha calciato (un buon passaggio passa più vicino).
func reachOf(p: R.Player) -> float:
	var k := ball.kick
	if k == null:
		return 0.95 + (HUM_REACH_FREE if directed(p) else 0.0)
	if k.team == p.team:
		return 0.95
	if k.type == "shot":
		return SHOT_BLOCK_R
	var pas: float = k.kicker.st.pas if (k.kicker != null and k.kicker.st != null) else 60.0
	return C.clamp_(INT_BASE + (p.st.sv("int") - INT_REF) * INT_DIF - (pas - INT_REF) * INT_PAS, INT_MIN, INT_MAX)


func movePlayers(dt: float) -> void:
	var b := ball
	var live: bool = phase == "play"
	for p: R.Player in players:
		if p.off:
			continue
		if p.stun > 0.0:
			p.stun -= dt
		if p.protect > 0.0:
			p.protect -= dt
		if p.tackleCd > 0.0:
			p.tackleCd -= dt
		if p.kickAnim > 0.0:
			p.kickAnim -= dt
		if rifiniture:
			faticaStats(p)
		if p.acro != "" and p.state != "down":
			p.acro = "" # rimesso in piedi da un'altra parte (ripresa del gioco, ...): niente più caduta a schermo
		if p.dribCd > 0.0:
			p.dribCd -= dt
		if p.beat > 0.0:
			p.beat -= dt
		if p.burst > 0.0:
			p.burst -= dt
		if p.slancio > 0.0:
			p.slancio -= dt
		if p.dopoScatto > 0.0:
			p.dopoScatto -= dt
		if p.state == "play":
			_moveRunning(p, dt, b)
		elif p.state == "prep":
			p.t -= dt
			p.vx *= 0.9
			p.vy *= 0.9
			p.x += p.vx * dt
			p.y += p.vy * dt
			if p.t <= 0.0:
				p.warn = false
				var c := b.owner
				var tx: float = b.x
				var ty: float = b.y
				if c != null:
					tx += c.vx * 0.22
					ty += c.vy * 0.22
				var dx: float = tx - p.x
				var dy: float = ty - p.y
				var n: float = C.orf(C.hyp(dx, dy), 1.0)
				if live and c != null and c.team != p.team and n < 5.0:
					p.state = "slide"
					p.t = 0.0
					p.sdx = dx / n
					p.sdy = dy / n
					p.hit = false
					p.fx = p.sdx
					p.fy = p.sdy
					ev("slide", {"p": p})
				else:
					p.state = "play"
		elif p.state == "slide":
			slideStep(p, dt)
		elif p.state == "down":
			p.t -= dt
			p.vx = 0.0
			p.vy = 0.0
			if p.acro != "":
				p.acroT += dt
			if p.t <= 0.0:
				p.state = "play"
				p.tackleCd = 0.4
				p.acro = ""
		elif p.state == "dive":
			diveStep(p, dt)
		if p == largoP and phase == "restart":
			p.x = C.clamp_(p.x, -HW - LARGO_X, HW + LARGO_X)
			p.y = C.clamp_(p.y, -HL - LARGO_Y, HL + LARGO_Y)
		else:
			p.x = C.clamp_(p.x, -HW - 3.0, HW + 3.0)
			p.y = C.clamp_(p.y, -HL - 2.5, HL + 2.5)
	# separazione
	var taker: R.Player = restart.taker if phase == "restart" else null
	for i in 22:
		var a := players[i]
		if a.off or a.state == "dive":
			continue
		for j in range(i + 1, 22):
			var c := players[j]
			if c.off or c.state == "dive":
				continue
			var dx: float = c.x - a.x
			var dy: float = c.y - a.y
			var d2: float = dx * dx + dy * dy
			if d2 < 0.49 and d2 > 1e-6:
				var d: float = sqrt(d2)
				var k: float = (0.7 - d) / d * 0.5
				if a != taker:
					a.x -= dx * k
					a.y -= dy * k
				if c != taker:
					c.x += dx * k
					c.y += dy * k
	if contattiOn:
		softSeparate(dt) # contatti.gd: spinta morbida fino a SEP_R (le figure non si compenetrano)
	# calcio d'inizio con "rifiniture": nel cerchio solo il battitore, ognuno nella propria metà (kickoffClear qui sotto)
	if rifiniture and phase == "restart" and restart.type == "kickoff":
		kickoffClear(taker, false)


# Calcio d'inizio con "rifiniture" (Luis 2026-11-24): nel cerchio di centrocampo solo il battitore; tutti gli altri,
# compagni e avversari, fuori dal cerchio (CIRCLE + KO_MARGIN) e ognuno nella propria metà finché il pallone non è
# calciato. La chiamano setRestart (giocatori appena messi: fermi) e movePlayers a ogni passo dell'attesa.
func kickoffClear(taker: R.Player, still: bool) -> void:
	var rr: float = CIRCLE + KO_MARGIN
	for p: R.Player in players:
		if p.off or p == taker:
			continue
		var d: float = -1.0 if p.team else 1.0
		var x: float = p.x
		var y: float = minf(p.y * d, -KO_HALF) * d
		var r: float = C.hyp(x, y)
		if r < rr:
			if r < 0.01:
				x = 0.0
				y = -d * rr
			else:
				x = x / r * rr
				y = y / r * rr
		if still:
			var sp := kickoffSparso(p, x, y, false)
			x = sp[0]
			y = sp[1]
		if x == p.x and y == p.y:
			continue
		if still:
			place(p, x, y)
		else:
			p.x = x
			p.y = y


## Calcio d'inizio con "rifiniture" (Luis 2026-12-14, report "al calcio d'inizio il coc corre dietro il mio, evitiamo
## questa cosa"): chi viene spinto sul bordo del cerchio dalla stessa parte (punta e trequartista entrambi al centro)
## finiva sullo stesso punto, uno dietro l'altro. Il punto (x, y) vicino al cerchio si sposta lungo il bordo finché
## nessun compagno con indice più basso (le mete se `mete`, sennò le posizioni) sta a meno di KO_DISTANZA.
func kickoffSparso(p: R.Player, x: float, y: float, mete: bool) -> PackedFloat64Array:
	var rr: float = CIRCLE + KO_MARGIN
	var d: float = -1.0 if p.team else 1.0
	if C.hyp(x, y) > rr + KO_DISTANZA:
		return PackedFloat64Array([x, y])
	for giro in KO_GIRI:
		var vx: float = 0.0
		var trovato := false
		for q: R.Player in players:
			if q.team != p.team or q.i >= p.i or q.off or q.pos == "P":
				continue
			var qx: float = q.tx if mete else q.x
			var qy: float = q.ty if mete else q.y
			if C.hyp(qx - x, qy - y) < KO_DISTANZA:
				vx = qx
				trovato = true
				break
		if not trovato:
			break
		var r: float = C.orf(C.hyp(x, y), 1.0)
		var lato: float = 1.0 if x >= vx else -1.0
		var ux: float = -y / r # lungo il bordo, verso il lato lontano dal compagno
		var uy: float = x / r
		if ux * lato < 0.0:
			ux = -ux
			uy = -uy
		var nx: float = x + ux * KO_DISTANZA
		var ny: float = y + uy * KO_DISTANZA
		var nr: float = C.orf(C.hyp(nx, ny), 1.0)
		x = nx / nr * maxf(rr, r)
		y = ny / nr * maxf(rr, r)
		if y * d > -KO_HALF:
			y = -KO_HALF * d
	return PackedFloat64Array([x, y])


## il portiere (senza pallone) vicino alla sua porta che va indietro o di lato: resta girato verso il pallone
func gkGuardaPalla(p: R.Player, b: R.Ball) -> bool:
	if not rifiniture or p.pos != "P" or b.owner == p:
		return false
	var dir: float = -1.0 if p.team else 1.0
	if C.hyp(p.x, p.y + HL * dir) > GK_GIRO_M:
		return false # lontano dalla porta (rientro da un'uscita): si gira e corre
	var v: float = C.hyp(p.vx, p.vy)
	return v > 0.0 and p.vy * dir < GK_AVANTI_COS * v


## velocità col pallone (frazione della massima) secondo il Controllo palla
func ctlSpd(p: R.Player) -> float:
	if rifiniture:
		return CTL_V0 + p.st.sv("ctl") * CTL_V_K
	return 0.86 + p.st.sv("ctl") * 0.001


## stanchezza sulle statistiche: fattore voluto 1 − FATICA_MAX × (1 − energia) / 0,8; quando si scosta di FATICA_PASSO
## da quello già messo (p.fatK) tutte le statistiche (tranne FATICA_NO) si riscalano (come wearDown)
func faticaStats(p: R.Player) -> void:
	var k: float = 1.0 - FATICA_MAX * C.clamp_((1.0 - p.energy) / 0.8, 0.0, 1.0)
	if absf(k - p.fatK) < FATICA_PASSO and not (k == 1.0 and p.fatK != 1.0):
		return
	var r: float = k / p.fatK
	# chi non ha una sotto-statistica esclusa la leggerebbe dalla sua grande stanca (es. `res` da `fis`): la si fissa al
	# valore da riposato, così con o senza `sub` la partita resta la stessa
	for sk: String in FATICA_NO:
		var g0: String = R.GRANDE_DI.get(sk, "")
		if g0 != "" and g0 != "vel" and not p.st.sub.has(sk):
			p.st.sub[sk] = float(p.st.get(g0)) / p.fatK
	for g: String in ["tir", "pas", "dri", "dif", "fis", "por", "tes"]:
		p.st.set(g, float(p.st.get(g)) * r)
	for sk: String in p.st.sub:
		if not FATICA_NO.has(sk):
			p.st.sub[sk] = float(p.st.sub[sk]) * r
	p.fatK = k


# corsa verso il punto (tx, ty), orientamento, stanchezza (ramo 'play' di movePlayers)
func _moveRunning(p: R.Player, dt: float, b: R.Ball) -> void:
	var dx: float = p.tx - p.x
	var dy: float = p.ty - p.y
	var d: float = C.hyp(dx, dy)
	var vm: float = vmax(p) * (ctlSpd(p) if b.owner == p else 1.0) * p.spdF * ((1.0 + SPRINT_BONUS * (0.3 + 0.7 * p.energy)) if p.sprint else 1.0) * (DRIB_BEAT_SPD if p.beat > 0.0 else 1.0) * (BURST_SPD if p.burst > 0.0 else 1.0) # saltato col dribbling: corre piano; Scatto: più veloce
	var sp: float = 0.0 if p.stun > 0.0 else minf(vm, d * 3.2)
	if d < 0.15:
		sp = 0.0
	var wx: float = dx / d * sp if d > 0.0 else 0.0
	var wy: float = dy / d * sp if d > 0.0 else 0.0
	var acc: float = (11.0 + (p.st.fis + p.st.scarto("acc")) * 0.06) * dt # accelerazione: `fis` + scarto di `acc` da `vel`
	var ex: float = wx - p.vx
	var ey: float = wy - p.vy
	var e: float = C.hyp(ex, ey)
	if e <= acc:
		p.vx = wx
		p.vy = wy
	else:
		p.vx += ex / e * acc
		p.vy += ey / e * acc
	p.x += p.vx * dt
	p.y += p.vy * dt
	var v: float = C.hyp(p.vx, p.vy)
	var lx: float
	var ly: float
	if v > 0.8:
		lx = p.vx / v
		ly = p.vy / v
	else:
		lx = b.x - p.x
		ly = b.y - p.y
		var nn: float = C.hyp(lx, ly)
		if nn > 0.8 and b.owner != p:
			lx /= nn
			ly /= nn
		else:
			lx = p.fx
			ly = p.fy
	if v > 0.8 and gkGuardaPalla(p, b):
		var bx: float = b.x - p.x
		var by: float = b.y - p.y
		var bn: float = C.hyp(bx, by)
		if bn > 0.8:
			lx = bx / bn
			ly = by / bn
	var k: float = minf(1.0, dt * ((8.0 + p.st.sv("agi") * 0.05) if b.owner == p else 12.0))
	p.fx += (lx - p.fx) * k
	p.fy += (ly - p.fy) * k
	var n: float = C.orf(C.hyp(p.fx, p.fy), 1.0)
	p.fx /= n
	p.fy /= n
	p.phase += v * dt * 1.9
	# stanchezza: correndo l'energia cala (più in fretta con meno `fis` = resistenza, e nello scatto); vmax() la usa.
	# In partita ci si stanca anche nel gioco (Luis 2026-12-17, report: "durante la partita si stancano invece (a quello
	# serve la statistica della resistenza). Così ha senso avere la panchina"); tra le partite si recupera tutto (carriera)
	var kf := 1.0
	var resK: float = 1.3 - p.st.sv("res") * 0.006
	if rifiniture:
		kf = FATICA_PARTITA / maxf(60.0, 2.0 * halfLen)
		resK = maxf(0.2, FATICA_RES_A - p.st.sv("res") * FATICA_RES_B)
	if v < RECOVER_V:
		p.energy = minf(1.0, p.energy + RECOVER_RATE * dt * kf * (FATICA_RECUPERO if rifiniture else 1.0))
	else:
		p.energy = maxf(0.2, p.energy - (v / 8.0) * (v / 8.0) * dt * 0.0022 * resK * (SPRINT_DRAIN if p.sprint else 1.0) * kf)


# Pallone alto che arriva a p: 'header' / 'volley' = colpo verso la porta (attaccante su un lancio o cross
# di un compagno, vicino alla porta), 'clear' = respinta di testa (difensore vicino alla propria porta), "" = niente.
func airPlay(p: R.Player) -> String:
	var b := ball
	if tiroInVolo() or b.h < VOLLEY_LO or b.h > HEAD_HI:
		return ""
	var dir: float = -1.0 if p.team else 1.0
	var k := b.kick
	var head: bool = b.h >= HEAD_LO
	if k != null and k.team == p.team:
		if k.kicker == p or k.type != "loft":
			return ""
		if C.hyp(p.x, p.y - dir * HL) < AIR_SHOT_RANGE:
			if headCtl and human[p.team] and not headCross(k, p.x, p.y):
				return "" # filtrante della persona (testa.gd): si controlla e si va avanti
			return colpoAlto(p) if head else "volley" # porta alle spalle o di lato: anche acrobatico (acrobazie.gd)
		return ""
	return "clear" if (head and C.hyp(p.x, p.y + dir * HL) < HEAD_CLEAR_ZONE) else ""


func airHit(p: R.Player, kind: String) -> void:
	var b := ball
	var k := b.kick
	var tm := p.team
	var dir: float = -1.0 if tm else 1.0
	if k != null and k.team == tm and k.kicker != p and k.off.has(p):
		b.kick = null
		ev("offside", {"p": p})
		setRestart("freekick", 1 - tm, p.x, p.y)
		return
	if b.last != p:
		b.prev = b.last
		b.last = p
	b.ct = 0.0
	b.cax = 0.0
	b.cay = 0.0
	b.shot = null
	b.noP = p
	b.noT = 0.3
	predT = 0.0
	p.kickAnim = 0.35
	p.kickTesta = kind != "volley" # header, clear, rival e i colpi di testa col fermatempo
	# colpo di testa controllato con la linea già disegnata (testa.gd; "clear" = nostro difensore col fermatempo)
	if headWin != null and headWin.aimed and headWin.p == p:
		headStrike(p, kind)
		return
	if kind == "rival": # salto ceduto all'avversario senza tiro né respinta (testa.gd)
		headRivalHit(p)
		return
	if kind == "clear":
		# respinta: lontano dalla propria porta, alta, verso l'esterno
		var a0: float = F.atan2_(dir, (1.0 if b.x > 0.0 else -1.0) * (0.3 + rnd() * 0.5))
		var a: float = a0 + (rnd() - 0.5) * (1.4 - p.st.tes * 0.008)
		var v: float = 8.0 + p.st.tes * 0.05 + rnd() * 4.0
		b.vx = F.cos_(a) * v
		b.vy = F.sin_(a) * v
		b.vh = 3.0 + rnd() * 3.0
		b.kick = null
		lastPass = null
		stats.headers[tm] += 1
		wearDown(p, "tes", WEAR_TES, WEAR_TES_MIN)
		ev("kick", {"p": p, "kind": "header", "clear": true, "v": v})
		return
	if k != null and k.team == tm and k.kicker != p:
		lastPass = {"from": k.kicker, "to": p}
	var head: bool = kind == "header"
	var g := gk(1 - tm)
	var gy: float = dir * HL
	var skill: float = p.st.tes if head else p.st.sv("vol")
	var side: float = (-1.0 if g.x > b.x else 1.0) * (1.0 if rnd() < 0.75 else -1.0)
	var tx: float = side * (GW / 2.0 - 0.7)
	var th0: float = (0.2 + rnd() * 1.2) if head else (0.3 + rnd() * 1.4)
	var press: float = 1.3 if nearOpp(p.x, p.y, tm) < 1.5 else 1.0
	var sig: float = ((4.0 if head else 3.0) + (100.0 - skill) * (0.09 if head else 0.08)) * press
	var v: float = (HEAD_V0 + skill * 0.06) if head else (VOLLEY_V0 + skill * 0.12)
	var acro: String = "" if head else acroTipo(p, b.h, b.vx, b.vy) # rovesciata / mezza rovesciata (acrobazie.gd)
	var bvx0: float = b.vx
	var bvy0: float = b.vy
	if acro != "":
		var sv: Array = acroTiro(p, acro, press)
		sig = sv[0]
		v = sv[1]
	var dx: float = tx - b.x
	var dy: float = gy - b.y
	var D: float = C.orf(C.hyp(dx, dy), 1.0)
	var a: float = gauss() * sig * PI / 180.0
	var ca: float = F.cos_(a)
	var sa: float = F.sin_(a)
	var ndx: float = (dx * ca - dy * sa) / D
	var ndy: float = (dx * sa + dy * ca) / D
	dx = ndx
	dy = ndy
	var th: float = maxf(0.05, th0 + gauss() * sig * 0.02 * D)
	var Tt: float = maxf(0.15, D / v)
	b.vx = dx * v
	b.vy = dy * v
	b.vh = (th - b.h + 0.5 * G * Tt * Tt) / Tt
	b.kick = R.Kick.make(tm, p, "shot", 0.0, [], bool(human[tm]))
	detectShot()
	stats.shots[tm] += 1
	if b.shot != null and b.shot.team == tm and b.shot.on:
		stats.onT[tm] += 1
	useAdvantage(tm)
	if head:
		stats.headers[tm] += 1
		wearDown(p, "tes", WEAR_TES, WEAR_TES_MIN)
	else:
		stats.volleys[tm] += 1
	if acro != "":
		acroDopo(p, acro, bvx0, bvy0)
	ev("kick", {"p": p, "kind": kind, "v": v, "acro": acro})


# Contrasto aereo: `p` è il più vicino al pallone alto; se un avversario può arrivarci anche lui, vince chi ha più
# colpi di testa (e chi è più vicino), con un po' di caso. Ritorna chi prende il pallone.
## forza nei salti contesi: colpo di testa `tes` + scarto dell'elevazione `ele` da `fis` (senza sotto-statistiche: `tes`)
static func aereo(p: R.Player) -> float:
	return p.st.tes + p.st.scarto("ele")


func aerialDuel(p: R.Player) -> R.Player:
	var b := ball
	var dp: float = C.hyp(p.x - b.x, p.y - b.y)
	var o: R.Player = null
	var dO: float = 1e9
	for q: R.Player in players:
		if q.team == p.team or q.off or q.state != "play" or q.stun > 0.0 or (b.noP == q and b.noT > 0.0) or dblBan(q) or q.pos == "P" or headSkip(q):
			continue
		var d: float = C.hyp(q.x - b.x, q.y - b.y)
		if d < dO and d < airDuelR(q) and (airPlay(q) != "" or b.h < 1.7):
			dO = d
			o = q
	if o == null:
		return p
	var win: float = C.clamp_(0.5 + AIR_TES_K * (aereo(p) - aereo(o)) / 100.0 + (dO - dp) * AIR_DIST_K + headDuelEdge(p, o), AIR_WIN_MIN, AIR_WIN_MAX)
	var w: R.Player = p
	var l: R.Player = o
	if not (rnd() < win):
		w = o
		l = p
	ev("aerial", {"p": w, "o": l})
	return w


func slideStep(p: R.Player, dt: float) -> void:
	var b := ball
	var st: float = SLIDE_T * slideK
	var sp: float = 10.5 * (1.0 - p.t / st) + 2.5
	p.vx = p.sdx * sp
	p.vy = p.sdy * sp
	p.x += p.vx * dt
	p.y += p.vy * dt
	p.t += dt
	if phase == "play" and not p.hit:
		var db: float = C.hyp(b.x - p.x, b.y - p.y)
		if b.owner != null and b.owner.team != p.team and not duelGuard(p) and not beaten(p, b.owner):
			var c := b.owner
			var dc: float = C.hyp(c.x - p.x, c.y - p.y)
			if db < 0.95:
				p.hit = true
				c.stun = 0.55 * stunK
				c.tackleCd = 0.8
				b.owner = null
				b.vx = p.sdx * 7.0 + (rnd() - 0.5) * 2.0
				b.vy = p.sdy * 7.0 + (rnd() - 0.5) * 2.0
				b.vh = 1.0
				b.h = 0.05
				b.ct = 0.0
				b.prev = b.last
				b.last = p
				b.kick = null
				b.noP = c
				b.noT = 0.5
				predT = 0.0
				ev("tackle", {"p": p, "on": c, "slide": true})
			elif dc < 0.6:
				p.hit = true
				foul(p, c)
				return
		elif b.owner == null and db < 0.95 and b.h < 0.7 and not (b.noP == p and b.noT > 0.0) and not dblBan(p):
			p.hit = true
			b.vx = p.sdx * 9.0
			b.vy = p.sdy * 9.0
			b.vh = 1.5
			b.ct = 0.0
			if b.last != p:
				b.prev = b.last
				b.last = p
			b.kick = null
			b.shot = null
			b.noP = p
			b.noT = 0.3
			predT = 0.0
			ev("tackle", {"p": p, "slide": true})
	if p.t >= st and p.state == "slide":
		p.state = "down"
		p.t = 0.6
		p.vx = 0.0
		p.vy = 0.0


func diveStep(p: R.Player, dt: float) -> void:
	var hm: bool = human[p.team] and not autoGk[p.team]
	var b := ball
	var d := p.dive
	var vs: float = minf((GK_HUMAN_SPEED + p.st.sv("tuf") * 0.03) if hm else (GK_AI_SPEED + p.st.sv("tuf") * 0.025), (30.0 if hm else 22.0) * (p.t + dt))
	d.hx += C.clamp_(d.tx - d.hx, -vs * dt, vs * dt)
	d.hh += C.clamp_(d.th - d.hh, -vs * 0.7 * dt, vs * 0.7 * dt)
	var bt: float = (d.hx - d.dirx * 0.75) if absf(d.hx - d.x0) > 0.75 else d.x0
	p.x += C.clamp_(bt - p.x, -vs * dt, vs * dt)
	p.t += dt
	if phase == "play" and b.owner == null and not (b.noP == p and b.noT > 0.0) and not dblBan(p) and absf(b.y - p.y) < 0.9 - GK_FETTA_VICINO * gkVicino(p) + absf(b.vy) * dt:
		var prog: float = C.clamp_(p.t / 0.4, 0.0, 1.0)
		var dd: float = C.segInfo(b.x, b.h, d.x0, 1.0 - prog * 0.3, d.hx, d.hh)[0]
		if dd < 0.72 + p.st.sv("tuf") * 0.002 - GK_PARA_R_VICINO * gkVicino(p):
			save(p, absf(b.x - d.x0) < 1.3)
	if p.t > 0.8 and p.state == "dive":
		p.state = "down"
		p.t = 0.55


## vicinanza (0..1) del tiro in volo verso la porta di p (Shot.vicino, solo portiere della CPU con "rifiniture"; 0 = come prima)
func gkVicino(p: R.Player) -> float:
	var s := ball.shot
	return s.vicino if (s != null and s.team != p.team) else 0.0


## tiro partito da lontano verso la porta di p (0..1, da GK_LONTANO_DA a GK_LONTANO_DA + GK_LONTANO_RAMPA m), con le
## rifiniture: il portiere reagisce prima (match.gd GK_REACT_LONTANO; Luis 2026-12-21: i tiri da lontano meno sbagliati
## della 0.1.36, al loro posto il portiere ne para di più)
func gkLontano(p: R.Player) -> float:
	var b := ball
	var s := b.shot
	if not rifiniture or s == null or s.team == p.team or b.kick == null:
		return 0.0
	var gy: float = -HL if p.team == 0 else HL
	var d: float = C.hyp(b.kick.x0, b.kick.y0 - gy)
	return C.clamp_((d - GK_LONTANO_DA) / GK_LONTANO_RAMPA, 0.0, 1.0)


func save(p: R.Player, central: bool) -> void:
	var b := ball
	var sp: float = C.hyp3(b.vx, b.vy, b.vh)
	stats.saves[p.team] += 1
	if rnd() < catchChance(p, sp, central, b.h):
		ev("save", {"p": p, "catch": true})
		give(p)
		return
	if rnd() < PARRY_OUT:
		deflectBehind(p)
		ev("save", {"p": p, "catch": false, "out": true})
		return
	# respinta in campo: lontano dalla porta e verso l'esterno, dal lato del pallone (al centro: dal lato del tuffo)
	var sx: float = C.sign_(b.x) if absf(b.x) > 0.3 else (p.dive.dirx if p.dive != null else (1.0 if b.x >= p.x else -1.0))
	var outY: float = 1.0 if p.team == 0 else -1.0
	b.vx = sx * (PARRY_SIDE_V + rnd() * 3.0)
	b.vy = outY * (PARRY_FWD_V + rnd() * 3.0)
	b.vh = 2.0 + rnd() * 2.0
	b.ct = 0.0
	if b.last != p:
		b.prev = b.last
		b.last = p
	b.kick = null
	b.shot = null
	b.noP = p
	b.noT = 0.4
	predT = 0.0
	ev("save", {"p": p, "catch": false})


# Probabilità che il portiere blocchi il pallone invece di respingerlo: alta sui tiri lenti, centrali e bassi
# (colpi di testa deboli compresi), bassa su quelli forti, angolati (tuffo lontano dal corpo) o alti; sale con "por".
func catchChance(p: R.Player, sp: float, central: bool, h: float) -> float:
	var c: float = CATCH_BASE + (p.st.sv("pre") - 60.0) * CATCH_POR - maxf(0.0, sp - CATCH_V0) * CATCH_SPD
	if not central:
		c -= CATCH_WIDE
	if h > CATCH_HIGH_H:
		c -= CATCH_HIGH
	return C.clamp_(c, CATCH_MIN, CATCH_MAX)


# Manda il pallone oltre la linea di fondo difesa dalla squadra di p, fuori dai pali
# (o sopra la traversa se è già alto): ne nasce un calcio d'angolo, mai un gol.
func deflectBehind(p: R.Player) -> void:
	var b := ball
	var out_: float = 1.0 if p.team else -1.0
	var by: float = out_ * HL
	var dist: float = maxf(0.3, absf(by - b.y))
	var tt: float = maxf(0.3, dist / (3.0 + rnd() * 3.0))
	if rifiniture:
		# da lontano (tiro ribattuto fino a 20 m dalla porta) il volo durava fino a 7 s e il pallone saliva a 30-50 m
		tt = minf(tt, DEFLECT_T_MAX)
	var vy: float = out_ * dist / tt
	var sx: float = C.sign_(b.x) if absf(b.x) > 0.3 else (-1.0 if rnd() < 0.5 else 1.0)
	var vx: float = (sx * (GW / 2.0 + 0.9 + rnd() * 3.0) - b.x) / tt
	b.vy = vy
	b.ct = 0.0
	if b.h > 1.5 or absf(vx) > 18.0:
		b.vx = (rnd() - 0.5) * 3.0
		b.vh = (GH + 0.8 - b.h + 0.5 * G * tt * tt) / tt
	else:
		b.vx = vx
		b.vh = 0.5 * G * tt + 0.4 + rnd()
	b.h = maxf(b.h, 0.05)
	if b.last != p:
		b.prev = b.last
		b.last = p
	b.kick = null
	b.shot = null
	b.noP = p
	b.noT = 0.4
	predT = 0.0


# Fallo della scivolata (come in JS): giallo se entra alle spalle del portatore.
func foul(by: R.Player, on: R.Player) -> void:
	foulCall(by, on, by.sdx * on.fx + by.sdy * on.fy > 0.45, "scivolata")


# Fallo di `by` su `on`: statistiche, cartellino (giallo; il secondo è rosso = espulso), rigore se in area, altrimenti
# vantaggio o punizione. how = com'è nato: "scivolata", "dietro", "fianco" (contrasto, falli.gd) o "ritardo" (falli.gd:
# `on` ha appena calciato, si lascia correre se il pallone è ancora della sua squadra, lateAdvantageOk).
# held = fallo in ritardo su un tiro in area (falli.gd): solo segnato (cartellino compreso), il gioco va avanti; il
# rigore lo dà falliStep se il tiro non finisce in gol.
func foulCall(by: R.Player, on: R.Player, yellow: bool, how: String, held: bool = false) -> void:
	stats.fouls[by.team] += 1
	var card := "" # "" = nessun cartellino (null in JS)
	if yellow:
		by.yellow += 1
		card = "red" if by.yellow >= 2 else "yellow"
		stats.yellows[by.team] += 1
		if card == "red":
			stats.reds[by.team] += 1
	var dirD: float = -1.0 if by.team else 1.0
	var inBox: bool = absf(on.x) < BOX_W / 2.0 and on.y * dirD < -HL + BOX_D
	ev("foul", {"by": by, "on": on, "card": card if card != "" else null, "pen": inBox and not held, "how": how})
	var ox: float = on.x
	var oy: float = on.y
	if card == "red":
		by.off = true
		by.x = HW + 8.0
		by.y = 0.0
		by.state = "play"
		if ctrl[by.team] == by:
			ctrl[by.team] = null
	if held:
		return
	if card != "red" and not inBox and (lateAdvantageOk(on) if how == "ritardo" else advantageOk(on, by)):
		advantage = R.Advantage.new()
		advantage.team = on.team
		advantage.x = ox
		advantage.y = oy
		advantage.t = ADV_TIME
		ev("advantage", {"team": on.team, "p": on})
		afterFoul(by)
		return
	if inBox:
		setRestart("penalty", on.team, 0.0, 0.0)
	else:
		setRestart("freekick", on.team, ox, oy)


func give(p: R.Player) -> void:
	var b := ball
	var k := b.kick
	var retro := retropassaggio(p, k)
	b.owner = p
	# "rifiniture" (Luis 2026-12-02, "dopo aver ripreso palla le frecce blu devono sparire"): ripreso il pallone le
	# linee di difesa della squadra finiscono tutte, anche quella di chi l'ha preso (followRun la toglieva solo agli
	# altri: la sua restava a schermo e tornava valida se perdeva di nuovo palla)
	if rifiniture and not runs[p.team].is_empty():
		runs[p.team] = []
	b.vh = 0.0
	b.h = 0.0
	b.ct = 0.0
	b.shot = null
	b.vx = p.vx
	b.vy = p.vy
	if k != null and k.team == p.team and k.kicker != p and k.off.has(p):
		b.kick = null
		ev("offside", {"p": p})
		setRestart("freekick", 1 - p.team, p.x, p.y)
		return
	if k != null and k.team == p.team and k.kicker != p:
		lastPass = {"from": k.kicker, "to": p}
	elif k == null or k.team != p.team:
		lastPass = null
	b.kick = null
	if b.last != p:
		b.prev = b.last
		b.last = p
	p.protect = 0.35
	p.presaT = time
	p.aiT = 0.12 + rnd() * 0.2
	p.contact = 0.0
	p.holdN = 0
	p.dx = p.x
	p.dy = p.y
	ev("control", {"p": p})
	if p.pos == "P" and inOwnBox(p) and phase == "play" and not retro:
		setRestart("gk", p.team, p.x, p.y, p)
	elif retro:
		ev("retropassaggio", {"p": p})


## retropassaggio (opzione "retropassaggio"): il pallone arriva al portiere da un calcio di piede (o da una rimessa)
## di un compagno, non di testa: non lo può prendere in mano, lo gioca coi piedi
func retropassaggio(p: R.Player, k: R.Kick) -> bool:
	return retroOn and p.pos == "P" and k != null and k.team == p.team and k.kicker != p and not k.testa


func contacts(dt: float) -> void:
	var b := ball
	if b.owner != null:
		_contactsOwned(dt, b)
		return
	if b.kick != null:
		b.kick.age += dt
	# opzione "falli" (falli.gd): chi entra su uno che ha appena calciato (fallo in ritardo)
	if falliOn and lateFoul() and phase != "play":
		return
	var best: R.Player = null
	var bd: float = 9.0
	var bestAir := ""
	for p: R.Player in players:
		if p.off or p.state != "play" or p.stun > 0.0 or (b.noP == p and b.noT > 0.0) or dblBan(p) or headSkip(p):
			continue
		if b.kick != null and b.kick.type == "allungo" and b.kick.kicker == p and b.kick.age < ALLUNGO_T:
			continue # Scatto (duel.gd allungo): il pallone allungato col primo tocco non si riprende subito
		if contattiOn and shielded(p):
			continue # contatti.gd: passaggio della persona che parte bene, l'avversario addosso non lo prende subito
		if lasciaFuorigioco(p):
			continue
		var isGk: bool = p.pos == "P" and inOwnBox(p)
		var d: float = C.hyp(p.x - b.x, p.y - b.y)
		# palla appena calciata che si allontana: non si può toccare
		if b.kick != null and b.kick.age < 0.3 and b.kick.team != p.team and (p.x - b.x) * b.vx + (p.y - b.y) * b.vy < 0.0:
			continue
		# con "rifiniture": il tiro appena partito passa accanto ai compagni (prima un compagno davanti lo "stoppava"
		# nello stesso passo e tirava a sua volta: due attaccanti si tiravano addosso all'infinito, 400 tiri a partita)
		if rifiniture and b.kick != null and b.kick.type == "shot" and b.kick.team == p.team and b.kick.age < MATE_SHOT_T:
			continue
		if rifiniture and b.kick != null and b.kick.team == p.team and b.kick.mira != null and b.kick.mira != p \
				and b.kick.type != "shot" and b.kick.age < MATE_PASS_T:
			continue
		var given: bool = headGive != null and headGiven(p) and not isGk
		if d >= (GK_BOX_REACH if isGk else (maxf(reachOf(p), HEAD_GIVE_REACH) if given else reachOf(p))) or d >= bd:
			continue
		var air: String = "" if isGk else airPlay(p)
		if air == "" and b.h >= VOLLEY_LO and b.h <= HEAD_HI and not tiroInVolo():
			if given:
				air = "rival" # salto ceduto (testa.gd): l'avversario colpisce lui, a qualunque altezza di testa
			elif headWin != null and headWin.kind != "att" and headWin.aimed and headWin.p == p:
				air = colpoAlto(p) # salto conteso vinto con la linea
		if air != "" or b.h < (gkReach(p) if isGk else 1.7):
			bd = d
			best = p
			bestAir = air
	if best == null:
		return
	var gc: R.Player = gkContest(best) if b.h >= HEAD_LO else null
	if gc != null:
		best = gc
		bestAir = ""
	elif headContestable(best):
		# colpo di testa controllato (testa.gd): l'avversario che arriva sul pallone se lo contende con chi deve colpire
		var hw := headWin
		if headContest(best) == hw.p:
			if not hw.aimed:
				return # vinto il salto ma senza linea: nessuno tocca il pallone
			best = hw.p
			bestAir = colpoAlto(best)
	elif b.h >= HEAD_LO and not (best.pos == "P" and inOwnBox(best)) and not headGiven(best):
		var w := aerialDuel(best)
		if w != best:
			best = w
			bestAir = airPlay(w)
			if bestAir == "" and b.h >= 1.7:
				return
	# colpo di testa controllato con la linea già disegnata (testa.gd): chi colpisce calcia anche se il pallone gli
	# arriva un po' più basso del previsto (al volo), invece di stopparlo
	if bestAir == "" and headWin != null and headWin.aimed and headWin.p == best:
		bestAir = colpoAlto(best)
	if bestAir != "":
		airHit(best, bestAir)
		return
	var p := best
	var sp: float = C.hyp(b.vx - p.vx, b.vy - p.vy)
	var isGk2: bool = p.pos == "P" and inOwnBox(p)
	if isGk2 and b.shot != null and b.shot.team != p.team:
		save(p, true)
		return
	if isGk2 and b.h >= HEAD_LO and nearOpp(p.x, p.y, p.team) < GK_PUNCH_NEAR and rnd() < GK_PUNCH:
		gkPunch(p)
		return
	var mate: bool = b.kick != null and b.kick.team == p.team
	# squadra umana: un passaggio avversario intercettato (anche in corsa) si controlla sempre, niente rimbalzi né deviazioni.
	# L'IA resta com'era: deviazioni e respinte quando la palla arriva forte (realismo, ed equilibrio già misurato)
	if not isGk2 and not mate and b.shot == null and b.kick != null and b.kick.type != "shot" and human[p.team]:
		give(p)
		return
	# pallone allungato dallo Scatto (duel.gd allungo): l'avversario che ci arriva lo ruba, niente rimbalzi
	if not isGk2 and not mate and b.kick != null and b.kick.type == "allungo":
		give(p)
		return
	var fresh: bool = b.kick != null and b.kick.age < 0.22 and sp > 6.0
	if not isGk2 and not mate and ((b.shot != null and sp > 14.0) or sp > 22.0 + p.st.sv("ctl") * 0.06 or fresh):
		var hard: bool = b.shot != null
		if hard and not mate and absf(b.y) > HL - BOX_D - 4.0 and rnd() < BLOCK_OUT:
			deflectBehind(p)
			b.vh = maxf(b.vh, 1.5)
			ev("block", {"p": p, "hard": hard, "out": true})
			return
		b.vx = -b.vx * 0.25 + (rnd() - 0.5) * 5.0
		b.vy = -b.vy * 0.3 + (rnd() - 0.5) * 3.0
		b.vh = 1.5 + rnd() * 3.0
		b.ct = 0.0
		b.prev = b.last
		b.last = p
		b.shot = null
		b.kick = null
		b.noP = p
		b.noT = 0.3
		predT = 0.0
		ev("block", {"p": p, "hard": hard})
		return
	# passaggio intercettato: a volte il difensore riesce solo a deviarlo
	if not isGk2 and not mate and b.kick != null and b.kick.type != "shot" and sp > 8.0 and rnd() < PASS_DEFLECT:
		var a: float = F.atan2_(b.vy, b.vx) + (-1.0 if rnd() < 0.5 else 1.0) * (0.5 + rnd() * 0.9)
		var v: float = C.hyp(b.vx, b.vy) * (0.45 + rnd() * 0.25)
		b.vx = F.cos_(a) * v
		b.vy = F.sin_(a) * v
		b.vh = 0.5 + rnd() * 2.0
		b.h = maxf(b.h, 0.05)
		b.ct = 0.0
		b.prev = b.last
		b.last = p
		b.shot = null
		b.kick = null
		b.noP = p
		b.noT = 0.3
		lastPass = null
		predT = 0.0
		ev("block", {"p": p, "hard": false, "deflect": true})
		return
	give(p)


# altezza fino a cui il portiere nella propria area prende il pallone: più in alto sui cross avversari (salta)
func gkReach(p: R.Player) -> float:
	var k := ball.kick
	return C.GK_HAND_HI if (k != null and k.type == "loft" and k.team != p.team) else 2.35


# Pallone alto conteso da `p` (il più vicino): se il portiere avversario è lì sotto nella sua area e ci arriva con le
# mani, contrasto aereo col portiere. Ritorna il portiere se lo vince, null se non c'è o se lo perde.
func gkContest(p: R.Player) -> R.Player:
	var b := ball
	var g := gk(1 - p.team)
	if g == null or g.off or g.state != "play" or g.stun > 0.0 or (b.noP == g and b.noT > 0.0) or dblBan(g) or not inOwnBox(g):
		return null
	if C.hyp(g.x - b.x, g.y - b.y) >= GK_BOX_REACH or b.h >= gkReach(g):
		return null
	var win: float = C.clamp_(GK_CLAIM_WIN + (g.st.sv("pia") - 60.0) * GK_CLAIM_POR + gkClaimBonus(g), GK_CLAIM_MIN, GK_CLAIM_MAX)
	if rnd() < win:
		ev("aerial", {"p": g, "o": p})
		return g
	ev("aerial", {"p": p, "o": g})
	return null


# respinta di pugno del portiere: alta, lontano dalla porta e verso l'esterno
func gkPunch(p: R.Player) -> void:
	var b := ball
	var dir: float = -1.0 if p.team else 1.0
	var a: float = F.atan2_(dir, (1.0 if b.x > 0.0 else -1.0) * (0.4 + rnd() * 0.6))
	var v: float = 9.0 + rnd() * 5.0
	b.vx = F.cos_(a) * v
	b.vy = F.sin_(a) * v
	b.vh = 4.0 + rnd() * 3.0
	b.ct = 0.0
	if b.last != p:
		b.prev = b.last
		b.last = p
	b.kick = null
	b.shot = null
	b.noP = p
	b.noT = 0.4
	lastPass = null
	predT = 0.0
	p.kickAnim = 0.35
	p.kickTesta = false
	ev("punch", {"p": p})


# contrasti sul portatore (prima parte di contacts in JS)
func _contactsOwned(dt: float, b: R.Ball) -> void:
	var c := b.owner
	if c.protect > 0.0:
		return
	for o: R.Player in players:
		if o.team == c.team or o.off or o.state != "play" or o.stun > 0.0 or o.tackleCd > 0.0 or duelGuard(o) or beaten(o, c):
			continue
		var d: float = C.hyp(o.x - b.x, o.y - b.y)
		var hc: bool = human[c.team]
		var ho: bool = human[o.team]
		var dirH: bool = ho and directed(o)
		# contrasto: `ctr` (+ scarto di `agg` da `fis`: chi è aggressivo entra un po' più da lontano)
		if d < 0.85 + (o.st.sv("ctr") + o.st.scarto("agg")) * 0.0025 + (HUM_TACKLE_R if dirH else 0.0):
			o.contact += dt
			var tenuta: float = c.st.sv("equ") + c.st.scarto("frz") # equilibrio (+ forza) del portatore
			var need: float = 0.10 + 0.22 * tenuta / (tenuta + o.st.sv("ctr"))
			if hc and not ho:
				need *= 2.5 - 1.3 * float(teams[o.team].skill)
			# chi va sul portatore da solo (CPU) ruba più piano di chi muove la persona (controllato, linea, linea appena finita)
			if ho and not dirH:
				need *= 2.4
			# opzione "falli" (falli.gd): il contrasto da dietro a volte è fallo invece di rubare il pallone
			if o.contact >= need and falliOn and foulTackle(o, c):
				return
			if o.contact >= need and rnd() < TACKLE_LOOSE:
				o.contact = 0.0
				o.tackleCd = 0.5
				c.stun = 0.3 * stunK
				c.tackleCd = 0.6
				var side: float = C.sign_(b.x) if absf(b.x) > HW - 12.0 else (-1.0 if rnd() < 0.5 else 1.0)
				var ang: float = F.atan2_(b.y - o.y, b.x - o.x) + (rnd() - 0.5) * 1.6
				var sp: float = 5.0 + rnd() * 4.0
				b.owner = null
				b.vx = F.cos_(ang) * sp * 0.6 + side * (4.0 + rnd() * 5.0)
				b.vy = F.sin_(ang) * sp
				b.vh = 1.0 + rnd() * 1.5
				b.h = 0.05
				b.ct = 0.0
				b.prev = b.last
				b.last = o
				b.kick = null
				b.shot = null
				b.noP = c
				b.noT = 0.3
				lastPass = null
				predT = 0.0
				ev("tackle", {"p": o, "on": c, "loose": true})
				return
			if o.contact >= need:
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
				c.stun = 0.4 * stunK
				c.tackleCd = 0.8
				ev("tackle", {"p": o, "on": c})
				if o.pos == "P" and inOwnBox(o):
					setRestart("gk", o.team, o.x, o.y, o)
				return
		elif o.contact > 0.0:
			o.contact = maxf(0.0, o.contact - dt * 2.0)


## Passaggi sulla corsa (Luis 2026-12-15, report: "è frustrante che i giocatori non arrivino su questi passaggi. Non si
## riesce mai a fare un passaggio sulla corsa del giocatore perché la palla non ha effetto appena rimbalza e parte
## dritta"): il lancio disegnato atterrava a ~14 m/s e rimbalzava tenendo l'80% (core.gd ballPhys), più veloce di chi
## ci correva dietro (8 m/s), e finito il volo l'effetto spariva. Ora, solo per i passaggi disegnati della persona con
## "rifiniture" (Kick.sulCorsa, Kick.curvaT, messi in match.gd kick): a ogni rimbalzo il lancio tiene PASS_RIMB della
## velocità invece dell'80%, e l'effetto continua per PASS_CURVA_DOPO s dopo il volo a PASS_CURVA_K della sua forza.
## Dopo ballPhys (che resta quella del web), anche nella previsione di chi va sul pallone (ai.gd computeChasers).
const PASS_RIMB := 0.55
const PASS_CURVA_DOPO := 0.9
const PASS_CURVA_K := 0.6

## un passo di dt già fatto da ballPhys sul pallone s del calcio k (hPrima, ctPrima = altezza ed effetto prima del
## passo; curvaT = effetto che resta dopo il volo): ridà il nuovo curvaT
func fisicaPassaggio(s: R.Ball, k: R.Kick, dt: float, hPrima: float, ctPrima: float, curvaT: float) -> float:
	if k.sulCorsa and hPrima > 0.0 and s.h == 0.0:
		var f: float = PASS_RIMB / (0.8 if s.vh > 0.0 else 1.0) # ballPhys ha già tolto il 20% se è rimbalzato
		s.vx *= f
		s.vy *= f
	if curvaT > 0.0 and s.ct <= 0.0 and ctPrima <= dt:
		s.vx += s.cax * PASS_CURVA_K * dt
		s.vy += s.cay * PASS_CURVA_K * dt
		return curvaT - dt
	return curvaT


## con "rifiniture" (Luis 2026-12-06, "ho notato spesso l'avversario in fuorigioco": quasi tutti i fischi alla CPU erano
## di una punta già oltre la linea che andava a prendere un passaggio per un altro): chi era in fuorigioco al calcio
## di un compagno lo lascia correre, non ci va e non lo tocca, se il passaggio non era per lui (il tiro respinto resta
## com'era). Non il controllato
## della persona: lì decide il dito.
## passaggio della persona verso (tx, ty): il compagno a cui è diretto (il più vicino alla fine della linea entro
## MIRA_UMANA_M, portiere escluso), null se nessuno
func miraUmana(tm: int, kicker: R.Player, tx: float, ty: float) -> R.Player:
	var best: R.Player = null
	var bd: float = MIRA_UMANA_M
	for m: R.Player in players:
		if m.team != tm or m == kicker or m.pos == "P" or m.off:
			continue
		var d: float = C.hyp(m.x - tx, m.y - ty)
		if d < bd:
			bd = d
			best = m
	return best


func lasciaFuorigioco(p: R.Player) -> bool:
	var k := ball.kick
	if not rifiniture or k == null or k.team != p.team or k.kicker == p or k.type == "shot" or not k.off.has(p):
		return false
	if k.mira == p:
		return false # il passaggio era per lui (attacco.gd _misread: la CPU non ha visto il fuorigioco): lo gioca e si fischia
	return not (human[p.team] and ctrl[p.team] == p)
