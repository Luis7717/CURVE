# Festa della coppa (Luis 2026-12-15: "metti un piccolo video della squadra attorno al campione, con il campione che
# alza la coppa (oro se primo, argento secondo, bronzo terzo). Poi man mano che la divisione aumenta la coppa diventa
# più bella ed elaborata. Fai anche scendere intorno le stelle filanti e sullo sfondo metti i fuochi d'artificio. Per
# la Champions la coppa è la stessa della Champions League, falla simile").
# Quando: dal CONTINUA del dopo partita (dopo_partita.gd), a fine stagione se la squadra ha chiuso tra le prime 3
# (da_stagione, Carriera.endSeason) e dopo la finale di Champions vinta (da_coppa, Champions.registra). Dura DURATA s
# veri, un tocco la salta; poi va a `dopo` (fine_stagione, o hub / metà stagione dopo la Champions) con `dopo_arg`.
# arg = {posto, div, champions, outcome?, dopo, dopo_arg}. Scena 3D: festa_coppa_3d.gd, coppe: coppa_3d.gd.
# Prova da sola: $G --path godot res://scenes/menu/festa_coppa.tscn -- --posto=1 --div=0 [--champions]
#   [--schermata=FILE --dopo=SEC]   (con --schermata non passa da sola alla schermata dopo)
extends MenuSchermata

const Festa3D := preload("res://scripts/menu/festa_coppa_3d.gd")
const Coppa := preload("res://scripts/menu/coppa_3d.gd")
const Asp := preload("res://scripts/carriera/aspetto.gd")

const DURATA := 7.0
const COMPAGNI_N := 7
const TITOLO_DIM := 40
const TITOLO_LETTERE := 12.5

var _via := false
var _opz := {}
var _festa: Node3D = null


## festa a fine stagione: risultato di Carriera.endSeason ({pos, div, outcome}); null se fuori dalle prime 3
static func da_stagione(st: Variant) -> Variant:
	if not st is Dictionary:
		return null
	var pos := int(st.get("pos", 0))
	if pos < 1 or pos > 3:
		return null
	return {"posto": pos, "div": clampi(int(st.get("div", 2)), 0, 2), "champions": false, "outcome": str(st.get("outcome", ""))}


## festa della Champions: res.coppa di Champions.registra ({vinta, finale}); null se non è la finale vinta
static func da_coppa(coppa: Variant) -> Variant:
	if not coppa is Dictionary or not coppa.get("vinta", false):
		return null
	return {"posto": 1, "div": 0, "champions": true, "outcome": "coppa"}


## scritta grande: CHAMPIONS VINTA! / CAMPIONI! / PROMOSSI! / 2° POSTO / 3° POSTO
static func titolo_di(f: Dictionary) -> String:
	if f.get("champions", false):
		return Lingua.t("CHAMPIONS VINTA!")
	var o := str(f.get("outcome", ""))
	var posto := int(f.get("posto", 1))
	if o == "champ" or (posto == 1 and int(f.get("div", 2)) == 0):
		return Lingua.t("CAMPIONI!")
	if o == "up" or (o == "" and posto <= 2 and int(f.get("div", 2)) > 0):
		return Lingua.t("PROMOSSI!")
	return Lingua.t("%d° POSTO") % posto


## carattere del titolo: TITOLO_DIM finché entra (circa TITOLO_LETTERE lettere), poi più piccolo ("CHAMPIONS VINTA!" usciva)
static func dim_titolo(testo: String) -> int:
	return mini(TITOLO_DIM, int(floor(TITOLO_DIM * TITOLO_LETTERE / maxf(1.0, float(testo.length())))))


static func sottotitolo_di(f: Dictionary) -> String:
	if f.get("champions", false):
		return Lingua.t("La coppa più importante")
	return Lingua.t("%s · %d° posto") % [MenuSchermata.D.div_names()[clampi(int(f.get("div", 2)), 0, 2)], int(f.get("posto", 1))]


func prepara() -> void:
	con_testata = false
	ferma = true
	_leggi_opzioni()
	if not arg is Dictionary:
		arg = {"posto": int(_opz.get("posto", "1")), "div": int(_opz.get("div", "2")), "champions": _opz.has("champions"),
			"dopo": "fine_stagione", "dopo_arg": null}


func _leggi_opzioni() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--"):
			var p := a.substr(2).split("=", true, 1)
			_opz[p[0]] = p[1] if p.size() > 1 else "1"


