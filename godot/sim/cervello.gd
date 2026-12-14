# Cervello dei compagni senza palla (Luis 2026-12-03: "spesso il giocatore senza palla mi corre incontro o taglia dalla
# parte sbagliata. Manca il senso. Manca il cervello."). Solo Godot, opzione "cervello" del Match (la accende il gioco;
# spenta nei confronti col JS e nei test vecchi, che restano identici: ogni metodo chiama super() e torna).
# Prima (ai.gd support/offerSupport) ognuno sceglieva tra 7 punti fissi intorno al suo posto, e i due compagni più
# vicini al portatore andavano su un cerchio di 8-18 m intorno a lui: per questo gli correvano incontro anche quando
# era libero, e le corse non guardavano dove stava il difensore.
# Ora, col pallone di un compagno, ogni giocatore di movimento senza palla rivaluta la sua meta ogni CV_THINK secondi
# (sfasati, mai tutti insieme) tra una ventina di punti candidati: il suo posto e un anello intorno, piccoli passi da
# dove è, lo smarcamento lontano dal marcatore, il taglio in profondità sul lato cieco del difensore (dalla parte
# opposta al pallone, sulla linea del fuorigioco), l'ampiezza sulla fascia, l'appoggio vicino al portatore. Ogni punto
# ha un punteggio "da analisi professionale":
#  - chi ci arriva prima (noi contro loro, con le velocità vere: un'idea di "pitch control");
#  - linea di passaggio libera dal portatore e dal probabile prossimo portatore (terzo uomo);
#  - minaccia (vicinanza e angolo verso la porta) e guadagno in avanti, mai oltre il fuorigioco finché il pallone non parte;
#  - spazio libero intorno, distanza dai compagni (niente due nello stesso spazio, niente due sulla stessa linea di
#    passaggio), niente zona del portatore (davanti a lui dove sta correndo);
#  - il suo posto della formazione come freno (difensori più legati, punte più libere): niente orda;
#  - niente corsa incontro al portatore libero che ha già opzioni (si viene incontro SOLO se è pressato o senza linee);
#  - corsa che non passa addosso a un avversario, premio al lato cieco, taglio in profondità solo quando il portatore
#    è libero e guarda avanti e dietro la difesa c'è spazio; movimento a vuoto che porta via il marcatore che chiude
#    la linea di un compagno;
#  - isteresi: la meta attuale ha un premio, niente cambi continui.
# Stili e istruzioni: anchor() (stili, istruzioni del posto) fa da freno; gli strati sopra (attacco.gd: corse in
# area, tagli in fuorigioco della CPU; istruzioni_gioco.gd) ritoccano la meta come prima. I pesi sono le costanti W_*
# (regolate con tools/allena_cervello.gd, partite senza schermo; numeri in DECISIONI.md). Nessun numero casuale: la
# sequenza di rnd() resta quella del resto del motore.
extends "ai.gd"

