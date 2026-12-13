# Video a premio per i crediti (scripts/carriera/video_premio.gd, Luis 2026-12-03): 2 al giorno da 100 crediti,
# il terzo non dà niente, il giorno dopo si riparte; salvataggio vecchio senza la chiave; il conteggio resta dopo
# il salvataggio.
extends "test_base.gd"

const Salv := preload("res://scripts/carriera/salvataggio.gd")
const CarrieraScript := preload("res://scripts/carriera/carriera.gd")
const VP := preload("res://scripts/carriera/video_premio.gd")
const DIR := "user://prove_carriera/"


func _nuova(nome_file: String) -> CarrieraScript:
	DirAccess.make_dir_recursive_absolute(DIR)
	var c := CarrieraScript.new()
	c.percorso = DIR + nome_file
	Salv.cancella(c.percorso)
	c.create("Prova Video", 2, 7)
	return c


func test_due_video_al_giorno_poi_basta() -> bool:
	var c := _nuova("video_giorno.json")
	var soldi := int(c.s.money)
	eq(VP.rimasti(c.s, "2026-12-03"), 2, "si parte con 2 video")
	eq(VP.guardato(c, "2026-12-03"), VP.CREDITI, "primo video: crediti")
	eq(VP.rimasti(c.s, "2026-12-03"), 1, "ne resta 1")
	eq(VP.guardato(c, "2026-12-03"), VP.CREDITI, "secondo video: crediti")
	eq(VP.rimasti(c.s, "2026-12-03"), 0, "finiti")
	eq(VP.guardato(c, "2026-12-03"), 0, "il terzo non dà niente")
	eq(int(c.s.money), soldi + 2 * VP.CREDITI, "200 crediti in tutto")
	eq(VP.rimasti(c.s, "2026-12-04"), 2, "il giorno dopo di nuovo 2")
	eq(VP.guardato(c, "2026-12-04"), VP.CREDITI, "e danno crediti")
	return done()


func test_salvataggio_vecchio_e_ricaricato() -> bool:
	var c := _nuova("video_salva.json")
	c.s.erase("videoPremio")
	eq(VP.rimasti(c.s, "2026-12-03"), 2, "senza la chiave: 2 video")
	VP.guardato(c, "2026-12-03")
	var c2 := CarrieraScript.new()
	c2.percorso = c.percorso
	check(c2.load(), "ricaricato")
	eq(VP.rimasti(c2.s, "2026-12-03"), 1, "ricaricato: ne resta 1")
	return done()


func test_premio_secondo_la_divisione() -> bool:
	var c := _nuova("video_divisione.json")
	var d := c.div()
	eq(VP.crediti(c.s), VP.CREDITI_DIV[d], "premio della divisione di partenza")
	var premi := []
	for k in 3:
		c.s.divs[d].erase("me")
		c.s.divs[k].append("me")
		d = k
		premi.append(VP.crediti(c.s))
	eq(premi, [400, 200, 100], "Prima 400, Seconda 200, Terza 100")
	var soldi := int(c.s.money)
	c.s.divs[d].erase("me")
	c.s.divs[1].append("me")
	eq(VP.guardato(c, "2026-12-13"), 200, "in Seconda il video dà 200")
	eq(int(c.s.money), soldi + 200, "soldi in più")
	eq(VP.crediti({}), VP.CREDITI, "senza divisione: 100")
	return done()
