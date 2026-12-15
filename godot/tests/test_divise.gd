# Maglia di casa e da trasferta (scripts/carriera/divise.gd, Luis 2026-11-24): le due squadre in campo sono sempre ben
# distinguibili; in casa si veste la maglia di casa, l'ospite la più diversa delle sue tre (dal 2026-12-14).
extends "test_base.gd"

const Dv := preload("res://scripts/carriera/divise.gd")
const Car := preload("res://scripts/carriera/carriera.gd")


func kit_di(k: int) -> Dictionary:
	var c: Array = Car.KITS[k]
	return {"shirt": c[1], "shorts": c[2], "socks": c[1], "crest": {"c1": c[1], "c2": c[2]}}


func test_ogni_squadra_ha_casa_e_trasferta_diverse() -> bool:
	eq(Dv.TRASFERTA.size(), Car.KITS.size(), "una trasferta per ogni colore")
	for k in Car.KITS.size():
		check(not Dv.simili(Dv.casa(k)[0], Dv.trasferta(k)[0]), "%s: trasferta ben diversa dalla maglia di casa" % Car.KITS[k][0])
	return done()


func test_tutte_le_coppie_si_distinguono() -> bool:
	for a in Car.KITS.size():
		for b in Car.KITS.size():
			for casa_mia: bool in [true, false]:
				var mia := {"kit": kit_di(a)}
				var avv := {"kit": kit_di(b)}
				Dv.assegna(mia, a, avv, b, casa_mia)
				var ka: Array = [mia.kit.shirt, mia.kit.shorts, mia.kit.socks]
				var kb: Array = [avv.kit.shirt, avv.kit.shorts, avv.kit.socks]
				check(not Dv.confuse(ka, kb), "%s contro %s (%s): divise che non si confondono (distacco %.0f)" % [Car.KITS[a][0], Car.KITS[b][0], "casa" if casa_mia else "fuori", Dv.distacco(ka, kb)])
				var casa_k: Dictionary = mia.kit if casa_mia else avv.kit
				var casa_i: int = a if casa_mia else b
				eq(casa_k.shirt, Dv.casa(casa_i)[0], "la squadra di casa veste la maglia di casa")
	return done()


func test_ospite_veste_la_piu_diversa_delle_tre() -> bool:
	var mia := {"kit": kit_di(0)} # Rosso
	var avv2 := {"kit": kit_di(9)} # Granata: si confonde col rosso
	Dv.assegna(mia, 0, avv2, 9, true)
	# dal 2026-12-15 conta anche il secondo colore da solo: la terza celeste ha le maniche granata, quindi una riserva
	var k2: Array = [avv2.kit.shirt, avv2.kit.shorts, avv2.kit.socks]
	check(avv2.kit.shirt != Dv.casa(9)[0] and avv2.kit.shirt != Dv.trasferta(9)[0], "Granata contro Rosso: niente granata né bianca a righe granata")
	check(not Dv.confuse(k2, Dv.casa(0)), "si distingue dal rosso: %s" % str(k2))
	var mia3 := {"kit": kit_di(0)}
	var avv3 := {"kit": kit_di(9)}
	Dv.assegna(mia3, 0, avv3, 9, false)
	eq(avv3.kit.shirt, Dv.casa(9)[0], "fuori casa: il Granata padrone di casa in maglia di casa")
	check(mia3.kit.shirt != Dv.casa(0)[0], "e io (Rosso) cambio maglia")
	eq(Dv.indice_di(kit_di(7)), 7, "colore ricavato dallo stemma")
	return done()


# Luis 2026-12-14, report HOP (arancio) contro BOR (granata): "le maglie delle 2 squadre si confondono, crea 3 maglie
# per squadra con diversi colori e quando si gioca viene scelta la cromaticamente piu diversa"
func test_arancio_contro_granata_l_ospite_cambia() -> bool:
	var mia := {"kit": kit_di(6)} # Arancio in casa
	var avv := {"kit": kit_di(9)} # Granata ospite
	Dv.assegna(mia, 6, avv, 9, true)
	check(avv.kit.shirt != Dv.casa(9)[0], "il Granata non gioca in granata contro l'arancio")
	var ka: Array = [mia.kit.shirt, mia.kit.shorts, mia.kit.socks]
	for opz: Array in Dv.tre(9):
		check(Dv.distacco([avv.kit.shirt, avv.kit.shorts, avv.kit.socks], ka) >= Dv.distacco(opz, ka) - 0.01,
			"scelta la più diversa delle tre (distacco %.0f)" % Dv.distacco([avv.kit.shirt, avv.kit.shorts], ka))
	return done()


## report del 2026-12-15 (HOP arancio in trasferta contro MON rosso: "colori delle maglie simili ancora"): la nera
## con le maniche arancio contro la rossa non va bene, il secondo colore conta da solo
func test_maniche_arancio_contro_maglia_rossa_si_cambia() -> bool:
	var mia := {"kit": kit_di(6)} # Arancio ospite
	var avv := {"kit": kit_di(0)} # Rosso in casa
	Dv.assegna(mia, 6, avv, 0, false)
	var km: Array = [mia.kit.shirt, mia.kit.shorts, mia.kit.socks]
	check(km != Dv.trasferta(6), "non la nera con l'arancio: %s" % str(km))
	check(Dv.dist(Dv.secondo(km), Dv.casa(0)[0]) >= Dv.SIMILI, "secondo colore lontano dal rosso")
	check(not Dv.confuse(km, Dv.casa(0)), "si distinguono")
	return done()


func test_tre_maglie_tutte_diverse() -> bool:
	eq(Dv.TERZA.size(), Car.KITS.size(), "una terza maglia per ogni colore")
	for k in Car.KITS.size():
		var t: Array = Dv.tre(k)
		for i in 3:
			for j in range(i + 1, 3):
				check(not Dv.simili(int(t[i][0]), int(t[j][0])), "%s: maglie %d e %d di colore diverso" % [Car.KITS[k][0], i, j])
	return done()


# Luis 2026-11-25: "mi trovo contro una squadra biancarossa e la mia seconda maglia è bianca-arancione"
func test_conta_anche_il_secondo_colore() -> bool:
	check(Dv.confuse([0xc8102e, 0xffffff, 0xc8102e], [0xf4f4f4, 0xc8102e, 0xf4f4f4]), "rossa-bianca e bianca-rossa si confondono")
	check(not Dv.confuse([0xc8102e, 0xffffff, 0xc8102e], [0x16161c, 0xe8e8e8, 0x16161c]), "rossa-bianca e nera si distinguono")
	var mia := {"kit": kit_di(0)} # Rosso fuori casa contro il Rosso
	var avv := {"kit": kit_di(0)}
	Dv.assegna(mia, 0, avv, 0, false)
	check(not Dv.simili(mia.kit.shirt, Dv.BIANCO), "contro la biancorossa non vesto bianco a righe rosse")
	check(not Dv.confuse([mia.kit.shirt, mia.kit.shorts], [avv.kit.shirt, avv.kit.shorts]), "e le divise si distinguono")
	return done()