# ------------------------------------------------------------ quando e come
const CV_THINK := 0.4          # ogni quanto un giocatore rivaluta la meta (s) ...
const CV_STAGGER := 0.037      # ... sfasato di tanto per indice (così non pensano tutti nello stesso passo)
const CV_NEW_C := 0.12         # nuovo portatore: si ripensa entro tanto (più lo sfasamento)
const CV_PRESS := 4.0          # avversario più vicino di così = portatore pressato (m)
const CV_FREE_OPZ := 2         # portatore con meno linee libere di così = ha bisogno di un appoggio
const CV_LANE_MIN := 6.0       # linee di passaggio contate da tanto ...
const CV_LANE_MAX := 35.0      # ... a tanto (m)
const CV_LANE_V := 16.0        # velocità del passaggio per il controllo della linea (m/s, come ai.gd)
const CV_REACT := 0.25         # l'avversario parte con tanto di ritardo (s)
const CV_TURN := 0.35          # cambiare verso costa fino a tanto (s, all'indietro)
const CV_TURN_DEF := 0.35      # sul taglio alle sue spalle il difensore deve girarsi: tanto in più (s)
const CV_OFF_GAP := 0.8        # mete al massimo tanto prima della linea del fuorigioco (m)
const CV_RUN_OLTRE := 7.0      # col nostro passaggio in volo chi tagliava continua oltre la linea di tanto (m)
const CV_RUN_SPACE := 10.0     # taglio in profondità premiato solo con almeno tanto spazio dietro la difesa (m)
const CV_RUN_LARGO := 3.5      # ... o di tanto più largo (m)
const CV_RUN_DAVANTI := 6.0    # difensore entro tanto di lato = gli sta davanti: niente taglio dritto o in diagonale (m)
const CV_RUN_SIDE := 2.5       # il taglio passa di tanto a lato del difensore, sul suo lato cieco (m)
const CV_RING := 7.0           # anello di punti intorno al posto (m) ...
const CV_RING_D := 4.0         # ... più stretto per i difensori
const CV_STEP := 5.0           # piccoli passi da dove è (m)
const CV_UNMARK := 6.0         # smarcamento: tanto lontano dal marcatore (m) ...
const CV_MARK_R := 5.0         # ... se è più vicino di tanto (m)
const CV_SUP_R := 11.0         # appoggio: a tanto dal portatore (m)
const CV_WIDE := 3.0           # ampiezza: a tanto dalla linea laterale (m)
const CV_NEAR := 9.0           # più vicino di così al portatore costa (m) ...
const CV_FAR := 32.0           # ... e più lontano di così pure (passaggio lungo)
const CV_SPACE := 9.0          # compagni più vicini di così alla meta costano (m)
const CV_STACK := 1.8          # meta entro tanto dalla linea di passaggio di un compagno (o viceversa) = stessa linea (m)
const CV_FREE := 8.0           # dal suo posto ci si allontana liberi fino a tanto (m)
const CV_TOWARD_R := 15.0      # la corsa verso il portatore conta se la meta è entro tanto da lui (m)
const CV_PATH_R := 1.6         # corsa che passa entro tanto da un avversario = addosso (m)
const CV_LINEA_M := 2.0        # punta entro tanto dalla linea del fuorigioco = sulla linea (m)
const CV_KEEP_R := 2.5         # meta nuova entro tanto da quella attuale = la stessa (isteresi) (m)
const CV_SPRINT := 8.0         # meta più lontana di tanto: di corsa (m)
const CV_CARRIER_T := 0.7      # zona del portatore: dove sarà fra tanto (s)
const CV_DECOY_R := 4.0        # movimento a vuoto: marcatore entro tanto ...
const CV_DECOY_LANE := 1.6     # ... che sta sulla linea portatore-compagno ...
const CV_DECOY_GAIN := 4.0     # ... e meta che si allontana da quella linea di almeno tanto (m)
const CV_ANCHOR_K := {"D": 2.5, "C": 1.0, "A": 0.6} # freno del posto per gruppo
# direzioni dei candidati scritte come numeri (niente sin/cos: stessi bit su ogni telefono, serve al 1 contro 1)
const RING_DIR := [[0.8660254037844387, 0.5], [0.0, 1.0], [-0.8660254037844387, 0.5], [-0.8660254037844387, -0.5],
	[0.0, -1.0], [0.8660254037844387, -0.5]]                  # anello intorno al posto, ogni 60°
const STEP_DIR := [[1.0, 0.0], [0.0, 1.0], [-1.0, 0.0], [0.0, -1.0]] # piccoli passi
# appoggio: (di lato, in avanti) rispetto al verso d'attacco, a 50° e a 100° dalla direzione della porta
const SUP_DIR := [[0.766044443118978, 0.6427876096865394], [-0.766044443118978, 0.6427876096865394],
	[0.984807753012208, -0.17364817766693], [-0.984807753012208, -0.17364817766693]]

