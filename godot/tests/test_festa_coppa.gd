# Festa della coppa (scripts/menu/festa_coppa.gd, coppa_3d.gd, festa_coppa_3d.gd; Luis 2026-12-15: "il campione che
# alza la coppa (oro se primo, argento secondo, bronzo terzo). Poi man mano che la divisione aumenta la coppa diventa
# più bella ed elaborata", "per la Champions la coppa è la stessa della Champions League, falla simile").
extends "test_base.gd"

const Festa := preload("res://scripts/menu/festa_coppa.gd")
const Coppa := preload("res://scripts/menu/coppa_3d.gd")
const Festa3D := preload("res://scripts/menu/festa_coppa_3d.gd")


func test_quando_parte_la_festa() -> bool:
	for pos in [1, 2, 3]:
		var f: Variant = Festa.da_stagione({"pos": pos, "div": 1, "outcome": "up" if pos <= 2 else "stay"})
		check(f is Dictionary, "%d° posto: festa" % pos)
		eq(int(f.posto), pos, "posto")
		eq(f.champions, false, "non è la Champions")
	eq(Festa.da_stagione({"pos": 4, "div": 0, "outcome": "stay"}), null, "4° posto: niente festa")
	eq(Festa.da_stagione({"pos": 10, "div": 2, "outcome": "stay"}), null, "ultimo: niente festa")
	eq(Festa.da_stagione(null), null, "stagione non finita")
	var ch: Variant = Festa.da_coppa({"vinta": true, "finale": true})
	check(ch is Dictionary and ch.champions, "finale di Champions vinta: festa con la coppa Champions")
	eq(Festa.da_coppa({"vinta": false, "finale": true}), null, "finale persa: niente festa")
	eq(Festa.da_coppa({"vinta": false, "finale": false, "turno": 3}), null, "turno del girone: niente festa")
	return done()


func test_metallo_e_livello_della_coppa() -> bool:
	eq(Coppa.metallo(1, false), "oro", "primo: oro")
	eq(Coppa.metallo(2, false), "argento", "secondo: argento")
	eq(Coppa.metallo(3, false), "bronzo", "terzo: bronzo")
	eq(Coppa.metallo(1, true), "argento", "Champions: argento")
	eq(Coppa.livello(2), 0, "Terza Divisione: la più semplice")
	eq(Coppa.livello(1), 1, "Seconda")
	eq(Coppa.livello(0), 2, "Prima: la più elaborata")
	# più su si va, più grande e più ricca la coppa
	var tri: Array = []
	for liv in 3:
		var n := Coppa.crea(liv, "oro", false)
		var t := 0
		for mi: Node in n.get_children():
			t += ((mi as MeshInstance3D).mesh as ArrayMesh).surface_get_array_len(0)
		tri.append(t)
		check(Coppa.altezza(liv, false) > (Coppa.altezza(liv - 1, false) if liv > 0 else 0.0), "livello %d più alto del precedente" % liv)
		n.free()
	note("vertici delle coppe: Terza %d, Seconda %d, Prima %d" % tri)
	check(tri[0] < tri[1] and tri[1] < tri[2], "più elaborata a ogni divisione")
	var c := Coppa.crea(2, "argento", true)
	check(c.get_child_count() >= 5, "Champions: base, fascia, coppa e due manici")
	var m: StandardMaterial3D = (c.get_child(2) as MeshInstance3D).material_override
	check(m.metallic >= 0.7, "metallo")
	check(Coppa.presa(0, true).x > Coppa.presa(2, false).x, "Champions: manici più larghi di tutte")
	c.free()
	return done()


func test_titoli() -> bool:
	eq(Festa.titolo_di({"posto": 1, "div": 0, "outcome": "champ"}), "CAMPIONI!", "primo in Prima")
	eq(Festa.titolo_di({"posto": 1, "div": 2, "outcome": "up"}), "PROMOSSI!", "primo in Terza")
	eq(Festa.titolo_di({"posto": 2, "div": 1, "outcome": "up"}), "PROMOSSI!", "secondo in Seconda")
	eq(Festa.titolo_di({"posto": 3, "div": 1, "outcome": "stay"}), "3° POSTO", "terzo")
	eq(Festa.titolo_di({"posto": 2, "div": 0, "outcome": "stay"}), "2° POSTO", "secondo in Prima")
	eq(Festa.titolo_di({"posto": 1, "div": 0, "champions": true}), "CHAMPIONS VINTA!", "Champions")
	eq(Festa.dim_titolo("CAMPIONI!"), Festa.TITOLO_DIM, "titolo corto: carattere pieno")
	check(Festa.dim_titolo("CHAMPIONS VINTA!") < Festa.TITOLO_DIM, "titolo lungo: più piccolo, non esce dallo schermo")
	return done()


func test_il_campione_tiene_la_coppa_sopra_la_testa() -> bool:
	# posa del campione: le mani sopra la testa, larghe quanto la base della coppa
	for champ in [false, true]:
		var larga := Coppa.base_r(2, champ) + Festa3D.MANO_BASE
		var c: Object = Festa3D.coreografia_coppa(larga)
		for tt in [0.0, Festa3D.ALZA_T * 0.5]:
			var fr: Dictionary = c.posa(tt).fr
			var hl: Vector3 = fr.arms.l.hand
			var hr: Vector3 = fr.arms.r.hand
			check(hl != Vector3.ZERO and hr != Vector3.ZERO, "mani calcolate")
			note("t %.1f: mani a %.2f m l'una dall'altra, altezza %.2f / %.2f" % [tt, hl.distance_to(hr), hl.y, hr.y])
			check(absf(hl.y - hr.y) < 0.05, "mani alla stessa altezza (la coppa resta dritta)")
			check(absf(hl.distance_to(hr) - 2.0 * larga) < 0.25, "mani larghe come la base della coppa")
	return done()
