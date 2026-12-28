# 1 contro 1 su internet (scripts/rete/rete_epic.gd): le parti che non hanno bisogno di Epic né del plugin.
extends "test_base.gd"

const ReteEpic := preload("res://scripts/rete/rete_epic.gd")
const ReteLan := preload("res://scripts/rete/rete_lan.gd")
const Lockstep := preload("res://scripts/rete/lockstep.gd")
const Squadre := preload("res://scripts/partita/squadre_prova.gd")


func test_messaggi_grandi_spezzati_e_riuniti() -> bool:
	var e: Node = ReteEpic.new()
	var msg := {"t": "ciao", "squadra": Squadre.casa(), "altra": Squadre.ospiti()}
	var pezzi: Array = ReteEpic.spezza(var_to_bytes(msg))
	check(pezzi.size() > 1, "un messaggio con le squadre sta in più pezzi (%d)" % pezzi.size())
	var arrivato: Variant = null
	for i in pezzi.size():
		check((pezzi[i] as PackedByteArray).size() <= 1170, "pezzo entro il limite di Epic")
		arrivato = e.unisci(pezzi[i])
		check((arrivato != null) == (i == pezzi.size() - 1), "intero solo all'ultimo pezzo")
	eq(var_to_bytes(arrivato), var_to_bytes(msg), "stesso messaggio")
	eq(e.unisci(ReteEpic.spezza(var_to_bytes([1, 2]))[0]), null, "non è un messaggio: scartato")
	eq((e.unisci(ReteEpic.spezza(var_to_bytes({"t": "x"}))[0]) as Dictionary).t, "x", "poi si riprende")
	e.free()
	return done()


func test_ritardo_secondo_il_collegamento() -> bool:
	eq(ReteEpic.ritardo_per(5.0), Lockstep.RITARDO, "vicini: come in Wi-Fi")
	eq(ReteEpic.ritardo_per(200.0), 8, "200 ms di andata e ritorno")
	eq(ReteEpic.ritardo_per(5000.0), ReteEpic.RITARDO_MAX, "mai oltre il massimo")
	eq(Lockstep.new(_partita(), 0, 999).ritardo, Lockstep.RITARDO_MAX, "un ritardo assurdo dall'altro telefono si limita")
	return done()


static func _partita() -> Object:
	return SimMatchScript.new({"seed": 1, "halfLen": 30, "human": [true, true], "teams": [Squadre.casa(), Squadre.ospiti()]})


func test_codice_e_chiavi() -> bool:
	for i in 50:
		check(ReteEpic.codice_valido(ReteEpic.nuovo_codice()), "codice nuovo valido")
	for c: String in ["", "12345", "1234567", "12a456", "-12345", "+12345"]:
		check(not ReteEpic.codice_valido(c), "codice sbagliato: %s" % c)
	var testo := "Product ID = a\r\nSandbox ID = b\r\nDeployment ID = c\r\nClient ID = d\r\nClient Secret = e=f\r\n"
	eq(ReteEpic.leggi_chiavi(testo), {"product_id": "a", "sandbox_id": "b", "deployment_id": "c", "client_id": "d", "client_secret": "e=f"}, "chiavi")
	eq(ReteEpic.leggi_chiavi("Product ID = a"), {}, "manca qualcosa = niente")
	return done()


func test_dati_strani_di_un_altro_telefono_scartati() -> bool:
	check(ReteLan.dati_sani({"t": "ciao", "squadra": Squadre.casa()}), "una squadra vera passa")
	check(not ReteLan.dati_sani({"t": "x".repeat(500)}), "testo enorme")
	check(not ReteLan.dati_sani({"n": NAN}), "numero non valido")
	var giu: Array = []
	for i in 30:
		giu = [giu]
	check(not ReteLan.dati_sani(giu), "liste dentro liste")
	return done()
