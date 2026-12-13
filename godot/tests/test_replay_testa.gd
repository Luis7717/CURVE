# Colpo di testa nel replay del gol (Luis 2026-12-09, "nei replay si vede che il giocatore non colpisce la palla di
# testa, la palla deve toccare la testa prima di andare in porta"): l'evento "testa" va nel buffer; nel replay il
# pallone viene portato sulla fronte di chi colpisce al momento del contatto (e torna quello registrato lontano dal
# contatto), il salto parte prima (punto più alto vicino al contatto) e il salto vero del motore non riparte.
extends "test_base.gd"

const Replay := preload("res://scripts/partita/replay.gd")


# vista finta: la testa sta sempre in TESTA
class VistaFinta:
	extends Node
	var replay := false
	const TESTA := Vector3(1.0, 30.0, 1.95)
	func testa_di(_p: Object) -> Vector3:
		return TESTA


func test_nel_replay_il_pallone_tocca_la_testa() -> bool:
	var m := H.scene(1, [true, false])
	var p: R.Player = m.team(0)[9]
	H.wake(p, 1.0, 30.0)
	p.fx = 0.0
	p.fy = 1.0
	var r: Replay = Replay.new()
	# pallone che passa a 0,8 m dalla testa: x = 1,8 alla fine del volo, alto 2 m, verso la porta
	var tc := 0.0
	for i in 60:
		m.ball.owner = null
		m.ball.x = 1.8
		m.ball.y = 30.0 + (i - 30) * 0.3
		m.ball.h = 2.0
		if i == 30:
			tc = m.time
			r.evento(m, "testa", {"p": p})
		r.registra(m)
		m.time += 1.0 / 60.0
	var v := VistaFinta.new()
	var bc: Vector3 = r.buffer.pallone_a(tc)
	# al contatto
	r._t = tc
	r.buffer.applica(m, tc)
	r._testa_sul_pallone(m, v)
	var atteso := Vector3(1.0, 30.0 + r.TESTA_AVANTI, 1.95 + r.TESTA_SU - r.PALLA_R)
	check(Vector3(m.ball.x, m.ball.y, m.ball.h).distance_to(atteso) < 0.02, "al contatto il pallone è sulla fronte (%s)" % Vector3(m.ball.x, m.ball.y, m.ball.h))
	check(p.kickAnim > 0.0 and p.kickAnim < r.KICK_T, "al contatto è già in salto (kickAnim %.2f)" % p.kickAnim)
	r.buffer.ripristina(m)
	# salto anticipato: prima del contatto il campione non ha kickTesta, ma la figura deve fare il colpo di testa e
	# non il calcio a gamba alzata (Luis 2026-12-13)
	var t1 := tc - r.TESTA_ANTICIPO + 0.05
	r._t = t1
	r.buffer.applica(m, t1)
	check(not p.kickTesta, "il campione prima del contatto non è segnato di testa")
	r._testa_sul_pallone(m, v)
	check(p.kickAnim > 0.0 and p.kickTesta, "salto anticipato segnato come colpo di testa")
	r.buffer.ripristina(m)
	check(not p.kickTesta, "ripristinato il valore vero")
	# lontano dal contatto il pallone è quello registrato
	var t2 := tc - r.TESTA_TIRA - 0.05
	r._t = t2
	r.buffer.applica(m, t2)
	var reg: Vector3 = r.buffer.pallone_a(t2)
	r._testa_sul_pallone(m, v)
	check(Vector3(m.ball.x, m.ball.y, m.ball.h).distance_to(reg) < 1e-4, "lontano dal contatto pallone registrato")
	r.buffer.ripristina(m)
	# dopo il salto anticipato il salto del motore non riparte
	var t3 := tc - r.TESTA_ANTICIPO + r.KICK_T + 0.01
	r._t = t3
	r.buffer.applica(m, t3)
	p.kickAnim = 0.2
	r._testa_sul_pallone(m, v)
	eq(p.kickAnim, 0.0, "il salto vero del motore non riparte")
	r.buffer.ripristina(m)
	check(bc.distance_to(Vector3(1.8, 30.0, 2.0)) < 0.01, "pallone registrato al contatto lontano dalla testa")
	v.free()
	return done()