# ------------------------------------------------------------ pesi (tools/allena_cervello.gd)
const W_CTRL := 0.46           # per secondo di anticipo sugli avversari (tra −1,5 e 1,5)
const W_SPACE := 0.25          # per metro di spazio libero intorno (fino a 8 m)
const W_LANE := 0.47           # margine della linea di passaggio dal portatore (tra −2 e 2 m) ...
const W_LANE_OK := 0.63        # ... più tanto se è libera
const W_LANE2 := 0.43          # linea libera anche dal probabile prossimo portatore (terzo uomo)
const W_THREAT := 4.0          # minaccia della meta (0..1: vicinanza e angolo verso la porta)
const W_GAIN := 0.12           # per metro più avanti del portatore (tra −15 e 25)
const W_NEAR := 0.35           # per metro sotto CV_NEAR dal portatore (anche dove sarà)
const W_FAR := 0.1             # per metro oltre CV_FAR dal portatore
const W_CROWD := 0.3           # per metro sotto CV_SPACE da ogni compagno (dalla sua meta)
const W_STACK := 0.89          # per ogni compagno sulla stessa linea di passaggio
const W_ANCHOR := 0.15         # per metro oltre CV_FREE dal suo posto (× CV_ANCHOR_K del gruppo)
const W_TOWARD := 0.25         # per metro di avvicinamento al portatore libero che ha opzioni
const W_SUPPORT := 1.5         # appoggio quando serve (portatore pressato o senza linee), per i due più vicini
const W_BLIND := 0.8           # meta sul lato cieco del difensore più vicino (dalla parte opposta al pallone)
const W_PATH := 1.2            # corsa che passa addosso a un avversario
const W_RUN := 1.5             # taglio in profondità al momento giusto (portatore libero che guarda avanti, spazio dietro)
const W_WIDTH := 1.33          # ampiezza sulla fascia se nessun compagno la tiene già
const W_KEEP := 0.6            # isteresi: premio della meta attuale
const W_DECOY := 0.49          # movimento a vuoto che porta via il marcatore dalla linea di un compagno
const W_LINEA := 0.8           # punte: meta sulla linea del fuorigioco (tengono alta la difesa e attaccano la profondità)
const PESI := {"ctrl": W_CTRL, "space": W_SPACE, "lane": W_LANE, "lane_ok": W_LANE_OK, "lane2": W_LANE2,
	"threat": W_THREAT, "gain": W_GAIN, "near": W_NEAR, "far": W_FAR, "crowd": W_CROWD, "stack": W_STACK,
	"anchor": W_ANCHOR, "toward": W_TOWARD, "support": W_SUPPORT, "blind": W_BLIND, "path": W_PATH, "run": W_RUN,
	"width": W_WIDTH, "keep": W_KEEP, "decoy": W_DECOY, "linea": W_LINEA}

# tipi di meta
const K_POSTO := 0
const K_TAGLIO := 1
const K_APPOGGIO := 2
const K_LARGO := 3
const K_SMARCA := 4

var cervelloOn: Array = [false, false]
var cvW: Dictionary = PESI.duplicate()
# stato della squadra col pallone (ricalcolato ogni 0,1 s con computeChasers): portatore pressato, linee libere,
# probabile prossimo portatore, portatore pronto a giocare in avanti
var cvPress: Array = [false, false]
var cvOpz: Array = [0, 0]
var cvNext: Array = [null, null]
var cvPronto: Array = [false, false]


## opzioni del Match: "cervello" true/false (o [bool, bool] per squadra) e "cervelloPesi" {nome: valore} (allenamento)
func cervelloOpzioni(o: Dictionary) -> void:
	var v: Variant = o.get("cervello", false)
	if v is Array:
		cervelloOn = [bool(v[0]), bool(v[1])]
	else:
		cervelloOn = [bool(v), bool(v)]
	var pw: Variant = o.get("cervelloPesi")
	if pw is Dictionary:
		for k: String in pw:
			if cvW.has(k):
				cvW[k] = float(pw[k])
			else:
				push_warning("cervello: peso sconosciuto %s" % k)


# ------------------------------------------------------------ stato della squadra col pallone
func computeChasers() -> void:
	super()
	if cervelloOn[0] or cervelloOn[1]:
		_cvStato()


