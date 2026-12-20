# Zone di movimento (Luis 2026-12-04: "dai a ogni giocatore dei quadrati (ovviamente invisibili) per cui hanno dei
# massimi range di movimento. Poi quei quadrati si spostano in base alle istruzioni date. Ovviamente se difendo e
# quel giocatore lo muovo io allora può andare, ma finita la linea lui torna alla sua posizione", con una foto di una
# griglia di caselle accese per ruolo). Opzione "zone" del Match (predefinita false, la accende il gioco tranne lezioni
# e prove di tiro; spenta = motore identico).
# Poi (Luis 2026-12-04, "più che un quadrato farei delle zone che deve coprire. Hai presente quelle di fc 27? In pratica
# le istruzioni offensive e difensive del giocatore fanno cambiare forma a questi quadrati, o anche il numero"):
# il campo è una griglia di COLONNE × RIGHE caselle: 5 corsie (fascia, mezzo spazio, centro, mezzo spazio, fascia) e
# 6 fasce di ~16,7 m dalla propria linea di fondo (riga 0 = la propria area, riga 5 = quella avversaria). Ogni ruolo ha
# la FORMA delle caselle che copre senza palla (CASELLE_DIF) e con la palla (CASELLE_ATT): pezzi [colonne verso il
# centro dalla sua corsia (negativo = verso la fascia), prima riga, ultima riga]; chi sta nella corsia centrale si
# allarga da tutte e due le parti. Ogni istruzione aggiunge o toglie pezzi (ISTR_ZONA): cambia forma e numero delle
# caselle. Dopo la scelta della meta (assign) la meta finisce nel punto più vicino delle sue caselle; marca solo chi sta
# nelle sue caselle (zonaMarca) ed esce sul portatore solo se è nelle sue caselle (zonaPen). Restano liberi: chi ha il
# pallone, chi la persona muove col dito o con una linea disegnata (finita la linea torna nella zona), chi va sul
# pallone libero o lo riceve, chi pressa, copre o esce sul portatore, le marcature sugli angoli, i colpi di testa, il
# portiere. Niente numeri casuali. Le caselle si possono chiedere anche senza partita (caselle_ruolo) per disegnarle.
extends "istruzioni_gioco.gd"

