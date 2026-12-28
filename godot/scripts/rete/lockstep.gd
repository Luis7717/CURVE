# 1 contro 1 in Wi-Fi (Luis 2026-12-01: "puoi mettere l'1v1 local?", scelta sua: solo Wi-Fi, con la propria rosa):
# le due partite girano uguali sui due telefoni ("lockstep") e si scambiano solo i comandi.
#
# Il motore (sim/match.gd) è ripetibile: stessa partenza, stessi passi e stessi comandi = stessa partita. Il tempo
# di gioco avanza a passi fissi DT (turni k = 0, 1, 2...). Ogni comando del dito (calcio, linea, cambio...) si
# applica al turno k + RITARDO su tutti e due i telefoni: va subito all'altro dentro la "cornice" del turno. Un
# telefono fa il turno k solo quando ha la cornice k dell'altro (se manca aspetta: il più veloce aspetta il più lento).
# Il rallenty e il fermatempo cambiano solo QUANTI turni si fanno al secondo (mai la durata di un turno): ognuno
# chiede la sua velocità (scala) e si va alla più lenta delle due, così chi disegna rallenta anche l'altro.
# Ogni CONTROLLO_OGNI turni si confronta un'impronta della partita (impronta()): se è diversa, desync = true.
#
# Messaggi (Dictionary, spediti con var_to_bytes: numeri esatti): {t: "f", k: turno, c: [[nome, argomenti]], s:
# scala} cornice; {t: "h", k, h} impronta. invia = Callable(messaggio) messo da chi usa (rete_lan.gd o i test).
# Comandi: i nomi di Gesti.ComandiPartita (kick, move, stop, dive, sw, path, run, queue, header) più calm, sprint,
# dribble, expire (scripts/partita/gioco.gd). Prove: tests/test_lockstep.gd (due partite collegate in memoria).
extends RefCounted

const Gesti := preload("res://scripts/partita/gesti.gd")

const DT := 1.0 / 60.0          # durata di un turno (secondi di partita)
const RITARDO := 6              # i comandi valgono 6 turni dopo (0,1 s): il tempo di arrivare all'altro telefono
const RITARDO_MAX := 30
const TURNI_MAX_FOTOGRAMMA := 12 # al massimo tanti turni per fotogramma (rincorsa dopo un'attesa)
const CONTROLLO_OGNI := 120     # impronta ogni 2 s di partita
const INTERVALLO_TURNI := 300   # all'intervallo il secondo tempo parte da solo dopo 5 s di partita (uguale per tutti)

var m: Object = null            # SimMatch (sim/match.gd)
var me := 0                     # la mia squadra (0 = chi ha creato la partita)
var invia := Callable()         # func(msg: Dictionary)
## func() -> bool: true = il motore resta fermo a questo turno (festa del gol e replay, scripts/partita/replay.gd):
## dipende solo dalla partita, quindi tutti e due si fermano allo stesso turno
var trattieni := Callable()
var ritardo := RITARDO          # turni di ritardo dei comandi: uguale per tutti e due (online: rete_epic.gd ritardo())
var tick := 0                   # prossimo turno da giocare
var scala_mia := 1.0
var scala_loro := 1.0
var desync := false
var attese := 0                 # fotogrammi passati ad aspettare l'altro (per la scritta "in attesa")

var _miei := {}                 # turno → comandi miei
var _loro := {}                 # turno → comandi dell'altro
var _loro_fino := -1            # ultimo turno con la cornice dell'altro (senza buchi)
var _mio_fino := -1             # ultima cornice mia spedita
var _coda: Array = []           # comandi dati dal dito, in attesa della prossima cornice
var _acc := 0.0
var _impronte := {}             # turno → [mia, sua]
var _cmd: Array = []            # [ComandiPartita squadra 0, squadra 1]
var _intervallo := 0            # turni passati all'intervallo


func _init(match_: Object, mia_squadra: int, ritardo_: int = RITARDO) -> void:
	m = match_
	me = mia_squadra
	ritardo = clampi(ritardo_, RITARDO, RITARDO_MAX)
	_cmd = [Gesti.ComandiPartita.new(m, 0), Gesti.ComandiPartita.new(m, 1)]


# ---------------------------------------------------------------- comandi miei
## un comando del mio dito: andrà nella prossima cornice (vale RITARDO turni dopo, per tutti e due)
func comando(nome: String, args: Array = []) -> void:
	_coda.append([nome, args])


## oggetto da mettere in gesti.out al posto di ComandiPartita: stessi metodi, ma i comandi passano dalla rete
func comandi() -> ComandiRete:
	return ComandiRete.new(self)


class ComandiRete:
	extends RefCounted
	var ls: Object

	func _init(l: Object) -> void:
		ls = l

	func kick(spec: Dictionary) -> void:
		ls.comando("kick", [spec])

	func move(x: float, y: float, held: bool, sprint: Variant = null) -> void:
		ls.comando("move", [x, y, held, sprint])

	func stop() -> void:
		ls.comando("stop")

	func dive(dx: float, th: float) -> void:
		ls.comando("dive", [dx, th])

	func sw(i: int) -> void:
		ls.comando("sw", [i])

	func path(punti: Array) -> void:
		ls.comando("path", [punti])

	func run(i: int, punti: Array) -> void:
		ls.comando("run", [i, punti])

	func queue(i: int, spec: Dictionary) -> void:
		ls.comando("queue", [i, spec])

	func header(spec: Dictionary) -> void:
		ls.comando("header", [spec])