func _cvStato() -> void:
	var c := ball.owner
	if c == null:
		return
	var tm := c.team
	if not cervelloOn[tm]:
		return
	var dir: float = -1.0 if tm else 1.0
	cvPress[tm] = nearOpp(c.x, c.y, tm) < CV_PRESS
	var n: int = 0
	var best: R.Player = null
	var bs: float = -1e9
	for q: R.Player in players:
		if q.team != tm or q == c or q.off or q.pos == "P" or q.state != "play":
			continue
		var d: float = C.hyp(q.x - c.x, q.y - c.y)
		if d < CV_LANE_MIN or d > CV_LANE_MAX:
			continue
		if lane(c.x, c.y, q.x, q.y, tm, CV_LANE_V) <= 0.0:
			continue
		n += 1
		var s: float = (q.y - c.y) * dir + minf(nearOpp(q.x, q.y, tm), 8.0)
		if s > bs:
			bs = s
			best = q
	cvOpz[tm] = n
	cvNext[tm] = best
	var vf: float = c.vy * dir
	cvPronto[tm] = not cvPress[tm] and (c.fy * dir > 0.2 or vf > 1.0)


# ------------------------------------------------------------ movimento senza palla
func support(p: R.Player) -> void:
	var tm := p.team
	if not cervelloOn[tm] or phase != "play" or p.pos == "P":
		super(p)
		return
	var b := ball
	var c := b.owner
	if c == null and allungoDi(tm):
		c = b.kick.kicker # pallone allungato dallo Scatto: per gli altri resta di chi lo rincorre
	if c != null and c.team == tm and c != p:
		_cvPensa(p, c)
		return
	# nostro passaggio in volo: si tiene la meta; chi tagliava continua oltre la linea (il fuorigioco è già deciso)
	if c == null and b.kick != null and b.kick.team == tm and b.kick.type != "shot" and p.cvC != null:
		var dir: float = -1.0 if tm else 1.0
		p.tx = p.cvX
		p.ty = p.cvY
		if p.cvK == K_TAGLIO:
			p.ty = minf(p.cvY * dir + CV_RUN_OLTRE, HL - 5.0) * dir
			p.sprint = true
		return
	super(p)


func _cvPensa(p: R.Player, c: R.Player) -> void:
	if p.cvC != c:
		p.cvC = c
		p.cvT = minf(p.cvT, CV_NEW_C + p.i * CV_STAGGER * 0.5)
		p.cvX = p.x
		p.cvY = p.y
		p.cvK = K_POSTO
	p.cvT -= dtT
	if p.cvT <= 0.0:
		p.cvT = CV_THINK + fposmod(p.i * CV_STAGGER + p.team * 0.019, 0.12)
		_cvScegli(p, c)
	var tm := p.team
	var dir: float = -1.0 if tm else 1.0
	var tx: float = p.cvX
	var ty: float = p.cvY
	# mai oltre la linea del fuorigioco (la linea si muove tra un pensiero e l'altro)
	var cap: float = maxf(offLine[tm] - CV_OFF_GAP, ball.y * dir)
	if ty * dir > cap:
		ty = cap * dir
	p.tx = C.clamp_(tx, -HW + 1.0, HW - 1.0)
	p.ty = C.clamp_(ty, -HL + 1.0, HL - 1.0)
	var dist: float = C.hyp(p.tx - p.x, p.ty - p.y)
	if dist > CV_SPRINT or (p.cvK == K_TAGLIO and cvPronto[tm] and dist > 3.0) or (p.cvK == K_APPOGGIO and cvPress[tm] and dist > 3.0):
		p.sprint = true