const COLONNE := 5
const RIGHE := 6
## ruoli larghi (la corsia del posto è la fascia)
const LARGHI := ["TD", "TS", "ED", "ES", "QD", "QS", "AD", "AS"]
## forma senza palla: pezzi [colonne verso il centro, prima riga, ultima riga]
const CASELLE_DIF := {
	"T": [[0, 0, 2], [1, 0, 1]],               # terzino: la sua fascia fino a centrocampo, dentro solo vicino all'area
	"Q": [[0, 0, 3], [1, 0, 1]],               # quinto della difesa a tre: tutta la fascia nostra
	"E": [[0, 1, 3], [1, 2, 2]],               # esterno di centrocampo
	"A": [[0, 2, 5], [1, 4, 5]],               # ala: la fascia dalla trequarti nostra in su, dentro sul terzino avversario
	"DC": [[0, 0, 2], [1, 0, 1], [-1, 0, 0]],  # centrale: la sua corsia e l'area
	"CDC": [[0, 1, 3], [1, 1, 2], [-1, 1, 1]], # mediano: davanti alla difesa
	"CC": [[0, 1, 3], [1, 2, 3]],
	"COC": [[0, 2, 3], [1, 3, 3]],             # trequartista: dietro le punte, una fascia larga tre corsie
	"ATT": [[0, 3, 5], [1, 4, 4]],
}
## forma con la palla
const CASELLE_ATT := {
	"T": [[0, 0, 4], [1, 1, 2]],
	"Q": [[0, 1, 5], [1, 2, 3]],
	"E": [[0, 1, 5], [1, 2, 4]],
	"A": [[0, 3, 5], [1, 3, 5]],
	"DC": [[0, 0, 3], [1, 0, 2]],
	"CDC": [[0, 1, 3], [1, 1, 3]],
	"CC": [[0, 1, 4], [1, 2, 4]],
	"COC": [[0, 2, 5], [1, 3, 5]],
	"ATT": [[0, 3, 5], [1, 3, 5]],
}
## dove porta il pallone quando ce l'ha lui (Luis 2026-12-06: "aggiungi una terza immagine per conduzione palla"): solo
## da vedere nei menu, il motore lo fa già con le istruzioni "Con la palla" (istruzioni_gioco.gd _guidaX, _conPalla)
const CASELLE_COND := {
	"T": [[0, 0, 3]],
	"Q": [[0, 1, 4]],
	"E": [[0, 2, 4], [1, 3, 3]],
	"A": [[0, 3, 5], [1, 4, 5]],
	"DC": [[0, 0, 1]],
	"CDC": [[0, 1, 2]],
	"CC": [[0, 2, 3]],
	"COC": [[0, 3, 4], [1, 4, 4]],
	"ATT": [[0, 4, 5], [1, 5, 5]],
}
## istruzioni "Con la palla" → scelta → pezzi della conduzione (come ISTR_ZONA, senza fase)
const ISTR_COND := {
	"palla_fascia": {"fondo": [["+", 0, 3, 5], ["-", 1, 0, 5]], "accentra": [["+", 1, 2, 4], ["-", 0, 4, 5]]},
	"palla_ala": {"fondo": [["+", 0, 4, 5], ["-", 1, 3, 5]], "rientra": [["+", 1, 4, 5], ["+", 2, 5, 5], ["-", 0, 5, 5]]},
	"palla_att": {"sponda": [["+", 0, 3, 3], ["-", 0, 5, 5], ["-", 1, 5, 5]], "punta": [["+", 0, 3, 5], ["-", 1, 4, 5]]},
	"imposta": {"semplice": [["-", 0, 1, 1]], "imposta": [["+", 0, 2, 2]]},
	"con_palla": {"semplice": [["-", 0, 3, 5], ["-", 1, 4, 5]], "porta": [["+", 0, 2, 4]]},
}
## istruzione → scelta → [fase ("d" senza palla, "a" con la palla), pezzi ["+" aggiunge / "-" toglie, colonne verso
## il centro, prima riga, ultima riga]...]; Equilibrato = niente
const ISTR_ZONA := {
	# con la palla (stile di conduzione: dove va col pallone)
	"palla_fascia": {"fondo": ["a", ["+", 0, 3, 5], ["-", 1, 3, 4]], "accentra": ["a", ["+", 1, 2, 4], ["-", 0, 4, 5]]},
	"palla_ala": {"fondo": ["a", ["+", 0, 3, 5], ["-", 1, 3, 3]], "rientra": ["a", ["+", 2, 4, 5], ["-", 0, 5, 5]]},
	"palla_att": {"sponda": ["a", ["+", 0, 2, 2], ["+", 1, 2, 2]], "punta": ["a", ["-", 1, 3, 3]]},
	"imposta": {"semplice": ["a", ["-", 0, 3, 3]], "imposta": ["a", ["+", 0, 3, 3], ["+", 1, 3, 3]]},
	# fase offensiva
	"spinta": {"bloccato": ["a", ["-", 0, 3, 5], ["-", 1, 2, 5], ["+", 1, 0, 0]], "sovrapposizione": ["a", ["+", 0, 5, 5], ["+", 1, 3, 3]]},
	"salita": {"linea": ["a", ["-", 0, 3, 5], ["-", 1, 2, 5]], "sale": ["a", ["+", 0, 4, 4], ["+", 1, 3, 3]]},
	"mediano": {"abbassa": ["a", ["+", 0, 0, 0], ["-", 0, 3, 3], ["-", 1, 3, 3]], "accompagna": ["a", ["+", 0, 4, 4], ["+", 1, 4, 4]]},
	"mezzala": {"copertura": ["a", ["-", 0, 4, 4], ["-", 1, 4, 4]], "box": ["a", ["+", 0, 5, 5]]},
	"ampiezza": {"linea": ["a", ["-", 1, 0, 5]], "dentro": ["a", ["+", 1, 2, 5], ["-", 0, 5, 5]]},
	"area": {"tra_linee": ["a", ["-", 0, 5, 5], ["-", 1, 5, 5]], "inserimento": ["a", ["-", 0, 2, 2], ["-", 1, 3, 3]]},
	"cross": {"fuori": ["a", ["-", 1, 5, 5]], "secondo_palo": ["a", ["+", 2, 4, 5]]},
	"movimento": {"incontro": ["a", ["+", 0, 2, 2], ["-", 0, 5, 5]], "profondita": ["a", ["-", 0, 3, 3], ["-", 1, 3, 3]]},
	# fase difensiva
	"marcatura": {"copre": ["d", ["-", 0, 2, 5], ["-", 1, 1, 5]], "stretta": ["d", ["+", 0, 3, 3]]},
	"pressing": {"posizione": ["d", ["-", 1, 3, 3]], "pressa": ["d", ["+", 0, 4, 4], ["+", 1, 4, 4]]},
	"ripiego": {"alto": ["d", ["-", 0, 1, 1], ["+", 0, 4, 4]], "torna": ["d", ["+", 0, 0, 0], ["+", 1, 1, 1]]},
	"ripiego_coc": {"alto": ["d", ["-", 0, 2, 2], ["+", 0, 4, 4]], "aiuta": ["d", ["+", 0, 1, 1], ["+", 1, 2, 2]]},
	"pressione": {"resta": ["d", ["-", 0, 2, 2], ["-", 1, 2, 2]], "pressa": ["d", ["+", 1, 5, 5]]},
}
const ZONA_MARGINE := 1.5      # m: la meta resta dentro le caselle di tanto dai bordi (niente corse lungo il bordo)
const ZONA_PRESSA_M := 6.0     # m: chi ha il portatore entro tanto dalle sue caselle può andargli addosso ...
const ZONA_PEN := 20.0         # ... gli altri si scelgono come se fossero più lontani di tanto (più i metri fuori)
const ZONA_MARCA_M := 3.0      # m: marca solo chi sta entro tanto dalle sue caselle senza palla
## rientro dal fuorigioco (Luis 2026-12-04: "in attacco a volte i giocatori vanno in area e rimangono lì in
## fuorigioco"): la linea avversaria sale o il portatore rallenta, chi corre in area si trova oltre la linea con la meta
## appena dietro e ci torna camminando (misura tools/misura_fuorigioco.gd: 95% in area, meta quasi sempre dietro). Col
## pallone di un compagno chi è oltre di FUORI_OLTRE torna di corsa FUORI_RIENTRO dietro la linea.
const FUORI_OLTRE := 0.3
const FUORI_RIENTRO := 1.5

