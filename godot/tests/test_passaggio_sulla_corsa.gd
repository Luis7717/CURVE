# Passaggi sulla corsa (sim/match.gd passaggioDopo, opzione "rifiniture"; Luis 2026-12-15, report: "è frustrante che i
# giocatori non arrivino su questi passaggi. Non si riesce mai a fare un passaggio sulla corsa del giocatore perché la
# palla non ha effetto appena rimbalza e parte dritta"). Il lancio disegnato nello spazio atterrava a ~14 m/s e dopo il
# rimbalzo teneva l'80%: chi ci correva dietro a 8 m/s non lo prendeva più e il pallone usciva.
extends "test_base.gd"


# portatore della squadra 0 in (0, 0), compagno in (qx, qy) che va sul pallone; avversari lontani
func _scena(rif: bool, qx: float, qy: float) -> Array:
	var m := H.scene(3, [true, false])
	m.rifiniture = rif
	var c: R.Player = m.team(0)[6]
	var q: R.Player = m.team(0)[8]
	H.wake(c, 0.0, 0.0)
	H.wake(q, qx, qy)
	for o: R.Player in m.team(1):
		H.wake(o, 28.0, 47.0) # dietro, lontano: nessuno in fuorigioco
	for o: R.Player in m.team(0):
		if o != c and o != q and o.pos != "P":
			H.wake(o, 25.0, -40.0)
	H.give(m, c)
	m.ctrl[0] = c
	m.events.clear()
	return [m, c, q]


# velocità del pallone appena prima e appena dopo il primo atterraggio
func _rimbalzo(rif: bool) -> Vector2:
	var a := _scena(rif, -26.0, 0.0)
	var m: SimMatchScript = a[0]
	m.userKick(0, {"type": "auto", "tx": -14.0, "ty": 30.0, "curve": 0.0, "tratto": true})
	var prima := 0.0
	for i in 400:
		var v := Vector2(m.ball.vx, m.ball.vy).length()
		var h0 := m.ball.h
		m.step(DT)
		if h0 > 0.0 and m.ball.h == 0.0:
			return Vector2(v, Vector2(m.ball.vx, m.ball.vy).length())
		prima = v
	return Vector2(prima, prima)


func test_dopo_il_rimbalzo_il_lancio_rallenta() -> bool:
	var con := _rimbalzo(true)
	var senza := _rimbalzo(false)
	note("al primo atterraggio: %.1f -> %.1f m/s (senza rifiniture %.1f -> %.1f)" % [con.x, con.y, senza.x, senza.y])
	check(con.y < con.x * 0.65, "dopo il rimbalzo tiene il %.0f%%" % (100.0 * con.y / con.x))
	check(senza.y > senza.x * 0.75, "senza rifiniture come prima (%.0f%%)" % (100.0 * senza.y / senza.x))
	return done()


# angolo di cui gira la direzione del pallone nel mezzo secondo dopo la fine del volo (gradi)
func _giro_dopo(rif: bool) -> float:
	var a := _scena(rif, 20.0, 40.0)
	var m: SimMatchScript = a[0]
	m.userKick(0, {"type": "auto", "tx": 6.0, "ty": 26.0, "curve": -6.0, "tratto": true})
	var d0 := Vector2.ZERO
	var t_fine := -1.0
	for i in 400:
		m.step(DT)
		if m.ball.owner != null or m.ball.kick == null:
			break
		if t_fine < 0.0 and m.ball.ct <= 0.0:
			t_fine = 0.0
			d0 = Vector2(m.ball.vx, m.ball.vy)
		elif t_fine >= 0.0:
			t_fine += DT
			if t_fine >= 0.5:
				return rad_to_deg(absf(d0.angle_to(Vector2(m.ball.vx, m.ball.vy))))
	return 0.0


func test_l_effetto_continua_dopo_il_volo() -> bool:
	var con := _giro_dopo(true)
	var senza := _giro_dopo(false)
	note("giro nel mezzo secondo dopo il volo: %.1f° (senza rifiniture %.1f°)" % [con, senza])
	check(con > 4.0, "con l'effetto continua a girare: %.1f°" % con)
	check(senza < 1.0, "senza rifiniture dritto come prima: %.1f°" % senza)
	return done()


# il caso del report: lancio nello spazio verso la fascia, il compagno parte da 20 m e ci arriva prima che esca
func test_il_compagno_arriva_sul_lancio_nello_spazio() -> bool:
	var a := _scena(true, -19.0, 16.0)
	var m: SimMatchScript = a[0]
	var q: R.Player = a[2]
	m.userKick(0, {"type": "auto", "tx": -18.3, "ty": 35.5, "curve": -4.9, "tratto": true})
	var preso := false
	for i in 60 * 8:
		m.step(DT)
		if m.ball.owner != null:
			preso = m.ball.owner.team == 0
			break
		if m.phase != "play":
			break
	check(preso, "il pallone è finito %s" % ("fuori" if m.phase != "play" else "a nessuno"))
	note("preso da %s" % (m.ball.owner.name if m.ball.owner != null else "-"))
	return done()