## sceglie la meta migliore tra i candidati
func _cvScegli(p: R.Player, c: R.Player) -> void:
	var tm := p.team
	var dir: float = -1.0 if tm else 1.0
	var b := ball
	var an := anchor(p)
	var ax: float = an[0]
	var ay: float = an[1]
	var cap: float = maxf(offLine[tm] - CV_OFF_GAP, b.y * dir)
	var cand: Array = [] # [x, y, tipo]
	cand.append([p.cvX, p.cvY, p.cvK])
	cand.append([ax, ay, K_POSTO])
	var rr: float = CV_RING_D if p.pos == "D" else CV_RING
	for u: Array in RING_DIR:
		cand.append([ax + float(u[0]) * rr, ay + float(u[1]) * rr, K_POSTO])
	for u2: Array in STEP_DIR:
		cand.append([p.x + float(u2[0]) * CV_STEP, p.y + float(u2[1]) * CV_STEP, K_POSTO])
	# smarcamento: lontano dal marcatore
	var mk: R.Player = _cvVicino(p.x, p.y, tm)
	if mk != null:
		var dm: float = C.hyp(p.x - mk.x, p.y - mk.y)
		if dm < CV_MARK_R and dm > 0.05:
			cand.append([p.x + (p.x - mk.x) / dm * CV_UNMARK, p.y + (p.y - mk.y) / dm * CV_UNMARK, K_SMARCA])
	# taglio in profondità (non i difensori): sulla linea, sul lato cieco del difensore davanti, dritto e in diagonale
	if p.pos != "D":
		var dd: R.Player = _cvDifensoreDavanti(p, tm, dir)
		if dd != null:
			var lb: float = b.x - dd.x
			var s: float = -signf(lb) if absf(lb) > 1.0 else (signf(dd.x - b.x) if absf(dd.x - b.x) > 0.01 else signf(p.x - dd.x))
			if s == 0.0:
				s = 1.0 if p.i % 2 else -1.0
			cand.append([dd.x + s * CV_RUN_SIDE, cap * dir, K_TAGLIO])
			cand.append([dd.x + s * (CV_RUN_SIDE + CV_RUN_LARGO), cap * dir, K_TAGLIO])
		# dritto e in diagonale solo se nessun difensore gli sta davanti: con lui davanti si taglia sul suo lato cieco
		if dd == null or absf(dd.x - p.x) > CV_RUN_DAVANTI:
			cand.append([p.x, cap * dir, K_TAGLIO])
			cand.append([p.x * 0.6, cap * dir, K_TAGLIO])
	# ampiezza: sulla sua fascia
	if absf(ax) > 10.0:
		cand.append([signf(ax) * (HW - CV_WIDE), ay, K_LARGO])
	# appoggio: vicino al portatore, davanti di traverso e di lato (i due più vicini ai lati di p)
	for u3: Array in SUP_DIR:
		var sx: float = c.x + float(u3[0]) * CV_SUP_R
		var sy: float = c.y + float(u3[1]) * dir * CV_SUP_R
		if (sx - c.x) * (p.x - c.x) >= -4.0:
			cand.append([sx, sy, K_APPOGGIO])
	# valutazione
	var ctx := _cvContesto(p, c, tm, dir)
	var best: Array = cand[0]
	var bs: float = -1e18
	for q: Array in cand:
		var qx: float = C.clamp_(float(q[0]), -HW + 1.5, HW - 1.5)
		var qy: float = C.clamp_(float(q[1]), -HL + 2.0, HL - 2.0)
		if qy * dir > cap:
			qy = cap * dir
		var sc: float = _cvPunti(p, c, qx, qy, int(q[2]), ax, ay, ctx)
		if sc > bs:
			bs = sc
			best = [qx, qy, q[2]]
	p.cvX = best[0]
	p.cvY = best[1]
	p.cvK = int(best[2])