func crea_sfondo() -> Control:
	var f: Dictionary = arg if arg is Dictionary else {}
	var box := Control.new()
	box.name = "Sfondo"
	box.set_anchors_preset(Control.PRESET_FULL_RECT)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if OS.get_cmdline_user_args().has("--senza-3d"):
		var r := ColorRect.new()
		r.color = Color("#070b18")
		r.set_anchors_preset(Control.PRESET_FULL_RECT)
		box.add_child(r)
		return box
	var champ := bool(f.get("champions", false))
	var liv := 2 if champ else Coppa.livello(int(f.get("div", 2)))
	var g := giocatore_sfondo()
	_festa = Festa3D.new()
	_festa.name = "Festa3D"
	_festa.imposta(liv, Coppa.metallo(int(f.get("posto", 1)), champ), champ, g[0], g[1], aspetti_compagni(COMPAGNI_N))
	if _opz.has("tempo"):
		_festa.hold = float(_opz.tempo)
	box.add_child(_festa)
	return box


## aspetto dei compagni per la festa: i titolari della carriera (non il campione), sennò facce a caso
func aspetti_compagni(n: int) -> Array:
	var out: Array = []
	var s := stato()
	if not s.is_empty():
		for id: Variant in s.get("lineup", []):
			var c: Object = carriera()
			var p: Variant = c.player(id) if c != null and c.has_method("player") else null
			if p is Dictionary and not p.get("champ", false) and p.get("pos", "") != "P":
				var l := D.look_of(p)
				out.append({"skin": D.SKINS[l.skin][1], "hair": D.HAIR_COLORS[l.hairColor][1], "look": l, "fisico": FisicoSfondo.di(p)})
	var i := 0
	while out.size() < n:
		var l2 := Asp.lookOf({"id": 9000 + i, "name": "festa_%d" % i})
		out.append({"skin": D.SKINS[l2.skin][1], "hair": D.HAIR_COLORS[l2.hairColor][1], "look": l2})
		i += 1
	return out.slice(0, n)


func costruisci() -> void:
	var f: Dictionary = arg if arg is Dictionary else {}
	corpo.add_child(U.spazio(maxf(0.0, get_viewport_rect().size.y * 0.04)))
	var col := Color("#ffd23f") if int(f.get("posto", 1)) == 1 or f.get("champions", false) else (Color("#dfe6f0") if int(f.get("posto", 1)) == 2 else Color("#f0a46a"))
	var titolo := titolo_di(f)
	var tit := U.testo(titolo, dim_titolo(titolo), col, T.PESO_NERO, HORIZONTAL_ALIGNMENT_CENTER)
	tit.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	tit.add_theme_constant_override("outline_size", 10)
	corpo.add_child(tit)
	var sub := U.testo(sottotitolo_di(f), 17, Color("#e8eefc"), T.PESO_FORTE, HORIZONTAL_ALIGNMENT_CENTER)
	sub.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	sub.add_theme_constant_override("outline_size", 6)
	corpo.add_child(sub)
	var tocca := U.testo(Lingua.t("Tocca per continuare"), 14, Color(1, 1, 1, 0.75), T.PESO_FORTE, HORIZONTAL_ALIGNMENT_CENTER)
	tocca.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	tocca.add_theme_constant_override("outline_size", 5)
	fisso_sotto.add_child(tocca)
	fisso_sotto.add_child(U.spazio(18))
	var velo := Control.new()
	velo.name = "velo_tocco"
	velo.set_anchors_preset(Control.PRESET_FULL_RECT)
	velo.mouse_filter = Control.MOUSE_FILTER_STOP
	velo.gui_input.connect(_tocco_festa)
	add_child.call_deferred(velo)
	if not _opz.has("schermata"):
		get_tree().create_timer(DURATA).timeout.connect(avanti)
	elif _opz.has("schermata"):
		_foto.call_deferred()


func _tocco_festa(ev: InputEvent) -> void:
	if (ev is InputEventMouseButton and not ev.pressed) or (ev is InputEventScreenTouch and not ev.pressed):
		avanti()


## alla schermata dopo (una volta sola)
func avanti() -> void:
	if _via or not is_inside_tree():
		return
	_via = true
	var f: Dictionary = arg if arg is Dictionary else {}
	vai(str(f.get("dopo", "fine_stagione")), f.get("dopo_arg"))


func _foto() -> void:
	await get_tree().create_timer(float(_opz.get("dopo", "3"))).timeout
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	var percorso: String = _opz.schermata
	if percorso.is_relative_path():
		percorso = ProjectSettings.globalize_path("res://").path_join("..").path_join(percorso).simplify_path()
	DirAccess.make_dir_recursive_absolute(percorso.get_base_dir())
	print("schermata %s errore=%d" % [percorso, img.save_png(percorso)])
	get_tree().quit()