var zoneOn: bool = false


func zoneOpzioni(o: Dictionary) -> void:
	zoneOn = bool(o.get("zone", false))


## ruolo per la zona: quello del posto se c'è, altrimenti dal gruppo (pos) e da quanto è largo il posto; l'esterno di
## centrocampo di una squadra con tre difensori è un quinto (QD/QS)
func ruoloZona(p: R.Player) -> String:
	var r := p.ruolo
	if r == "" or not (r in LARGHI or CASELLE_DIF.has(r)):
		var largo: bool = absf(p.bx) > 0.6
		var dx: bool = p.bx > 0.0
		match p.pos:
			"D":
				r = ("TD" if dx else "TS") if largo else "DC"
			"C":
				r = ("ED" if dx else "ES") if largo else "CC"
			"A":
				r = ("AD" if dx else "AS") if largo else "ATT"
			_:
				return ""
	if (r == "ED" or r == "ES") and back3[p.team]:
		r = "QD" if r == "ED" else "QS"
	return r


## ruolo per le zone nei menu: l'esterno di centrocampo con tre difensori è un quinto (come ruoloZona in partita)
static func ruolo_menu(r: String, tre_dietro: bool) -> String:
	if tre_dietro and (r == "ED" or r == "ES"):
		return "QD" if r == "ED" else "QS"
	return r


## fase in cui conta la scelta ch dell'istruzione k ("a" con la palla, "d" senza), "" se non cambia le zone
static func fase_istr(k: String, ch: String) -> String:
	var v: Variant = ISTR_ZONA.get(k, {}).get(ch)
	return "" if v == null else String(v[0])


## l'istruzione k cambia le zone con almeno una scelta?
static func istr_di_zona(k: String) -> bool:
	return ISTR_ZONA.has(k)


## l'istruzione k cambia la conduzione palla?
static func istr_di_conduzione(k: String) -> bool:
	return ISTR_COND.has(k)


static func _chiave(r: String) -> String:
	return r.substr(0, 1) if r in LARGHI else r


## colonna della griglia (0 = fascia sinistra, 4 = fascia destra) di una x del campo
static func colonna(x: float) -> int:
	return clampi(int(floor((x / HW + 1.0) * 0.5 * COLONNE)), 0, COLONNE - 1)