## dati comuni a tutti i candidati di p (posizioni e velocità degli avversari e mete dei compagni copiate una volta
## sola: il punteggio di ogni candidato non chiama più vmax() né segInfo(), che allocano e costano)
func _cvContesto(p: R.Player, c: R.Player, tm: int, dir: float) -> Dictionary:
	var hl: Array = helpers[tm]
	var aiuto: bool = (cvPress[tm] or cvOpz[tm] < CV_FREE_OPZ) and hl.has(p)
	var nxt: R.Player = cvNext[tm]
	if nxt == p or nxt == null or nxt.off:
		nxt = null
	var ox := PackedFloat64Array()
	var oy := PackedFloat64Array()
	var ov := PackedFloat64Array()
	var og := PackedByteArray()
	for o: R.Player in players:
		if o.team != tm and not o.off:
			ox.append(o.x)
			oy.append(o.y)
			ov.append(vmax(o))
			og.append(1 if o.pos == "P" else 0)
	# compagni (mete) e linea di passaggio del portatore che chiude il mio marcatore (movimento a vuoto)
	var mx := PackedFloat64Array()
	var my := PackedFloat64Array()
	var mc := PackedFloat64Array()
	for r: R.Player in players:
		if r.team == tm and r != p and r != c and not r.off and r.pos != "P":
			mx.append(r.tx)
			my.append(r.ty)
			mc.append(C.hyp(r.tx - c.x, r.ty - c.y))
	var decoy: Variant = null
	var mk: R.Player = _cvVicino(p.x, p.y, tm)
	if mk != null and C.hyp(mk.x - p.x, mk.y - p.y) < CV_DECOY_R:
		for k in mx.size():
			var si := C.segInfo(mk.x, mk.y, c.x, c.y, mx[k], my[k])
			if si[1] > 0.1 and si[1] < 0.9 and si[0] < CV_DECOY_LANE:
				decoy = [c.x, c.y, mx[k], my[k], C.segInfo(p.x, p.y, c.x, c.y, mx[k], my[k])[0]]
				break
	var sa: Stili.Att = stA[tm]
	var kRun: float = 1.3 if (sa.contro or sa.lanci) else (0.7 if sa.poss else 1.0)
	var kWide: float = 1.6 if sa.fasce else 1.0
	var kNear: float = 0.6 if sa.poss else 1.0
	return {"aiuto": aiuto, "nxt": nxt, "decoy": decoy, "ox": ox, "oy": oy, "ov": ov, "og": og, "mx": mx, "my": my, "mc": mc,
		"cpx": c.x + c.vx * CV_CARRIER_T, "cpy": c.y + c.vy * CV_CARRIER_T, "dpc": C.hyp(p.x - c.x, p.y - c.y),
		"vp": vmax(p), "kRun": kRun, "kWide": kWide, "kNear": kNear,
		"space": HL - maxf(offLine[tm], ball.y * dir), "cap": maxf(offLine[tm] - CV_OFF_GAP, ball.y * dir), "anchorK": float(CV_ANCHOR_K.get(p.pos, 1.0))}


## distanza del punto (px, py) dal segmento a-b e posizione t (0..1) lungo il segmento: gli stessi conti di
## C.segInfo, senza creare un array a ogni chiamata (risultato in _sgD / _sgT)
var _sgD: float = 0.0
var _sgT: float = 0.0


func _cvSeg(px: float, py: float, ax: float, ay: float, bx: float, by: float) -> void:
	var dx: float = bx - ax
	var dy: float = by - ay
	var l2: float = C.orf(dx * dx + dy * dy, 1e-9)
	var t: float = C.clamp_(((px - ax) * dx + (py - ay) * dy) / l2, 0.0, 1.0)
	_sgT = t
	_sgD = C.hyp(px - (ax + dx * t), py - (ay + dy * t))


## lane() di base.gd con gli avversari già copiati (stessi conti, stesso risultato)
func _cvLane(x1: float, y1: float, x2: float, y2: float, ctx: Dictionary) -> float:
	var ox: PackedFloat64Array = ctx.ox
	var oy: PackedFloat64Array = ctx.oy
	var ov: PackedFloat64Array = ctx.ov
	var D: float = C.hyp(x2 - x1, y2 - y1)
	var m: float = 9.0
	for k in ox.size():
		_cvSeg(ox[k], oy[k], x1, y1, x2, y2)
		var d: float = _sgD
		var tt: float = _sgT
		var s: float = tt * D
		if s < 1.5:
			if tt > 0.0 and d < 1.1:
				var mm: float = d - 1.1
				if mm < m:
					m = mm
			continue
		if tt >= 0.985:
			var mm2: float = d - 1.0
			if mm2 < m:
				m = mm2
			continue
		var mar: float = d - (0.9 + maxf(0.0, s / CV_LANE_V - 0.2) * ov[k] * 0.75)
		if mar < m:
			m = mar
	return m


