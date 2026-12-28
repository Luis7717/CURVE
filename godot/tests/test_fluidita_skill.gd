# Giochetti del dribbling fluidi (Luis 2026-12-28, "i dribbling sono poco naturali ancora, renderli più fluidi"): niente
# strappi di caviglie, ginocchia e giro del corpo. Misure di tools/misura_scatti_skill.gd; prima della correzione:
# caviglia 9,2, ginocchio 11,3, giro 4,7 di media, ginocchio 20,1 nella finta e giro.
extends "test_base.gd"

const Misura := preload("res://tools/misura_scatti_skill.gd")
const CS := preload("res://scripts/partita/mosse/coreo_skill.gd")
const Comune := preload("res://scripts/partita/mosse/skill/comune.gd")


func test_giochetti_senza_strappi() -> bool:
	var tot := {"cav": 0.0, "gin": 0.0, "giro": 0.0}
	for id: String in CS.IDS:
		var r := Misura.misura(id)
		for k: String in tot:
			tot[k] += float(r[k]) / CS.IDS.size()
		check(float(r.gin) < 10.0, "%s: ginocchio %.1f" % [id, r.gin])
		check(float(r.cav) < 12.0, "%s: caviglia %.1f" % [id, r.cav])
	check(tot.cav < 8.0, "caviglia, media %.2f" % tot.cav)
	check(tot.gin < 7.5, "ginocchio, media %.2f" % tot.gin)
	check(tot.giro < 3.5, "giro del corpo, media %.2f" % tot.giro)
	return done()


func test_dopo_lo_scatto_falcate_vere() -> bool:
	var al_secondo := 1.0 / Comune.PASSO_CORSA
	check(al_secondo > 4.0 and al_secondo < 7.0, "%.1f passi al secondo" % al_secondo)
	return done()
