# Pesi delle statistiche (Luis 2026-12-11, con "rifiniture"): Controllo palla dal 4% al 10% sulla velocità col pallone
# (motion.gd ctlSpd), Agilità mescolata al Dribbling contro il Contrasto (duel.gd dribbleSkill), stanchezza su tutte
# le statistiche (motion.gd faticaStats). Senza "rifiniture" il motore resta quello di prima.
extends "test_base.gd"


func _scena(rif: bool = true) -> SimMatchScript:
	var m := H.scene(5, [false, false])
	m.rifiniture = rif
	return m


func test_controllo_palla_dieci_per_cento() -> bool:
	var m := _scena()
	var p: R.Player = m.team(0)[9]
	p.st.sub = {"ctl": 50.0}
	var a: float = m.ctlSpd(p)
	p.st.sub = {"ctl": 90.0}
	var b: float = m.ctlSpd(p)
	note("velocità col pallone: ctl 50 ×%.3f, ctl 90 ×%.3f (+%.1f%%)" % [a, b, (b / a - 1.0) * 100.0])
	check(b / a > 1.09 and b / a < 1.12, "circa +10%")
	check(b <= 1.0, "mai più veloce che senza pallone")
	var m2 := _scena(false)
	near(m2.ctlSpd(p), 0.86 + 90.0 * 0.001, 1e-9, "senza rifiniture come prima")
	return done()


func test_dribbling_con_agilita_contro_contrasto() -> bool:
	var m := _scena()
	var p: R.Player = m.team(0)[9]
	var o: R.Player = m.team(1)[3]
	p.st.sub = {"drb": 80.0, "agi": 40.0}
	o.st.sub = {"ctr": 60.0}
	near(m.dribbleSkill(p), 80.0 * 0.7 + 40.0 * 0.3, 1e-9, "dribbling 70% + agilità 30%")
	var lenta: float = m.dribbleChance(p, o)
	p.st.sub["agi"] = 90.0
	var agile: float = m.dribbleChance(p, o)
	note("riuscita contro contrasto 60: agilità 40 %d%%, agilità 90 %d%%" % [roundi(lenta * 100.0), roundi(agile * 100.0)])
	check(agile > lenta + 0.1, "l'agilità conta")
	o.st.sub["ctr"] = 90.0
	check(m.dribbleChance(p, o) < agile - 0.2, "il contrasto dell'avversario la abbassa")
	var m2 := _scena(false)
	near(m2.dribbleSkill(p), 80.0, 1e-9, "senza rifiniture solo il dribbling")
	return done()


func test_stanchezza_su_tutte_le_statistiche() -> bool:
	var m := _scena()
	var p: R.Player = m.team(0)[9]
	p.st.tir = 80.0
	p.st.vel = 80.0
	p.st.dif = 60.0
	p.st.sub = {"fin": 80.0, "vmax": 80.0, "res": 70.0, "ctr": 60.0}
	p.fatK = 1.0
	p.energy = 0.2
	m.faticaStats(p)
	near(p.st.tir, 80.0 * 0.85, 1e-6, "tiro −15% all'energia minima")
	near(float(p.st.sub.fin), 80.0 * 0.85, 1e-6, "finalizzazione −15%")
	near(float(p.st.sub.ctr), 60.0 * 0.85, 1e-6, "contrasto −15%")
	near(p.st.vel, 80.0, 1e-9, "velocità: la frena già vmax")
	near(float(p.st.sub.vmax), 80.0, 1e-9, "velocità massima intatta")
	near(float(p.st.sub.res), 70.0, 1e-9, "resistenza intatta")
	p.energy = 0.6
	m.faticaStats(p)
	near(p.st.tir, 80.0 * 0.925, 1e-6, "a metà energia −7,5%")
	p.energy = 1.0
	m.faticaStats(p)
	near(p.st.tir, 80.0, 1e-6, "riposato: torna come prima")
	near(float(p.st.sub.fin), 80.0, 1e-6, "anche le sotto-statistiche")
	return done()


func test_stanchezza_nei_passi_del_motore_e_senza_rifiniture() -> bool:
	var m := _scena()
	var p: R.Player = m.team(0)[9]
	H.wake(p, 0.0, 0.0)
	var t0: float = p.st.tir
	p.energy = 0.4
	m.step(DT)
	check(p.st.tir < t0 * 0.9, "il passo del motore la mette (%.1f → %.1f)" % [t0, p.st.tir])
	var m2 := _scena(false)
	var q: R.Player = m2.team(0)[9]
	H.wake(q, 0.0, 0.0)
	var t1: float = q.st.tir
	q.energy = 0.4
	m2.step(DT)
	near(q.st.tir, t1, 1e-9, "senza rifiniture niente")
	return done()


# Luis 2026-12-17: "eliminami l'energia dei giocatori, falli giocare sempre a energia piena, tutti"
func test_nel_gioco_nessuno_si_stanca() -> bool:
	var m := _scena()
	for i in 600:
		m.step(DT)
	for tm in 2:
		for p: R.Player in m.team(tm):
			eq(p.energy, 1.0, "squadra %d, giocatore %d: energia piena dopo %d passi" % [tm, p.i, 600])
			eq(p.fatK, 1.0, "statistiche piene")
	return done()
