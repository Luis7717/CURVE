# Scatto con l'avversario davanti ma decentrato (Luis 2026-12-01: "se il difensore non mi sbarra la strada vorrei avere
# lo scatto per passarlo"; "lo scatto deve avere un piccolo svantaggio, il giocatore si allunga la palla sul primo tocco:
# se dopo l'avversario c'è subito un giocatore lui ruba la palla"). Con "rifiniture": poco più avanti (SCATTO_AVANTI)
# e fuori dalla linea di corsa (SCATTO_LATO) = fuga con lo Scatto; lo Scatto allunga il pallone (duel.gd allungo).
extends "test_base.gd"

const D := preload("../sim/duel.gd")
const T := preload("test_sprint.gd")


func _scena(sd: int, ox: float, oy: float, rif: bool = true) -> Array:
	var s := T.setup(sd, ox, oy)
	s[0].rifiniture = rif
	return s


## un attimo col dito fermo sul portatore: si apre duello o fuga
func _apri(s: Array) -> void:
	var m: SimMatchScript = s[0]
	var p: R.Player = s[1]
	H.run(m, 1.0 / 60.0, T.hold(m, p))


func test_davanti_decentrato_e_scatto() -> bool:
	for off: Array in [[2.5, 1.5], [-2.2, 2.0], [3.0, 1.0]]:
		var s := _scena(1, off[0], off[1])
		_apri(s)
		eq(s[0].fleeFor(0), true, "avversario in %s: fuga (Scatto)" % str(off))
		eq(s[0].duelFor(0), false, "avversario in %s: niente duello" % str(off))
		s[0].dispose()
	return done()


func test_davanti_sulla_strada_resta_duello() -> bool:
	for off: Array in [[0.5, 1.5], [0.0, 3.0], [2.0, D.SCATTO_AVANTI + 1.0]]:
		var s := _scena(2, off[0], off[1])
		_apri(s)
		eq(s[0].duelFor(0), true, "avversario in %s: duello (Dribbling)" % str(off))
		eq(s[0].fleeFor(0), false, "avversario in %s: niente fuga" % str(off))
		s[0].dispose()
	return done()


func test_chi_si_sposta_per_chiudere_sbarra_la_strada() -> bool:
	var s := _scena(3, 2.0, 1.5)
	var o: R.Player = s[2]
	o.vx = -6.0 # corre verso la linea di corsa del portatore
	var m: SimMatchScript = s[0]
	eq(m.sbarra(s[1], o), true, "difensore che taglia verso la strada: la sbarra")
	s[0].dispose()
	return done()


func test_senza_rifiniture_come_prima() -> bool:
	var s := _scena(4, 2.5, 1.5, false)
	_apri(s)
	eq(s[0].duelFor(0), true, "senza rifiniture davanti per linee = duello")
	s[0].dispose()
	return done()


## Scatto dalla fuga col difensore decentrato; ritorna chi ha il pallone dopo `t` s e lo scarto massimo pallone-portatore
func _scatta(s: Array, t: float) -> Dictionary:
	var m: SimMatchScript = s[0]
	var p: R.Player = s[1]
	_apri(s)
	var ok: bool = m.userSprint(0)
	var r := {"ok": ok, "staccato": m.ball.owner == null, "gap": 0.0, "chi": null, "ripreso_t": -1.0}
	var n := int(t * 60.0)
	for i in n:
		m.step(1.0 / 60.0)
		m.events.clear()
		if m.ball.owner == null:
			r.gap = maxf(r.gap, C.hyp(m.ball.x - p.x, m.ball.y - p.y))
		elif r.chi == null:
			r.chi = m.ball.owner
			r.ripreso_t = i / 60.0
	return r


func test_scatto_allunga_il_pallone_e_lo_riprende() -> bool:
	for sd in [5, 6, 7]:
		var s := _scena(sd, 2.5, 1.5)
		var r := _scatta(s, 2.0)
		check(r.ok and r.staccato, "seme %d: lo Scatto stacca il pallone dal piede" % sd)
		check(r.gap > 1.2, "seme %d: pallone allungato (%.2f m)" % [sd, r.gap])
		check(r.chi == s[1], "seme %d: libero davanti, lo riprende lui" % sd)
		check(r.ripreso_t >= D.ALLUNGO_T - 0.02 and r.ripreso_t < 1.5, "seme %d: ripreso dopo %.2f s" % [sd, r.ripreso_t])
		check(s[0].ball.kick == null or s[0].ball.kick.type != "allungo", "seme %d: niente calcio rimasto" % sd)
		s[0].dispose()
	return done()


func test_con_un_altro_subito_dietro_ruba_la_palla() -> bool:
	var rubate := 0
	for sd in range(1, 9):
		var s := _scena(sd, 2.5, 1.5)
		var m: SimMatchScript = s[0]
		_apri(s) # fuga aperta col primo difensore decentrato
		check(m.userSprint(0), "seme %d: Scatto" % sd)
		# un secondo difensore subito dietro, proprio sulla strada dello Scatto (dove va il pallone allungato)
		var b := m.ball
		var v: float = maxf(C.hyp(b.vx, b.vy), 0.1)
		var q: R.Player = m.players[11 + 5]
		H.wake(q, b.x + b.vx / v * 4.5, b.y + b.vy / v * 4.5)
		q.fx = -b.vx / v
		q.fy = -b.vy / v
		var chi: R.Player = null
		for i in 90:
			m.step(1.0 / 60.0)
			m.events.clear()
			if m.ball.owner != null:
				chi = m.ball.owner
				break
		if chi == q:
			rubate += 1
		m.dispose()
	check(rubate >= 6, "secondo difensore subito dietro, sulla strada: ruba il pallone allungato (%d su 8)" % rubate)
	return done()


