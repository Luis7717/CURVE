# Versioni leggere degli shader dei giocatori (scripts/partita/shader_livelli.gd, prova_shader.gd): Luis 2026-12-31,
# giocatori invisibili su un Android che rifiutava lo shader completo.
extends "res://tests/test_base.gd"

const Livelli := preload("res://scripts/partita/shader_livelli.gd")
const Prova := preload("res://scripts/partita/prova_shader.gd")
const F := "user://prova_shader_livelli.json"


func _azzera() -> void:
	for k: String in Livelli.livelli:
		Livelli.livelli[k] = 0


# il codice che resta dopo gli #if per un livello (basta per i confronti semplici usati negli shader)
func _attivo(code: String, livello: int) -> String:
	var out: PackedStringArray = []
	var pila: Array = []   # [ramo acceso, un ramo già preso]
	for riga in code.split("\n"):
		var r := riga.strip_edges()
		if r.begins_with("#ifndef"):
			pila.append([false, true])
		elif r.begins_with("#if") or r.begins_with("#elif"):
			var p := r.split(" ")
			var n := int(p[3])
			var si: bool = {"==": livello == n, "<": livello < n, ">": livello > n}[p[2]]
			if r.begins_with("#elif"):
				var u: Array = pila.pop_back()
				pila.append([si and not u[1], u[1] or si])
			else:
				pila.append([si, si])
		elif r.begins_with("#else"):
			var u: Array = pila.pop_back()
			pila.append([not u[1], true])
		elif r.begins_with("#endif"):
			pila.pop_back()
		elif pila.all(func(x: Array) -> bool: return x[0]):
			out.append(riga)
	check(pila.is_empty(), "#if tutti chiusi")
	return "\n".join(out)


func test_livello_zero_e_lo_shader_di_sempre() -> bool:
	_azzera()
	for nome: String in Livelli.MASSIMO:
		check(Livelli.shader(nome) == load(Livelli.PERCORSI[nome]), nome + ": senza problemi resta quello completo")
	return done()


func test_ogni_livello_e_piu_leggero_e_senza_tabelle() -> bool:
	for nome: String in Livelli.MASSIMO:
		var prima := INF
		for l in int(Livelli.MASSIMO[nome]) + 1:
			var s := Livelli.variante(nome, l)
			if l > 0:
				check(s.code.begins_with("#define LIVELLO %d\n" % l), "%s: livello %d scelto" % [nome, l])
			var c := _attivo(s.code, l)
			check(c.length() < prima, "%s: il livello %d è più corto" % [nome, l])
			prima = c.length()
			check(c.count("{") == c.count("}"), "%s: parentesi pari al livello %d" % [nome, l])
			check(c.contains("void fragment()"), "%s: disegna al livello %d" % [nome, l])
			if nome == "divisa" and l >= 2:
				check(not c.contains("] = vec"), "divisa: niente tabelle al livello %d" % l)
				check(not c.contains("void light()"), "divisa: niente luce propria al livello %d" % l)
	return done()


func test_scelta_salvata_per_telefono_e_versione() -> bool:
	Livelli.livelli.divisa = 2
	Livelli.scrivi(true, "", F, "a")
	_azzera()
	var d := Livelli.leggi(F, "a")
	Livelli.riprendi(d)
	check(int(Livelli.livelli.divisa) == 2 and int(Livelli.livelli.capelli) == 0, "livelli ripresi")
	check(Livelli.leggi(F, "b").is_empty(), "versione o telefono diversi: si riprova")
	_azzera()
	DirAccess.remove_absolute(F)
	return done()


func test_chiusa_durante_la_prova_riparte_dal_livello_dopo() -> bool:
	Livelli.livelli.divisa = 1
	Livelli.scrivi(false, "divisa", F, "a")
	_azzera()
	Livelli.riprendi(Livelli.leggi(F, "a"))
	check(int(Livelli.livelli.divisa) == 2, "il livello che ha chiuso il gioco non si riprova")
	_azzera()
	DirAccess.remove_absolute(F)
	return done()


func test_conta_i_pixel_disegnati() -> bool:
	var img := Image.create(10, 10, false, Image.FORMAT_RGBA8)
	check(Prova.coperti(img) == 0.0, "foto vuota = giocatore invisibile")
	img.fill_rect(Rect2i(0, 0, 5, 10), Color.RED)
	check(is_equal_approx(Prova.coperti(img), 0.5), "metà foto coperta")
	return done()
