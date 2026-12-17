# Forza del dito sui calci disegnati (sim/match.gd TIRO_FORZA_*, forzaDito; Luis 2026-12-15: "più veloce è la linea
# più il tiro è potente e veloce. Ovviamente misurato sulla massima potenza di tiro di quel giocatore. Una sorta di
# 0-100% (velocità del dito) moltiplicato per quel valore. Al momento anche ottimi tiri sembrano mozzarelle")
extends "test_base.gd"


func _match(rif: bool, pot: int = 80) -> SimMatchScript:
	var m := H.scene(1, [true, false])
	m.rifiniture = rif
	var c: R.Player = m.team(0)[9]
	H.wake(c, 2.0, 30.0)
	c.st.tir = pot
	c.st.sub = {}
	for o: R.Player in m.team(1):
		H.wake(o, 28.0, -45.0)
	H.give(m, c)
	m.ctrl[0] = c
	return m


func _v(m: SimMatchScript, spec: Dictionary) -> Dictionary:
	return m.launch(m.ctrl[0], spec, false)


func test_tiro_piu_forte_col_dito_veloce() -> bool:
	var m := _match(true)
	var base := {"type": "shot", "tx": 1.0, "ty": C.HL, "th": 1.0, "curve": 0.0, "tratto": true}
	var prima: float = _v(m, base).v0
	var lento: float = _v(m, base.merged({"forza": 0.0})).v0
	var meta: float = _v(m, base.merged({"forza": 0.5})).v0
	var forte: float = _v(m, base.merged({"forza": 1.0})).v0
	note("tiro dritto alto: prima %.1f m/s, dito lento %.1f, a metà %.1f, veloce %.1f" % [prima, lento, meta, forte])
	near(forte, prima * m.TIRO_FORZA_MAX, 0.01, "al 100%% la potenza massima del giocatore")
	near(lento, forte * m.TIRO_FORZA_MIN, 0.01, "al 0%% il 90%% (Luis 2026-12-17: 90%% statistica, 10%% dito)")
	near(m.TIRO_FORZA_MIN, 0.9, 1e-6, "il dito pesa il 10%%")
	check(lento < meta and meta < forte, "cresce con la forza")
	# a giro: più forte col dito veloce
	var giro := base.merged({"curve": 4.0})
	var g0: float = _v(m, giro.merged({"forza": 0.0})).v0
	var g1: float = _v(m, giro.merged({"forza": 1.0})).v0
	note("tiro a giro: dito lento %.1f m/s, veloce %.1f (prima %.1f)" % [g0, g1, _v(m, giro).v0])
	check(g1 > _v(m, giro).v0 + 3.0, "a giro col dito veloce più forte di prima")
	return done()


func test_misurato_sulla_potenza_del_giocatore() -> bool:
	var spec := {"type": "shot", "tx": 1.0, "ty": C.HL, "th": 1.0, "curve": 0.0, "tratto": true, "forza": 1.0}
	var debole: float = _v(_match(true, 50), spec).v0
	var forte: float = _v(_match(true, 95), spec).v0
	note("al 100%%: potenza 50 → %.1f m/s, potenza 95 → %.1f m/s" % [debole, forte])
	check(forte > debole + 5.0, "chi tira più forte va più veloce")
	return done()


func test_passaggi_dito_lento_come_prima_veloce_piu_forte() -> bool:
	var m := _match(true)
	var terra := {"type": "auto", "tx": 2.0, "ty": 42.0, "curve": 0.0, "tratto": true}
	var t_prima: Dictionary = _v(m, terra)
	near(_v(m, terra.merged({"forza": 0.0})).v0, t_prima.v0, 1e-6, "rasoterra: dito lento come prima")
	var t_forte: float = _v(m, terra.merged({"forza": 1.0})).v0
	check(t_forte > t_prima.v0 + 1.0, "rasoterra: dito veloce più forte")
	# mitigato (Luis 2026-12-17): il dito veloce porta solo PASS_FORZA_K della strada verso il massimo del giocatore
	var massimo: float = 17.0 + m.ctrl[0].st.sv("pco") * 0.13
	note("rasoterra: lento %.1f m/s, veloce %.1f, massimo del giocatore %.1f" % [t_prima.v0, t_forte, massimo])
	check(t_forte < massimo - 1.0, "rasoterra: dito veloce sotto il massimo del giocatore")
	var lancio := {"type": "auto", "tx": -20.0, "ty": 44.0, "curve": 0.0, "tratto": true}
	var l_prima: Dictionary = _v(m, lancio)
	eq(l_prima.type, "loft", "lancio lungo")
	near(_v(m, lancio.merged({"forza": 0.0})).v0, l_prima.v0, 1e-6, "lancio: dito lento come prima")
	var l_forte: Dictionary = _v(m, lancio.merged({"forza": 1.0}))
	check(l_forte.v0 > l_prima.v0 and l_forte.vh < l_prima.vh, "lancio: dito veloce più teso e più basso")
	return done()


func test_senza_rifiniture_o_senza_forza_come_prima() -> bool:
	var spec := {"type": "shot", "tx": 1.0, "ty": C.HL, "th": 1.0, "curve": 0.0, "tratto": true}
	var m0 := _match(false)
	near(_v(m0, spec.merged({"forza": 1.0})).v0, _v(m0, spec).v0, 1e-9, "senza rifiniture la forza non conta")
	var m := _match(true)
	var cpu := {"type": "shot", "tx": 1.0, "ty": C.HL, "th": 1.0}
	near(_v(m, cpu.merged({"forza": 1.0})).v0, _v(m, cpu).v0, 1e-9, "calcio della CPU (senza tratto) come prima")
	return done()