## punteggio della meta (qx, qy) per p
func _cvPunti(p: R.Player, c: R.Player, qx: float, qy: float, kind: int, ax: float, ay: float, ctx: Dictionary) -> float:
	var tm := p.team
	var dir: float = -1.0 if tm else 1.0
	var w := cvW
	var sc: float = 0.0
	var ox: PackedFloat64Array = ctx.ox
	var oy: PackedFloat64Array = ctx.oy
	var ov: PackedFloat64Array = ctx.ov
	var og: PackedByteArray = ctx.og
	# punto valutato: la meta, o per il taglio dove arriverà il filtrante oltre la linea (lo spazio che conta è dietro
	# la difesa, e i difensori devono girarsi)
	var ex: float = qx
	var ey: float = qy
	var turnO: float = 0.0
	if kind == K_TAGLIO:
		ey = minf(qy * dir + CV_RUN_OLTRE, HL - 5.0) * dir
		turnO = CV_TURN_DEF
	# chi arriva prima: io (col costo del cambio di verso) contro il più rapido di loro
	var dp: float = C.hyp(ex - p.x, ey - p.y)
	var tp: float = dp / float(ctx.vp)
	var v: float = C.hyp(p.vx, p.vy)
	if v > 1.0 and dp > 0.5:
		var cs: float = (p.vx * (ex - p.x) + p.vy * (ey - p.y)) / (v * dp)
		tp += CV_TURN * (1.0 - cs) * 0.5
	var to: float = 99.0
	var space: float = 99.0
	for k in ox.size():
		var d: float = C.hyp(ox[k] - ex, oy[k] - ey)
		if d < space:
			space = d
		var t: float = d / ov[k] + CV_REACT + (turnO if og[k] == 0 else 0.0)
		if t < to:
			to = t
	sc += float(w.ctrl) * C.clamp_(to - tp, -1.5, 1.5)
	sc += float(w.space) * minf(space, 8.0)
	# linea di passaggio dal portatore (e dal probabile prossimo)
	var ln: float = _cvLane(c.x, c.y, ex, ey, ctx)
	sc += float(w.lane) * C.clamp_(ln, -2.0, 2.0) + (float(w.lane_ok) if ln > 0.0 else 0.0)
	var nxt: R.Player = ctx.nxt
	if nxt != null and float(w.lane2) != 0.0 and C.hyp(ex - nxt.x, ey - nxt.y) > CV_LANE_MIN:
		if _cvLane(nxt.x, nxt.y, ex, ey, ctx) > 0.0:
			sc += float(w.lane2)
	# minaccia e guadagno
	sc += float(w.threat) * minaccia(ex, ey, dir)
	sc += float(w.gain) * C.clamp_((ey - c.y) * dir, -15.0, 25.0)
	# distanza dal portatore (e dalla sua zona, dove sta correndo)
	var dcq: float = C.hyp(qx - c.x, qy - c.y)
	var dz: float = minf(dcq, C.hyp(qx - float(ctx.cpx), qy - float(ctx.cpy)))
	var aiuto: bool = ctx.aiuto
	if dz < CV_NEAR and not (aiuto and kind == K_APPOGGIO):
		sc -= float(w.near) * float(ctx.kNear) * (CV_NEAR - dz)
	if dcq > CV_FAR:
		sc -= float(w.far) * (dcq - CV_FAR)
	# corsa incontro al portatore libero che ha già opzioni
	if not aiuto and dcq < CV_TOWARD_R:
		var acc: float = float(ctx.dpc) - dcq
		if acc > 0.0:
			sc -= float(w.toward) * acc
	if aiuto and kind == K_APPOGGIO and ln > 0.0:
		sc += float(w.support)
	# compagni: stesso spazio e stessa linea di passaggio
	var mx: PackedFloat64Array = ctx.mx
	var my: PackedFloat64Array = ctx.my
	var mc: PackedFloat64Array = ctx.mc
	var largo_libero: bool = true
	for k in mx.size():
		var rx: float = mx[k]
		var ry: float = my[k]
		if absf(rx) > HW - 8.0 and signf(rx) == signf(qx) and absf(ry - qy) < 20.0:
			largo_libero = false
		var dr: float = C.hyp(rx - qx, ry - qy)
		if dr < CV_SPACE:
			sc -= float(w.crowd) * (CV_SPACE - dr)
		if dcq > CV_LANE_MIN:
			_cvSeg(rx, ry, c.x, c.y, qx, qy)
			if _sgT > 0.15 and _sgT < 0.9 and _sgD < CV_STACK:
				sc -= float(w.stack)
				continue
		if mc[k] > CV_LANE_MIN:
			_cvSeg(qx, qy, c.x, c.y, rx, ry)
			if _sgT > 0.15 and _sgT < 0.9 and _sgD < CV_STACK:
				sc -= float(w.stack)
	# posto della formazione come freno
	var da: float = C.hyp(qx - ax, qy - ay)
	if da > CV_FREE:
		sc -= float(w.anchor) * float(ctx.anchorK) * (da - CV_FREE)
	# la corsa non passa addosso a un avversario; lato cieco del difensore più vicino alla meta
	if dp > 2.0:
		for k in ox.size():
			if og[k] == 1:
				continue
			_cvSeg(ox[k], oy[k], p.x, p.y, qx, qy)
			if _sgT > 0.08 and _sgT < 0.95 and _sgD < CV_PATH_R:
				sc -= float(w.path)
				break
	if (qy - p.y) * dir > 2.0:
		var kb: int = -1
		var bd: float = 1e9
		for k in ox.size():
			var d2: float = C.hyp(ox[k] - qx, oy[k] - qy)
			if d2 < bd:
				bd = d2
				kb = k
		if kb >= 0 and og[kb] == 0 and bd < 8.0:
			var lb: float = ball.x - ox[kb]
			if absf(lb) > 1.0 and signf(qx - ox[kb]) != signf(lb):
				sc += float(w.blind)
	# tipi di meta
	if kind == K_TAGLIO and cvPronto[tm] and float(ctx.space) > CV_RUN_SPACE:
		sc += float(w.run) * float(ctx.kRun)
	if kind == K_LARGO and largo_libero:
		sc += float(w.width) * float(ctx.kWide)
	var dec: Variant = ctx.decoy
	if dec != null:
		_cvSeg(qx, qy, float(dec[0]), float(dec[1]), float(dec[2]), float(dec[3]))
		if _sgD > float(dec[4]) + CV_DECOY_GAIN:
			sc += float(w.decoy)
	if p.pos == "A" and qy * dir > float(ctx.cap) - CV_LINEA_M:
		sc += float(w.linea)
	# isteresi
	if C.hyp(qx - p.cvX, qy - p.cvY) < CV_KEEP_R:
		sc += float(w.keep)
	return sc