## caselle del giocatore adesso: Array di Vector2i (colonna, riga); riga 0 = la sua area, riga 5 = quella avversaria
func caselle(p: R.Player, attacca: bool) -> Array:
	if p.pos == "P":
		return []
	return caselle_ruolo(ruoloZona(p), p.bx, p.src.get("istr"), attacca)


## caselle della conduzione palla di un ruolo (solo per i menu, vedi CASELLE_COND)
static func caselle_conduzione(r: String, bx: float, istr: Variant) -> Array:
	if r == "" or not CASELLE_COND.has(_chiave(r)):
		return []
	var c: int = colonna(bx * HW)
	var verso: int = -1 if bx > 0.0 else 1
	var centro: bool = c == COLONNE / 2
	var celle := {}
	for e: Array in CASELLE_COND[_chiave(r)]:
		_pezzo(celle, c, verso, centro, int(e[0]), int(e[1]), int(e[2]), true)
	var base: Dictionary = celle.duplicate()
	if istr is Dictionary:
		var del_r := r.replace("Q", "E") if r.begins_with("Q") else r
		for k: String in Istr.del_ruolo(del_r):
			var v: Variant = ISTR_COND.get(k, {}).get(Istr.di(istr, k))
			if v == null:
				continue
			for op: Array in v:
				_pezzo(celle, c, verso, centro, int(op[1]), int(op[2]), int(op[3]), String(op[0]) == "+")
	if celle.is_empty():
		celle = base
	return _ordinate(celle)


static func _ordinate(celle: Dictionary) -> Array:
	var out: Array = celle.keys()
	out.sort_custom(func(a: Vector2i, b2: Vector2i) -> bool: return a.y < b2.y or (a.y == b2.y and a.x < b2.x))
	return out


## caselle di un ruolo (anche QD/QS) nel posto di larghezza bx con le istruzioni istr (anche per i menu, senza partita)
static func caselle_ruolo(r: String, bx: float, istr: Variant, attacca: bool) -> Array:
	if r == "" or not CASELLE_DIF.has(_chiave(r)):
		return []
	var c: int = colonna(bx * HW)
	var verso: int = -1 if bx > 0.0 else 1 # verso il centro
	var centro: bool = c == COLONNE / 2
	var celle := {}
	# il compito del giocatore (sim/compiti.gd) ha la sua forma; senza, quella di sempre del ruolo
	var forma: Variant = Istr.Compiti.forma(r, istr, attacca)
	for e: Array in (forma if forma != null else (CASELLE_ATT if attacca else CASELLE_DIF)[_chiave(r)]):
		_pezzo(celle, c, verso, centro, int(e[0]), int(e[1]), int(e[2]), true)
	var base: Dictionary = celle.duplicate()
	if istr is Dictionary and not (istr as Dictionary).is_empty():
		var del_r := r.replace("Q", "E") if r.begins_with("Q") else r
		for k: String in Istr.del_ruolo(del_r):
			var v: Variant = ISTR_ZONA.get(k, {}).get(Istr.di(istr, k))
			if v == null or String(v[0]) != ("a" if attacca else "d"):
				continue
			for j in range(1, (v as Array).size()):
				var op: Array = v[j]
				_pezzo(celle, c, verso, centro, int(op[1]), int(op[2]), int(op[3]), String(op[0]) == "+")
	if celle.is_empty():
		celle = base # un'istruzione non lascia mai senza caselle
	return _ordinate(celle)


## aggiunge (o toglie) a celle le caselle del pezzo [dc colonne verso il centro, righe r0..r1]; nella corsia centrale dc
## vale da tutte e due le parti
static func _pezzo(celle: Dictionary, c: int, verso: int, centro: bool, dc: int, r0: int, r1: int, metti: bool) -> void:
	var cols: Array = [c] if dc == 0 else ([c - absi(dc), c + absi(dc)] if centro else [c + verso * dc])
	for cc: int in cols:
		if cc < 0 or cc >= COLONNE:
			continue
		for rr in range(clampi(r0, 0, RIGHE - 1), clampi(r1, 0, RIGHE - 1) + 1):
			if metti:
				celle[Vector2i(cc, rr)] = true
			else:
				celle.erase(Vector2i(cc, rr))


