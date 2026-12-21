# Tiri da fuori area della CPU (Luis 2026-12-09: "l'avversario tira spesso da lontano al posto di cercare di
# avvicinarsi, soprattutto dalle zone centrali. Un tiro da lontano ogni tanto non è un problema, tutti o quasi invece
# si"). Con "rifiniture" oltre LONG_DA m: campo libero davanti = avanza; il tentativo si decide una volta per pallone
# ricevuto (_lontanoK in sim/ai.gd). Misura in partite vere: tools/misura_tiri_cpu.gd.
extends "test_base.gd"


## portatore della CPU (squadra 1, attacca verso −y) a `dist` m dalla porta, al centro; nessuno davanti a lui.
## Ritorna [partita, portatore]
func scena(sd: int, dist: float, rif: bool) -> Array:
	var m := H.scene(sd, [true, false])
	m.rifiniture = rif
	var c: R.Player = m.team(1)[9]
	H.wake(c, 0.0, -C.HL + dist)
	c.fx = 0.0
	c.fy = -1.0
	H.give(m, c)
	for p: R.Player in m.team(0): # tutti gli altri lontani, dietro di lui
		if p.pos != "P":
			H.wake(p, p.x, -C.HL + dist + 15.0)
	H.wake(m.gk(0), 0.0, -C.HL + 1.0)
	m.events.clear()
	return [m, c]


## tira entro `sec` secondi? (e da quanti metri)
func tira_entro(m: SimMatchScript, c: R.Player, sec: float) -> float:
	for i in int(sec * 60.0):
		m.step(DT)
		m.events.clear()
		var k = m.ball.kick
		if k != null and k.type == "shot" and k.kicker == c:
			return C.hyp(m.ball.x, m.ball.y + C.HL)
		if m.ball.owner != c:
			return -1.0
	return -1.0


func test_campo_libero_avanza_invece_di_tirare_da_24_m() -> bool:
	var lontani := 0
	var prima := 0
	for sd in range(1, 11):
		var a := scena(sd, 24.0, true)
		var d := tira_entro(a[0], a[1], 1.0)
		if d > 20.0:
			lontani += 1
		var b := scena(sd, 24.0, false)
		if tira_entro(b[0], b[1], 1.0) > 20.0:
			prima += 1
	check(lontani <= 1, "con rifiniture e campo libero quasi mai il tiro da 24 m (%d su 10)" % lontani)
	check(prima >= 7, "senza rifiniture tirava quasi sempre (%d su 10)" % prima)
	return done()


func test_la_scelta_si_fa_una_volta_per_pallone() -> bool:
	var a := scena(3, 24.0, true)
	var m: SimMatchScript = a[0]
	var c: R.Player = a[1]
	m.step(DT)
	for i in 60:
		m.step(DT)
		m.events.clear()
	if m.ball.owner == c:
		check(c.lontanoDa == c.presaT, "decisione presa per questo pallone")
	return done()


## sparpaglio (gradi, deviazione standard) di 300 tiri col rumore da `dist` m, tiratore della squadra 0 al centro
func _sparpaglio(dist: float, rif: bool) -> float:
	var m := H.scene(5, [false, false])
	m.rifiniture = rif
	var p: R.Player = m.team(0)[9]
	H.wake(p, 0.0, C.HL - dist)
	p.fx = 0.0
	p.fy = 1.0
	H.give(m, p)
	var spec := {"type": "shot", "tx": 2.5, "ty": C.HL, "th": 0.5}
	var a0: float = atan2(C.HL - m.ball.y, 2.5 - m.ball.x)
	var s2 := 0.0
	for i in 300:
		var L: Dictionary = m.launch(p, spec, true)
		var a: float = rad_to_deg(wrapf(atan2(float(L.vy), float(L.vx)) - a0, -PI, PI))
		s2 += a * a
	return sqrt(s2 / 300.0)


# Luis 2026-12-18, report "Perché i miei avversari segnano da distanza così esagerate?", "dovrebbe entrarne uno ogni
# 10 di sti tiri non tutti": l'errore era uguale a ogni distanza e da 16-22 m la CPU segnava un tiro su due
func test_tiro_da_lontano_meno_preciso() -> bool:
	var vicino := _sparpaglio(12.0, true)
	var lontano := _sparpaglio(22.0, true)
	var lontano_prima := _sparpaglio(22.0, false)
	# Luis 2026-12-21 (report "cosa cavolo è successo?"): fino a 20° in più da 25 m era un tiro a caso; ora al massimo
	# TIRO_LONTANO_MAX 5° in più
	check(lontano > vicino + 2.5, "da 22 m più largo che da 12 m (%.1f° contro %.1f°)" % [lontano, vicino])
	check(lontano > lontano_prima + 2.5, "da 22 m più largo di prima (%.1f° contro %.1f°)" % [lontano, lontano_prima])
	check(SimMatchScript.tiroLontanoSig(40.0, 40.0) <= 5.0, "mai più di 5° in più, neanche da 40 m")
	eq(SimMatchScript.tiroLontanoSig(15.0, 60.0), 0.0, "sotto TIRO_LONTANO_DA niente errore in più")
	check(SimMatchScript.tiroLontanoSig(22.0, 90.0) < SimMatchScript.tiroLontanoSig(22.0, 50.0), "Tiri da lontano alta sbaglia meno")
	return done()


# Luis 2026-12-21: al posto dei tiri da lontano sparati a caso il portiere ne para di più: sul tiro partito da lontano
# (motion.gd gkLontano) reagisce prima (match.gd GK_REACT_LONTANO)
func test_portiere_reagisce_prima_sul_tiro_da_lontano() -> bool:
	var r := []
	for y0: float in [-38.0, -24.0]:
		var m := H.scene(3, [false, false])
		m.rifiniture = true
		var c: R.Player = m.team(1)[9]
		H.wake(c, 0.0, y0)
		c.fx = 0.0
		c.fy = -1.0
		H.give(m, c)
		m.kick(c, {"type": "shot", "tx": 2.5, "ty": -C.HL, "th": 0.5})
		m.step(DT)
		r.append(m.gk(0).reactT)
		m.dispose()
	note("reazione del portiere: tiro da 12 m %.2f s, da 26 m %.2f s" % [r[0], r[1]])
	check(r[1] < r[0] * 0.6, "da lontano reagisce molto prima")
	return done()