## minaccia di un punto (0..1): vicino alla porta avversaria e in mezzo vale di più
static func minaccia(x: float, y: float, dir: float) -> float:
	var dy: float = absf(dir * HL - y)
	var dg: float = C.hyp(x, dy)
	var vic: float = C.clamp_(1.0 - (dg - 8.0) / 40.0, 0.0, 1.0)
	var ang: float = dy / maxf(dg, 0.1)
	return vic * vic * (0.5 + 0.5 * ang)


## avversario di movimento più vicino a (x, y)
func _cvVicino(x: float, y: float, tm: int) -> R.Player:
	var best: R.Player = null
	var bd: float = 1e9
	for o: R.Player in players:
		if o.team == tm or o.off:
			continue
		var d: float = C.hyp(o.x - x, o.y - y)
		if d < bd:
			bd = d
			best = o
	return best


## difensore della linea davanti a p (più avanti di lui verso la porta, entro 15 m di lato): per il taglio sul lato cieco
func _cvDifensoreDavanti(p: R.Player, tm: int, dir: float) -> R.Player:
	var best: R.Player = null
	var bd: float = 1e9
	for o: R.Player in players:
		if o.team == tm or o.off or o.pos == "P":
			continue
		var fwd: float = (o.y - p.y) * dir
		if fwd < -2.0 or fwd > 18.0 or absf(o.x - p.x) > 15.0:
			continue
		var d: float = C.hyp(o.x - p.x, o.y - p.y)
		if d < bd:
			bd = d
			best = o
	return best