## rettangolo del campo (x0, y0 in coordinata di squadra = metri dalla propria linea di fondo, larghezza, altezza)
static func rettangolo(v: Vector2i) -> Rect2:
	var w: float = 2.0 * HW / COLONNE
	var h: float = L / RIGHE
	return Rect2(-HW + v.x * w, v.y * h, w, h)


## punto delle caselle più vicino a (x, f) (f = metri dalla propria linea di fondo), ristrette di g dai bordi;
## Vector3(x, f, distanza)
static func piu_vicino(cas: Array, x: float, f: float, g: float = 0.0) -> Vector3:
	var best := Vector3(x, f, INF)
	for v: Vector2i in cas:
		var rr := rettangolo(v)
		var gx: float = minf(g, rr.size.x * 0.5)
		var gy: float = minf(g, rr.size.y * 0.5)
		var qx: float = clampf(x, rr.position.x + gx, rr.end.x - gx)
		var qf: float = clampf(f, rr.position.y + gy, rr.end.y - gy)
		var d: float = C.hyp(qx - x, qf - f)
		if d < best.z:
			best = Vector3(qx, qf, d)
			if d == 0.0:
				break
	return best


## ai.gd computeChasers: chi pressa, copre o esce sul portatore si sceglie tra chi ha (x, y) entro ZONA_PRESSA_M dalle
## sue caselle senza palla; gli altri contano come più lontani di ZONA_PEN più i metri fuori
func zonaPen(p: R.Player, x: float, y: float) -> float:
	if not zoneOn or p.pos == "P" or ball.owner == null or ball.owner.team == p.team:
		return 0.0
	var cas := caselle(p, false)
	if cas.is_empty():
		return 0.0
	var dir: float = -1.0 if p.team else 1.0
	var d: float = piu_vicino(cas, x, y * dir + HL).z
	return 0.0 if d <= ZONA_PRESSA_M else ZONA_PEN + d - ZONA_PRESSA_M


## ai.gd defend / humanDefend: marca solo chi sta entro ZONA_MARCA_M dalle sue caselle senza palla (gli altri no)
func zonaMarca(p: R.Player, x: float, y: float) -> float:
	if not zoneOn or p.pos == "P":
		return 0.0
	var cas := caselle(p, false)
	if cas.is_empty():
		return 0.0
	var dir: float = -1.0 if p.team else 1.0
	return 0.0 if piu_vicino(cas, x, y * dir + HL).z <= ZONA_MARCA_M else 1e9


## la meta di p resta libera dalla zona? (vedi in cima)
func zonaLibera(p: R.Player) -> bool:
	var tm := p.team
	var b := ball
	if p == b.owner or p.state != "play" or p.stickT > 0.0:
		return true
	if human[tm] and ctrl[tm] == p and move[tm] != null:
		return true
	if runOf(p) != null:
		return true
	if headWin != null or headGive != null or headPre != null:
		return true
	if b.owner == null:
		var ch: R.Chase = chase[tm]
		if ch != null and (ch.p == p or ch.p2 == p or ch.pm == p):
			return true
	elif b.owner.team != tm:
		if presser[tm] == p or presser2[tm] == p or cover[tm] == p or blocker[tm] == p:
			return true
		if hPress != null and (hPress[tm] as Array).has(p):
			return true
		if human[tm] and ctrl[tm] == p:
			return true # il controllato senza dito fa contenimento sul portatore (ai.gd defend)
	if rifiniture and cornerMarks.has(tm * 11 + p.i):
		return true
	if rifiniture and cornerSpots.has(tm * 11 + p.i) and cornerLive():
		return true # posto sull'angolo nostro (angoli.gd cornerSpot)
	return false


## la squadra di p attacca adesso? (pallone suo, o pallone libero che viene da un suo calcio)
func attaccaZona(p: R.Player) -> bool:
	var b := ball
	return (b.owner.team == p.team) if b.owner != null else (b.kick != null and b.kick.team == p.team)