func test_caso_della_foto_di_luis() -> bool:
	# foto di Luis 2026-12-01 (44', Matos a destra sulla metà campo): difensore ~4 m di lato, appena più avanti, che
	# gli corre incontro di traverso: "secondo me qua deve scattare non driblare"
	for sd in [8, 9, 10]:
		var s := _scena(sd, -4.0, 0.9)
		var o: R.Player = s[2]
		o.vx = 5.0
		o.vy = -1.0
		var m: SimMatchScript = s[0]
		eq(m.sbarra(s[1], o), false, "seme %d: non gli sbarra la strada" % sd)
		_apri(s)
		eq(m.duelFor(0), false, "seme %d: niente Dribbling" % sd)
		eq(m.fleeFor(0), true, "seme %d: Scatto" % sd)
		m.dispose()
	return done()


# Luis 2026-12-02: "il controllo palla voglio che determina quanto un giocatore si allunga il pallone in uno scatto"
func test_il_controllo_palla_decide_quanto_si_allunga() -> bool:
	var gap := {}
	for ctl in [45.0, 60.0, 95.0]:
		var s := _scena(5, 2.5, 1.5)
		var p: R.Player = s[1]
		p.st.sub["ctl"] = ctl
		var r := _scatta(s, 2.0)
		check(r.ok and r.staccato and r.chi == p, "ctl %d: Scatto e pallone ripreso" % int(ctl))
		gap[ctl] = float(r.gap)
		s[0].dispose()
	check(gap[45.0] > gap[60.0] + 0.3 and gap[60.0] > gap[95.0] + 0.3,
		"più controllo, pallone più vicino (45: %.2f, 60: %.2f, 95: %.2f m)" % [gap[45.0], gap[60.0], gap[95.0]])
	return done()


# Luis 2026-12-14, report "perché il campione mi correva incontro? Qui doveva andare verso la porta avversaria": il
# pallone allungato dallo Scatto è senza portatore e il compagno più vicino ci correva sopra come su un pallone libero.
# Ora finché è allungato lo rincorre solo chi ha fatto lo Scatto (ai.gd allungoDi).
func test_i_compagni_non_corrono_sul_pallone_allungato() -> bool:
	for sd in [5, 6, 7]:
		var s := _scena(sd, 2.5, 1.5)
		var m: SimMatchScript = s[0]
		var p: R.Player = s[1]
		_apri(s)
		check(m.userSprint(0), "seme %d: Scatto" % sd)
		var b := m.ball
		var v: float = maxf(C.hyp(b.vx, b.vy), 0.1)
		var q: R.Player = m.players[10] # compagno davanti, un po' di lato rispetto alla strada del pallone
		H.wake(q, b.x + b.vx / v * 7.0 + b.vy / v * 3.0, b.y + b.vy / v * 7.0 - b.vx / v * 3.0)
		var sul_pallone := 0
		var libero := 0
		for i in 90:
			m.step(1.0 / 60.0)
			m.events.clear()
			if m.ball.owner != null:
				break
			libero += 1
			check(m.chase[0] == null, "seme %d: nessun compagno manda a prendere il pallone allungato" % sd)
			if C.hyp(q.tx - m.ball.x, q.ty - m.ball.y) < 2.5:
				sul_pallone += 1
		check(libero > 5, "seme %d: pallone davvero allungato (%d passi)" % [sd, libero])
		eq(sul_pallone, 0, "seme %d: il compagno non corre sul pallone allungato" % sd)
		check(m.ball.owner == p, "seme %d: lo riprende chi ha fatto lo Scatto" % sd)
		m.dispose()
	return done()


# Report di Luis 2026-12-21 (0.1.35, "aveva tanto spazio, come mai è finito contro l'avversario?"): lo Scatto andava
# sempre dritto nel verso di corsa e un altro avversario più avanti sulla linea prendeva il pallone allungato. Con le
# rifiniture, per la persona, lo Scatto piega (fino a 40°) verso dove la strada è libera (duel.gd burstLibero)
func _scatto(con_avversario: bool) -> Array:
	var s := _scena(5, 2.5, 0.0)
	var m: SimMatchScript = s[0]
	var p: R.Player = s[1]
	p.vx = 0.0
	p.vy = 6.0
	var q: R.Player = m.players[11 + 6]
	if con_avversario:
		H.wake(q, 0.3, 8.0)
	else:
		H.wake(q, 25.0, -30.0)
	m.burst(p, s[2])
	return [m, p, q]


func test_scatto_piega_verso_la_strada_libera() -> bool:
	var a := _scatto(true)
	var p: R.Player = a[1]
	var q: R.Player = a[2]
	# distanza dell'avversario dalla linea dello Scatto (dal punto dove parte)
	var lato: float = absf((q.x - p.x) * p.fy - (q.y - p.y) * p.fx)
	note("Scatto verso (%.2f, %.2f), avversario a %.1f m dalla linea" % [p.fx, p.fy, lato])
	check(lato > 3.0, "lo Scatto non va addosso all'avversario più avanti")
	check(p.fy > 0.7, "resta in avanti")
	a[0].dispose()
	var b := _scatto(false)
	var p2: R.Player = b[1]
	check(p2.fy > 0.99, "senza nessuno davanti va dritto (%.2f, %.2f)" % [p2.fx, p2.fy])
	b[0].dispose()
	return done()