# ---------------------------------------------------------------- rete
func ricevi(msg: Variant) -> void:
	if not msg is Dictionary:
		return
	match str(msg.get("t", "")):
		"f":
			var k := int(msg.get("k", -1))
			if k < 0 or _loro.has(k) or k <= _loro_fino:
				return
			_loro[k] = msg.get("c", []) if msg.get("c") is Array else []
			scala_loro = clampf(float(msg.get("s", 1.0)), 0.0, 1.0)
			while _loro.has(_loro_fino + 1):
				_loro_fino += 1
		"h":
			_impronta(int(msg.get("k", -1)), int(msg.get("h", 0)), false)


func _spedisci(msg: Dictionary) -> void:
	if invia.is_valid():
		invia.call(msg)


## cornici mie fino al turno k (i comandi in coda vanno nella prima)
func _cornici_fino(k: int) -> void:
	while _mio_fino < k:
		_mio_fino += 1
		var c: Array = _coda
		_coda = []
		# i comandi passano da var_to_bytes anche per me: tutti e due applicano esattamente gli stessi valori
		c = bytes_to_var(var_to_bytes(c))
		_miei[_mio_fino] = c
		_spedisci({"t": "f", "k": _mio_fino, "c": c, "s": scala_mia})


# ---------------------------------------------------------------- passi
## avanza la partita: dt = secondi veri passati; ritorna quanti turni ha giocato (0 = in attesa o tempo fermo)
func passo(dt: float) -> int:
	if str(m.phase) == "full":
		_cornici_fino(tick + ritardo - 1)
		return 0
	_cornici_fino(tick + ritardo - 1)
	var scala := minf(scala_mia, scala_loro)
	_acc = minf(_acc + dt * scala / DT, float(TURNI_MAX_FOTOGRAMMA))
	var fatti := 0
	while _acc >= 1.0 and _loro_fino >= tick:
		if trattieni.is_valid() and trattieni.call():
			_acc = 0.0
			break
		_turno()
		_acc -= 1.0
		fatti += 1
		_cornici_fino(tick + ritardo - 1)
	if _loro_fino < tick and scala > 0.0:
		attese += 1
		_acc = minf(_acc, 1.0)
	else:
		attese = 0
	return fatti


## un turno: comandi della squadra 0, poi della 1 (stesso ordine sui due telefoni), poi un passo del motore
func _turno() -> void:
	var per_squadra := [_miei.get(tick, []), _loro.get(tick, [])] if me == 0 else [_loro.get(tick, []), _miei.get(tick, [])]
	for tm in 2:
		for c: Variant in per_squadra[tm]:
			if c is Array and (c as Array).size() == 2:
				applica(m, _cmd[tm], tm, str(c[0]), c[1] if c[1] is Array else [])
	_miei.erase(tick)
	_loro.erase(tick)
	if str(m.phase) == "half":
		_intervallo += 1
		if _intervallo >= INTERVALLO_TURNI:
			_intervallo = 0
			m.startSecondHalf()
	elif str(m.phase) != "full":
		m.step(DT)
	tick += 1
	if tick % CONTROLLO_OGNI == 0:
		var h := impronta(m)
		_impronta(tick, h, true)
		_spedisci({"t": "h", "k": tick, "h": h})


## applica un comando arrivato (nome sconosciuto o argomenti sbagliati = niente)
static func applica(match_: Object, cmd: Object, tm: int, nome: String, a: Array) -> void:
	match nome:
		"kick", "header":
			if a.size() == 1 and a[0] is Dictionary:
				cmd.call(nome, a[0])
		"move":
			if a.size() == 4:
				cmd.move(float(a[0]), float(a[1]), bool(a[2]), a[3])
		"stop":
			cmd.stop()
		"dive":
			if a.size() == 2:
				cmd.dive(float(a[0]), float(a[1]))
		"sw":
			if a.size() == 1 and _indice_ok(match_, tm, a[0]):
				cmd.sw(int(a[0]))
		"path":
			if a.size() == 1 and a[0] is Array:
				cmd.path(a[0])
		"run":
			if a.size() == 2 and _indice_ok(match_, tm, a[0]) and a[1] is Array:
				cmd.run(int(a[0]), a[1])
		"queue":
			if a.size() == 2 and _indice_ok(match_, tm, a[0]) and a[1] is Dictionary:
				cmd.queue(int(a[0]), a[1])
		"calm":
			match_.userCalm(tm)
		"sprint":
			match_.userSprint(tm)
		"dribble":
			match_.userDribble(tm)
		"expire": # fermatempo del colpo di testa scaduto (solo se è ancora di quella squadra)
			if match_.headWin != null and match_.headWin.team == tm:
				match_.headExpire()


static func _indice_ok(match_: Object, tm: int, i: Variant) -> bool:
	return (i is int or i is float) and int(i) >= 0 and int(i) < (match_.team(tm) as Array).size()


# ---------------------------------------------------------------- controllo
## impronta della partita: tempo, punteggio, pallone e giocatori (millimetri)
static func impronta(match_: Object) -> int:
	var v: Array = [int(round(float(match_.t) * 1000.0)), match_.score[0], match_.score[1], str(match_.phase),
		int(round(match_.ball.x * 1000.0)), int(round(match_.ball.y * 1000.0)), int(round(match_.ball.h * 1000.0))]
	for p: Object in match_.players:
		v.append(int(round(p.x * 1000.0)))
		v.append(int(round(p.y * 1000.0)))
	return hash(v)


func _impronta(k: int, h: int, mia: bool) -> void:
	if k < 0:
		return
	var e: Array = _impronte.get(k, [null, null])
	e[0 if mia else 1] = h
	if e[0] != null and e[1] != null:
		_impronte.erase(k)
		if int(e[0]) != int(e[1]):
			desync = true
			push_warning("1 contro 1: partite diverse al turno %d" % k)
	else:
		_impronte[k] = e