## vedi FUORI_OLTRE; non chi ha il pallone, chi segue una linea della persona o chi taglia apposta (attacco.gd _gamble).
## Anche col passaggio di un compagno in volo (Luis 2026-12-14, report "Palumbo nonostante sia in fuorigioco continua a
## correre in avanti"): chi era in fuorigioco al calcio e non è quello a cui va il pallone (motion.gd lasciaFuorigioco)
## smette di correre avanti (cervello.gd CV_RUN_OLTRE, il taglio che continuava oltre) e rientra
func rientroFuorigioco(p: R.Player) -> void:
	var b := ball
	var c := b.owner
	var tm := p.team
	if runOf(p) != null or p.stickT > 0.0:
		return
	if c == null:
		if b.kick != null and b.kick.team == tm and lasciaFuorigioco(p):
			_rientra(p, tm)
		return
	if c.team != tm or c == p or _gambling(p):
		return
	if human[tm] and ctrl[tm] == p and move[tm] != null:
		return
	_rientra(p, tm)


func _rientra(p: R.Player, tm: int) -> void:
	var dir: float = -1.0 if tm else 1.0
	var line: float = maxf(float(offLine[tm]), ball.y * dir)
	if p.y * dir <= line + FUORI_OLTRE:
		return
	if p.ty * dir > line - FUORI_RIENTRO:
		p.ty = (line - FUORI_RIENTRO) * dir
	p.sprint = true


func assign(p: R.Player) -> void:
	super(p)
	if not zoneOn or phase != "play" or p.pos == "P" or p.off:
		return
	rientroFuorigioco(p)
	if zonaLibera(p):
		return
	var cas := caselle(p, attaccaZona(p))
	if cas.is_empty():
		return
	var dir: float = -1.0 if p.team else 1.0
	var q := piu_vicino(cas, p.tx, p.ty * dir + HL, ZONA_MARGINE)
	p.tx = q.x
	p.ty = (q.y - HL) * dir
	if rifiniture and attaccaZona(p):
		_zonaSpazio(p, cas, dir)


## Niente compagni ammassati (Luis 2026-12-15, report "4 giocatori appiccicati a centrocampo, nessuno che partecipi
## all'azione"): due centrocampisti di contenimento hanno con la palla la stessa casella centrale fino a 15 m oltre la
## metà campo; il cervello li mandava avanti verso la porta e la casella li fermava sullo stesso punto, uno sull'altro,
## accanto al trequartista. Con la palla nostra chi ha la meta a meno di ZONA_SPAZIO m da quella di un compagno (a chi
## ha l'indice più basso la precedenza, al portatore la sua posizione) ne cerca un'altra nelle sue caselle, la più
## vicina a quella di prima che stia lontana da tutti (ZONA_DIREZIONI intorno); se non c'è resta com'era.
const ZONA_SPAZIO := 8.0
const ZONA_DIREZIONI := [Vector2(1, 0), Vector2(0.866, 0.5), Vector2(0.5, 0.866), Vector2(0, 1), Vector2(-0.5, 0.866), Vector2(-0.866, 0.5), Vector2(-1, 0), Vector2(-0.866, -0.5), Vector2(-0.5, -0.866), Vector2(0, -1), Vector2(0.5, -0.866), Vector2(0.866, -0.5)] # niente sin/cos: uguale su ogni telefono (1 contro 1)

func _zonaSpazio(p: R.Player, cas: Array, dir: float) -> void:
	var altri: Array = []
	var vicino := false
	for m: R.Player in team(p.team):
		if m == p or m.pos == "P" or m.off:
			continue
		var porta: bool = ball.owner == m
		if m.i > p.i and not porta:
			continue
		var at := Vector2(m.x, m.y) if porta else Vector2(m.tx, m.ty)
		altri.append(at)
		if C.hyp(p.tx - at.x, p.ty - at.y) < ZONA_SPAZIO:
			vicino = true
	if not vicino:
		return
	var meta := Vector2(p.tx, p.ty)
	var best := meta
	var bestD: float = INF
	for u: Vector2 in ZONA_DIREZIONI:
		for r: float in [ZONA_SPAZIO, ZONA_SPAZIO * 1.6]:
			var c := piu_vicino(cas, meta.x + u.x * r, (meta.y + u.y * r) * dir + HL, ZONA_MARGINE)
			var pt := Vector2(c.x, (c.y - HL) * dir)
			var libero := true
			for at: Vector2 in altri:
				if pt.distance_to(at) < ZONA_SPAZIO:
					libero = false
					break
			if libero and pt.distance_to(meta) < bestD:
				bestD = pt.distance_to(meta)
				best = pt
	p.tx = best.x
	p.ty = best.y
