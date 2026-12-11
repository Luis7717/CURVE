# Editor dello stemma, del campione, dell'aspetto di un giocatore e dello stile della divisa (src/editor.js).
# arg = {flow: "new" | "crest" | "look" | "kit", club, kit (flow new), id (flow look), mode, tab (per le prove)}.
# Modi: "crest" (stemma), "champ" (campione: viso, capelli, divisa, nome e ruolo), "look" (viso, capelli, scarpe di
# un giocatore della rosa), "kit" (stile della divisa). Nuova squadra: stemma → campione → Carriera.create, poi
# l'allenamento guidato. Sopra resta fisso il palco (stemma grande o giocatore 3D che gira), poi le schede, in
# mezzo le scelte che scorrono, in fondo Casuale e Avanti / Salva.
# Il campione ha anche la scheda Esultanza (nella creazione e poi in "look" se il giocatore è il campione): si sceglie
# tra le 15 di scripts/partita/esultanze.gd e il modellino la fa vedere (MenuAnteprima.mostra_esultanza).
# Fisico del campione (altezza e corporatura, scripts/carriera/fisico.gd): nella creazione sta nella scheda Nome,
# in "look" (solo il campione) nella scheda Fisico; il modellino cambia subito altezza e larghezza.
extends MenuSchermata

const Asp := preload("res://scripts/carriera/aspetto.gd")
const Esultanze := preload("res://scripts/partita/esultanze.gd")
const CarrieraScript := preload("res://scripts/carriera/carriera.gd")
const Fisico := preload("res://scripts/carriera/fisico.gd")
const Nazioni := preload("res://scripts/carriera/nazioni.gd")
const Scelte := preload("res://scripts/menu/rosa_scelte.gd")
const SCHEDA_ESULTANZA := ["cele", "Esultanza"]
const SCHEDA_FISICO := ["body", "Fisico"]
const SCHEDA_RUOLO := ["role", "Ruolo"] # ruolo e tipo del campione nel menu Aspetto (Luis 2026-12-11)
const KIT_LABELS := {"fit": "Maglia", "sleeves": "Maniche", "collar": "Colletto", "pattern": "Motivo", "shorts": "Pantaloncini", "socks": "Calzettoni"}
const SCHEDE := {
	"crest": [["shape", "Forma"], ["pattern", "Motivo"], ["icon", "Simbolo"]],
	"champ": [["face", "Viso"], ["hair", "Capelli"], ["kit", "Divisa"], ["me", "Nome"], SCHEDA_ESULTANZA],
	"look": [["face", "Viso"], ["hair", "Capelli"], ["boots", "Scarpe"]],
	"kit": [["kit", "Divisa"]],
}
const TITOLI := {"crest": "Lo stemma", "champ": "Crea il tuo campione", "look": "Aspetto", "kit": "Stile della divisa"}
## ruoli specifici tra cui scegliere (sim/ruoli.gd), dal portiere all'attacco
const RUOLI := ["P", "TS", "DC", "TD", "CDC", "CC", "ES", "ED", "COC", "AS", "ATT", "AD"]
const NUMERI_RAPIDI := [7, 9, 10, 11, 1, 4, 8, 99]
const GK_KIT := {"shirt": 0x27e0c0, "shorts": 0x0c5c52, "socks": 0x27e0c0}
const PALCO_ALTO := 0.38         # frazione dello schermo (min(38vh, 320px) del web)
const PALCO_MAX := 320.0
const PALCO_STEMMA := 0.34
const FACCIA := 76.0             # lato del viso disegnato nel palco
const NOME_MAX := 20             # lettere del nome del campione

var flow := ""
var mode := ""
var tab := ""
var d: Dictionary = {}
var _palco: Control = null       # resta tra un ridisegno e l'altro (l'anteprima 3D non si ricrea)
var _anteprima: MenuAnteprima = null
var _faccia: MenuFaccia = null
var _stemma_grande: MenuStemma = null
var _cartellino: Label = null
var tastiera: MenuTastiera = null   # tastiera del nome aperta (scheda Nome)


func prepara() -> void:
	ferma = false
	soldi = false
	var a: Dictionary = arg if arg is Dictionary else {}
	flow = str(a.get("flow", "crest"))
	match flow:
		"new":
			_apri_nuova(str(a.get("club", "FC Tiro a Giro")), int(a.get("kit", 1)))
		"look":
			if not _apri_aspetto(a.get("id")):
				flow = "crest"
				_apri_stemma()
		"kit":
			_apri_divisa()
		_:
			_apri_stemma()
	if a.has("mode"):
		mode = str(a.mode)
		tab = SCHEDE[mode][0][0]
	if a.has("tab"):
		tab = str(a.tab)
	_titoli()


func _titoli() -> void:
	titolo = TITOLI[mode]
	pillola = ("1 di 2" if mode == "crest" else "2 di 2") if flow == "new" else ""


func _apri_nuova(club: String, kit: int) -> void:
	var seme := D.hash32([club, kit, Time.get_ticks_usec()])
	d = {"club": club, "kit": kit, "crest": D.crest_from_seed(seme), "style": D.normalize_kit_style(null),
		"look": D.look_casuale(seme), "name": D.random_name(seme), "pos": "A", "ruolo": "ATT", "num": 9, "esultanza": Esultanze.PREDEFINITA,
		"altezza": Fisico.PREDEFINITO.altezza, "corporatura": Fisico.PREDEFINITO.corporatura,
		"naz": Nazioni.dal_telefono()} # nazionalità del telefono, si cambia nella scheda Nome (Luis 2026-12-04)
	mode = "crest"
	tab = "shape"


func _apri_aspetto(id: Variant) -> bool:
	var c := carriera()
	var p: Variant = c.player(id) if c != null and id != null else null
	if not p is Dictionary or not p.get("champ", false):
		return false # solo il campione creato all'inizio si modifica (Luis 2026-11-24)
	mode = "look"
	tab = "face"
	var s := stato()
	d = {"id": id, "kit": s.kit, "crest": c.crest(), "style": c.kitStyle(), "look": D.look_of(p), "name": p.name, "pos": p.pos, "num": p.get("num", 0),
		"champ": p.get("champ", false), "esultanza": CarrieraScript.esultanza_di(p),
		"ruolo": D.Ruoli.di(p), "tipo": D.Ruoli.tipo_di(p), "ruolo0": D.Ruoli.di(p), "tipo0": D.Ruoli.tipo_di(p)}
	d.merge(Fisico.di(p))
	return true


func _apri_divisa() -> void:
	var c := carriera()
	var s := stato()
	var p: Dictionary = s.squad[0]
	for q: Dictionary in s.squad:
		if q.get("champ", false):
			p = q
			break
	mode = "kit"
	tab = "kit"
	d = {"kit": s.kit, "crest": c.crest(), "style": c.kitStyle(), "look": D.look_of(p), "name": p.name, "pos": "A", "num": p.get("num", 0)}
	d.merge(Fisico.di(p))


func _apri_stemma() -> void:
	var c := carriera()
	var s := stato()
	mode = "crest"
	tab = "shape"
	d = {"kit": s.get("kit", 1), "crest": c.crest() if c != null else D.crest_from_seed(1), "club": s.get("club", "")}


func kit_scelto() -> int:
	return int(d.get("kit", 1))


func colori_squadra() -> Array:
	var k := D.kit(d.get("kit", 1))
	return [D.colore(int(k[1])), D.colore(int(k[2]))]


func torna_indietro() -> void:
	if tastiera != null and is_instance_valid(tastiera):   # prima si chiude la tastiera del nome
		_chiudi_tastiera()
		return
	if flow == "new" and mode == "champ":
		mode = "crest"
		tab = "shape"
		_cambia_palco()
		return
	_esci("")


func _esci(m: String) -> void:
	MenuSchermata.prossimo_msg = m
	match flow:
		"new":
			vai("nuova_carriera", {"club": d.club, "kit": d.kit})
		"look":
			vai("rosa", {"sel": d.id})
		_:
			vai("impostazioni")


# ---------------------------------------------------------------- costruzione
func costruisci() -> void:
	if d.is_empty():
		return
	if _palco == null:
		_crea_palco()
	fisso_sopra.add_child(_palco)
	_aggiorna_palco()
	var schede := schede_del_modo()
	if schede.size() > 1:
		fisso_sopra.add_child(_schede(schede))
	_pannello()
	fisso_sotto.add_child(_barra())


## schede del modo attuale: in "look" il campione ha anche l'Esultanza e il Fisico
func schede_del_modo() -> Array:
	var schede: Array = SCHEDE[mode].duplicate()
	if mode == "look" and d.get("champ", false):
		schede.append(SCHEDA_ESULTANZA)
		schede.append(SCHEDA_FISICO)
		if str(d.get("ruolo", "P")) != "P": # il portiere resta portiere
			schede.append(SCHEDA_RUOLO)
	return schede


func _cambia_palco() -> void:
	if _palco != null:
		_palco.queue_free()
		_palco = null
		_anteprima = null
		_faccia = null
		_stemma_grande = null
	_titoli()
	mostra(true)
	if scorri != null:
		scorri.scroll_vertical = 0


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE and _palco != null and is_instance_valid(_palco) and not _palco.is_inside_tree():
		_palco.free()


func _crea_palco() -> void:
	var vis := get_viewport_rect().size
	_palco = Control.new()
	_palco.set_meta("resta", true)
	_palco.clip_contents = true
	_palco.mouse_filter = Control.MOUSE_FILTER_PASS
	# sfondo: ellisse col colore della squadra (radial-gradient(70% 80% at 50% 38%, k1·45%, #0c1528 72%))
	var bg := ColorRect.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var m := ShaderMaterial.new()
	m.shader = load(SHADER_SFONDO_PATH)
	m.set_shader_parameter("centro", T.mix(colori_squadra()[0], 45, Color("#1d2c4b")))
	m.set_shader_parameter("mezzo", Color("#0c1528"))
	m.set_shader_parameter("bordo", Color("#0c1528"))
	m.set_shader_parameter("punto_mezzo", 0.72)
	m.set_shader_parameter("fuoco", Vector2(0.5, 0.38))
	m.set_shader_parameter("raggio", Vector2(0.7, 0.8))
	bg.material = m
	_palco.add_child(bg)
	var riga := ColorRect.new()
	riga.color = T.LINE
	riga.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	riga.offset_top = -1
	riga.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_palco.add_child(riga)
	if mode == "crest":
		_palco.custom_minimum_size.y = minf(vis.y * PALCO_STEMMA, 290.0)
		var v := U.vbox(10)
		v.set_anchors_preset(Control.PRESET_FULL_RECT)
		v.alignment = BoxContainer.ALIGNMENT_CENTER
		v.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var h := _palco.custom_minimum_size.y * 0.72 - 30.0
		_stemma_grande = MenuStemma.nuovo(d.crest, 0, 0, Vector2(h * 42.0 / 50.0, h))
		_stemma_grande.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		v.add_child(_stemma_grande)
		v.add_child(U.testo(str(d.get("club", "")), 18, T.TXT, T.PESO_NERO, HORIZONTAL_ALIGNMENT_CENTER))
		_palco.add_child(v)
		return
	_palco.custom_minimum_size.y = minf(vis.y * PALCO_ALTO, PALCO_MAX)
	_anteprima = MenuAnteprima.new()
	_anteprima.set_anchors_preset(Control.PRESET_FULL_RECT)
	_palco.add_child(_anteprima)
	# viso disegnato in alto a destra (come il web); il modello 3D mostra anche taglio, barba, sopracciglia e occhi
	var k := D.kit(d.kit)
	_faccia = MenuFaccia.nuovo(d.look, D.hex(int(k[1])), D.hex(int(k[2])), FACCIA, int(k[1]))
	_faccia.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_faccia.offset_left = -FACCIA - 12.0
	_faccia.offset_right = -12.0
	_faccia.offset_top = 10.0
	_faccia.offset_bottom = 10.0 + FACCIA
	_palco.add_child(_faccia)
	var tag := U.pannello_stile(T.stile(Color(0.039, 0.071, 0.141, 0.75), 999, T.LINE2, 1, Vector4(12, 5, 12, 5)))
	tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tag.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	tag.grow_vertical = Control.GROW_DIRECTION_BEGIN
	tag.offset_left = 12.0
	tag.offset_bottom = -10.0
	tag.offset_top = -10.0
	_cartellino = U.testo("", 13, T.TXT, T.PESO_FORTE)
	tag.add_child(_cartellino)
	_palco.add_child(tag)


func _aggiorna_palco() -> void:
	var k := D.kit(d.kit)
	if _stemma_grande != null:
		_stemma_grande.crest = d.crest
		_stemma_grande.c1 = int(k[1])
		_stemma_grande.c2 = int(k[2])
		return
	if _anteprima == null:
		return
	_cartellino.text = "%s · %s" % [d.name, str(d.num) if int(d.num) > 0 else ""]
	_anteprima.vicino = tab == "face" or tab == "hair"
	_anteprima.mostra_esultanza(str(d.get("esultanza", "")) if tab == "cele" else "")
	_anteprima.metti_fisico(_fisico_scelto())
	_anteprima.metti(_kit_figura(), _aspetto_figura())
	_faccia.look = d.look
	var gk: bool = d.pos == "P"
	_faccia.maglia = D.hex(GK_KIT.shirt if gk else int(k[1]))
	_faccia.colletto = D.hex(GK_KIT.shorts if gk else int(k[2]))
	_faccia.queue_redraw()


# colori e stile per Figura (kitFor del web: il portiere ha la sua divisa, maniche lunghe, tinta unita e girocollo).
# Niente numero né cognome sulla schiena (numero.z = 0): nella partita li disegna l'atlante di schiene.gd.
func _kit_figura() -> Dictionary:
	var k := D.kit(d.kit)
	var gk: bool = d.pos == "P"
	var kit: Dictionary = GK_KIT if gk else {"shirt": int(k[1]), "shorts": int(k[2]), "socks": int(k[1])}
	var st: Dictionary = D.normalize_kit_style(d.get("style"))
	if gk:
		st.sleeves = 1
		st.pattern = 0
		st.collar = 0
	return {"maglia": D.colore(kit.shirt), "calzoncini": D.colore(kit.shorts), "calzettoni": D.colore(kit.socks),
		"bordino": D.colore(kit.shorts), "stile": Asp.stile_figura(st), "numero": Vector4(0, 0, 0, st.fit)}


# pelle, capelli, occhi, scarpe e taglio, barba, sopracciglia: come la figura in partita (Aspetto.parametri_figura)
func _aspetto_figura() -> Dictionary:
	return Asp.parametri_figura(d.look, d.get("style"))


func _schede(schede: Array) -> Control:
	var fondo := U.pannello_stile(T.stile(Color("#0a1224"), 0, Color(0, 0, 0, 0), 0, Vector4(16, 8, 16, 8)))
	var h := U.hbox(6)
	for sk: Array in schede:
		var b := U.bottone(sk[1], "SchedaOn" if tab == sk[0] else "Scheda", _scheda.bind(sk[0]), 46)
		b.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.size_flags_stretch_ratio = 1.0
		h.add_child(b)
	fondo.add_child(h)
	return fondo


func _scheda(v: String) -> void:
	tab = v
	mostra(false)
	if scorri != null:
		scorri.scroll_vertical = 0


func _riga(nome: String, val: String) -> void:
	corpo.add_child(U.sezione(nome, val))


func _chips(chiave: String, nomi: Array, cur: Variant) -> void:
	var f := HFlowContainer.new()
	f.add_theme_constant_override("h_separation", 8)
	f.add_theme_constant_override("v_separation", 8)
	for i in nomi.size():
		var b := U.chip(str(nomi[i]), i == cur, _imposta.bind(chiave, i))
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size.x = 96
		f.add_child(b)
	corpo.add_child(f)


# pallini di colore; voce = [nome, colore, secondo colore facoltativo (punte, eterocromia)]. Oltre TINTE_IN_RIGA
# pallini (capelli, occhi) una riga sola che scorre col dito, che resta dov'era quando si sceglie un colore
const TINTE_IN_RIGA := 9
var _scorri_tinte := {}          # chiave → posizione della riga che scorre


func _tinte(chiave: String, lista: Array, cur: int) -> void:
	var lunga := lista.size() > TINTE_IN_RIGA
	var f: Container
	if lunga:
		f = U.hbox(10)
		f.add_child(U.spazio(0, 4))
	else:
		f = HFlowContainer.new()
		f.add_theme_constant_override("h_separation", 10)
		f.add_theme_constant_override("v_separation", 10)
	for i in lista.size():
		var v: Array = lista[i]
		var due := Color(v[2]) if v.size() > 2 else Color(0, 0, 0, 0)
		f.add_child(_tinta(Color(v[1]), i == cur, _imposta.bind(chiave, i), due))
	if not lunga:
		corpo.add_child(f)
		return
	f.add_child(U.spazio(0, 4))
	var sc := ScrollContainer.new()
	sc.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	sc.custom_minimum_size.y = 56
	sc.scroll_deadzone = 6
	sc.mouse_filter = Control.MOUSE_FILTER_PASS
	sc.add_child(f)
	corpo.add_child(sc)
	var pos: int = _scorri_tinte.get(chiave, -1)
	if pos < 0:   # la prima volta: il colore scelto in vista
		pos = maxi(0, cur * 56 - 120)
	sc.set_deferred("scroll_horizontal", pos)
	sc.get_h_scroll_bar().value_changed.connect(func(x: float) -> void: _scorri_tinte[chiave] = int(x))


# pallino di colore (.sw del web): 46 px, bordo d'oro quando è scelto; due.a > 0: metà destra di un altro colore
func _tinta(col: Color, on: bool, cb: Callable, due := Color(0, 0, 0, 0)) -> Control:
	var b := U.bottone("", "Vuoto", cb, 46)
	b.custom_minimum_size.x = 46
	b.draw.connect(func() -> void:
		var c := Vector2(23, 23)
		if on:
			b.draw_circle(c, 26.0, Color(1, 0.851, 0.239, 0.2))
		b.draw_circle(c, 23.0, T.GOLD if on else Color(1, 1, 1, 0.13))
		b.draw_circle(c, 20.0, col)
		if due.a > 0.0:
			var meta := PackedVector2Array()
			for k in 17:
				var a := -PI * 0.5 + PI * k / 16.0
				meta.append(c + Vector2(cos(a), sin(a)) * 20.0)
			b.draw_colored_polygon(meta, due)
		b.draw_circle(c + Vector2(0, 7), 13.0, Color(0, 0, 0, 0.12)))
	if on:
		b.scale = Vector2(1.08, 1.08)
	return b


func _pannello() -> void:
	var l: Dictionary = D.normalize_look(d.get("look", {}))
	if mode == "crest":
		_pannello_stemma()
		return
	match tab:
		"face":
			_riga("Pelle", D.SKINS[l.skin][0])
			_tinte("look.skin", D.SKINS, l.skin)
			_riga("Occhi", "")
			_chips("look.eyes", D.EYE_SHAPES, l.eyes)
			_riga("Colore degli occhi", D.EYE_COLORS[l.eyeColor][0])
			_tinte("look.eyeColor", D.EYE_COLORS, l.eyeColor)
			_riga("Sopracciglia", "")
			_chips("look.brows", D.BROWS, l.brows)
			_riga("Barba", "")
			_chips("look.beard", D.BEARDS, l.beard)
			if l.beard > 0:
				var bc: Array = D.BEARD_COLORS.duplicate(true)
				bc[0] = [bc[0][0], D.HAIR_COLORS[l.hairColor][1]]   # "come i capelli": il pallino ha il loro colore
				_riga("Colore della barba", D.BEARD_COLORS[l.beardColor][0])
				_tinte("look.beardColor", bc, l.beardColor)
		"hair":
			_riga("Taglio", Lingua.t("%d di %d") % [l.hair + 1, D.HAIR_STYLES.size()])
			_chips("look.hair", D.HAIR_STYLES, l.hair)
			_riga("Colore", D.HAIR_COLORS[l.hairColor][0])
			_tinte("look.hairColor", D.HAIR_COLORS, l.hairColor)
		"boots":
			_riga("Scarpe", D.BOOTS[l.boots][0])
			_tinte("look.boots", D.BOOTS, l.boots)
		"kit":
			corpo.add_child(U.paragrafo("Lo stile vale per tutta la squadra; i colori sono quelli scelti per la maglia.", 13.5))
			for key: String in D.KIT_KEYS:
				_riga(KIT_LABELS[key], "")
				_chips("style." + key, D.KIT_OPTS[key], d.style.get(key, 0))
			if mode == "champ":
				_riga("Scarpe del campione", D.BOOTS[l.boots][0])
				_tinte("look.boots", D.BOOTS, l.boots)
		"me":
			_pannello_nome()
			if mode == "champ":
				_pannello_fisico()
		"body":
			_pannello_fisico()
		"cele":
			_pannello_esultanza()
		"role":
			_pannello_ruolo(false)
			corpo.add_child(U.paragrafo("Cambiando ruolo o tipo le statistiche si spostano dove servono: la valutazione resta la stessa.", 13.5))


func _pannello_stemma() -> void:
	var k := D.kit(d.kit)
	corpo.add_child(U.paragrafo(Lingua.t("Colori presi dalla maglia (%s).") % k[0], 13.5))
	var lista: Array = {"shape": D.CREST_SHAPES, "pattern": D.CREST_PATTERNS, "icon": D.CREST_ICONS}[tab]
	var g := U.griglia(4, 8, 8)
	for i in lista.size():
		var c: Dictionary = d.crest.duplicate()
		c[tab] = i
		var on: bool = int(d.crest.get(tab, 0)) == i
		var b := U.bottone("", "OpzioneOn" if on else "Opzione", _imposta.bind("crest." + tab, i), 92)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var v := U.vbox(4)
		v.set_anchors_preset(Control.PRESET_FULL_RECT)
		v.offset_top = 8
		v.offset_bottom = -6
		v.alignment = BoxContainer.ALIGNMENT_CENTER
		v.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var st := MenuStemma.nuovo(c, int(k[1]), int(k[2]), Vector2(42, 50), false)
		st.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		v.add_child(st)
		var nome := U.testo(str(lista[i][0]), 11, Color("#c4d1e8"), T.PESO_FORTE, HORIZONTAL_ALIGNMENT_CENTER)
		nome.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		v.add_child(nome)
		b.add_child(v)
		g.add_child(b)
	corpo.add_child(g)


func _pannello_nome() -> void:
	_riga("Nome", "")
	# niente LineEdit né tastiera di iOS (Luis 2026-11-27: "se clicco Nome crasha l'app"): il nome è un tasto che
	# apre la tastiera del gioco (tastiera_nome.gd)
	var nome := U.bottone(Lingua.t("%s  ·  cambia") % str(d.name), "Riga", _apri_tastiera, 52)
	nome.name = "TastoNome"
	nome.alignment = HORIZONTAL_ALIGNMENT_LEFT
	nome.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	corpo.add_child(nome)
	if d.has("naz"): # nazionalità (solo nella creazione): bandiera e nome, il tocco apre l'elenco
		_riga("Nazionalità", "")
		var tn := U.bottone("", "Riga", _apri_nazioni, 52)
		tn.name = "TastoNazione"
		tn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var hn := U.hbox(10)
		hn.set_anchors_preset(Control.PRESET_FULL_RECT)
		hn.offset_left = 14
		hn.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var bn := MenuBandiera.nodo(str(d.naz), 30, 20)
		bn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		hn.add_child(bn)
		var ln := U.testo(Lingua.t("%s  ·  cambia") % Lingua.t(str(d.naz)), 16, T.TXT, T.PESO_NERO)
		ln.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		ln.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hn.add_child(ln)
		tn.add_child(hn)
		corpo.add_child(tn)
	_pannello_ruolo(true)
	_pannello_numero()


## ruoli (12, o 11 senza il portiere nel menu Aspetto) e tipo di giocatore
func _pannello_ruolo(con_portiere: bool) -> void:
	var f := U.griglia(6, 6, 8) # 12 ruoli specifici: due righe da sei
	var ruolo_ora: String = d.get("ruolo", D.Ruoli.PREDEFINITO.get(d.pos, "ATT"))
	for r: String in RUOLI:
		if r == "P" and not con_portiere:
			continue
		var b := U.chip(D.pos_name(r), ruolo_ora == r, _imposta.bind("ruolo", r))
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size.x = 0
		b.add_theme_font_size_override("font_size", 13)
		f.add_child(b)
	_riga("Ruolo", D.ruolo_nome(ruolo_ora))
	corpo.add_child(f)
	_pannello_tipo(ruolo_ora)


func _pannello_numero() -> void:
	_riga("Numero di maglia", "")
	var h := U.hbox(10)
	var meno := U.bottone("−", "", _numero.bind(-1), 56)
	meno.custom_minimum_size.x = 64
	meno.add_theme_font_size_override("font_size", 28)
	h.add_child(meno)
	var n := U.testo(str(d.num), 40, T.TXT, 900, HORIZONTAL_ALIGNMENT_CENTER)
	n.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(n)
	var piu := U.bottone("+", "", _numero.bind(1), 56)
	piu.custom_minimum_size.x = 64
	piu.add_theme_font_size_override("font_size", 28)
	h.add_child(piu)
	corpo.add_child(h)
	var q := HFlowContainer.new()
	q.add_theme_constant_override("h_separation", 8)
	q.add_theme_constant_override("v_separation", 8)
	for v: int in NUMERI_RAPIDI:
		var b := U.chip(str(v), int(d.num) == v, _imposta.bind("num", v))
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size.x = 64
		q.add_child(b)
	corpo.add_child(q)
	corpo.add_child(U.paragrafo(Lingua.t("Il campione entra in rosa come un giovane forte della Terza Divisione (%s), con l'aspetto che hai scelto.") % D.ruolo_nome(d.get("ruolo", d.pos)).to_lower(), 13.5))


## tipo di giocatore del campione (Luis 2026-12-11: "aggiungi quelle tipologie alla scelta del personaggio"):
## un tasto per tipo del ruolo, col nome e i punti forti e deboli (Ruoli.TIPI); il portiere non ne ha
func _pannello_tipo(ruolo: String) -> void:
	var tt: Dictionary = D.Ruoli.tipi(ruolo)
	if tt.is_empty():
		return
	var scelto := tipo_scelto()
	_riga("Tipo di giocatore", Lingua.t(scelto))
	var lista := U.vbox(8)
	lista.name = "TipiCampione"
	for nome: String in tt:
		var punti: Array = D.Ruoli.punti_tipo(ruolo, nome, 2)
		var forti := ", ".join(punti[0].map(func(k: String) -> String: return Lingua.t(_nome_stat(k))))
		var deboli := ", ".join(punti[1].map(func(k: String) -> String: return Lingua.t(_nome_stat(k))))
		var b := Button.new()
		b.name = "Tipo_" + nome.replace(" ", "_").replace("'", "")
		b.theme_type_variation = "ChipOn" if nome == scelto else "Chip"
		U.premi_effetto(b)
		b.custom_minimum_size = Vector2(0, 64)
		b.pressed.connect(_imposta.bind("tipo", nome))
		var v := U.vbox(2)
		v.set_anchors_preset(Control.PRESET_FULL_RECT)
		v.offset_left = 14
		v.offset_right = -14
		v.alignment = BoxContainer.ALIGNMENT_CENTER
		v.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var tn := U.testo(nome, 15, T.INK if nome == scelto else T.TXT, T.PESO_NERO) # scelto: tasto giallo, scritte scure
		tn.mouse_filter = Control.MOUSE_FILTER_IGNORE
		v.add_child(tn)
		var tp := U.testo(Lingua.t("Forte: %s · Debole: %s") % [forti, deboli], 11.5, Color(T.INK, 0.75) if nome == scelto else T.DIM, T.PESO_MEDIO)
		tp.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		tp.mouse_filter = Control.MOUSE_FILTER_IGNORE
		v.add_child(tp)
		b.add_child(v)
		lista.add_child(b)
	corpo.add_child(lista)


static func _nome_stat(k: String) -> String:
	return str(D.Ruoli.Sotto.NOMI.get(k, k))


## tipo scelto per il campione: quello in d se vale per il ruolo, sennò il primo del ruolo ("" per il portiere)
func tipo_scelto() -> String:
	var tt: Dictionary = D.Ruoli.tipi(str(d.get("ruolo", "")))
	if tt.is_empty():
		return ""
	var t: Variant = d.get("tipo")
	if t is String and tt.has(t):
		return t
	if d.has("ruolo0") and d.ruolo == d.ruolo0: # menu Aspetto, campione senza tipo e ruolo uguale: resta senza
		return ""
	return str(tt.keys()[0])


## tastiera del gioco per il nome; Fatto con un nome vuoto lascia quello di prima
func _apri_tastiera() -> void:
	_chiudi_tastiera()
	tastiera = MenuTastiera.nuova(str(d.name), NOME_MAX, sicura, func(t: String) -> void:
		if t != "":
			d.name = t.left(NOME_MAX)
		_chiudi_tastiera()
		ridisegna(), _chiudi_tastiera)
	add_child(tastiera)


## elenco delle nazioni (con bandiera) sopra tutto; la scelta va in d.naz
var _menu_naz: Control = null


func _apri_nazioni() -> void:
	_chiudi_nazioni()
	var voci: Array = []
	for n: String in Nazioni.NAZIONI:
		voci.append({"id": n, "nome": Lingua.t(n), "spiega": "", "bandiera": n})
	_menu_naz = Scelte.menu("Nazionalità", voci, str(d.naz), sicura, func(n: String) -> void:
		d.naz = n
		_chiudi_nazioni()
		ridisegna(), _chiudi_nazioni)
	_menu_naz.name = "MenuNazioni"
	add_child(_menu_naz)


func _chiudi_nazioni() -> void:
	if _menu_naz != null and is_instance_valid(_menu_naz):
		_menu_naz.queue_free()
	_menu_naz = null


func _chiudi_tastiera() -> void:
	if tastiera != null and is_instance_valid(tastiera):
		tastiera.queue_free()
	tastiera = null


## altezza e corporatura scelte (fisico.gd)
func _fisico_scelto() -> Dictionary:
	return Fisico.di({"champ": true, "altezza": d.get("altezza"), "corporatura": d.get("corporatura")})


func _pannello_fisico() -> void:
	var f := _fisico_scelto()
	_riga("Altezza", Fisico.ALTEZZE[f.altezza])
	_chips("altezza", Fisico.ALTEZZE, f.altezza)
	_riga("Corporatura", Fisico.CORPORATURE[f.corporatura])
	_chips("corporatura", Fisico.CORPORATURE, f.corporatura)
	corpo.add_child(U.paragrafo(Lingua.t("In partita: %s. Alto = più forte di testa (e il portiere copre di più), meno agile; basso = più agile nel dribbling, meno forte di testa e nei contrasti; robusto = più forte nei contrasti, meno veloce; snello = più veloce e resistente, meno forte.") % Fisico.testo_effetto(f), 13.5))


func _pannello_esultanza() -> void:
	corpo.add_child(U.paragrafo("Dopo ogni suo gol il campione esulta così, con la telecamera su di lui. Tocca una scelta per vederla; in partita un tocco la salta.", 13.5))
	var cur := Esultanze.valida(d.get("esultanza"))
	_riga("Esultanza", Esultanze.nome(cur))
	var g := U.griglia(2, 8, 8)
	for e: Array in Esultanze.ELENCO:
		var b := U.chip(str(e[1]), e[0] == cur, _scegli_esultanza.bind(e[0]))
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size = Vector2(0, 48)
		b.clip_text = true   # i nomi lunghi non allargano la griglia oltre lo schermo
		b.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		g.add_child(b)
	corpo.add_child(g)


# scelta (anche la stessa di prima: la rifà da capo nel modellino)
func _scegli_esultanza(id: String) -> void:
	if _anteprima != null:
		_anteprima.riparti()
	_imposta("esultanza", id)


func _barra() -> Control:
	var fondo := U.pannello_stile(T.stile(Color(0.039, 0.071, 0.141, 0.95), 0, Color(0, 0, 0, 0), 0, Vector4(16, 12, 16, 14 + sicura_sotto())))
	var h := U.hbox(10)
	var r := U.bottone("Casuale", "BtnFantasma", _casuale, 56)
	r.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	r.size_flags_stretch_ratio = 1.0
	h.add_child(r)
	var ok_t := testo_prosegui()
	var ok := U.bottone(ok_t, "BtnGrande", _prosegui, 56)
	ok.name = "TastoProsegui"
	ok.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING
	ok.add_theme_font_size_override("font_size", 14 if ok_t == "Conferma tutto e prosegui" else 16)
	ok.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ok.size_flags_stretch_ratio = 1.8
	h.add_child(ok)
	fondo.add_child(h)
	return fondo


func sicura_sotto() -> float:
	return maxf(0.0, get_viewport_rect().size.y - sicura.end.y)


# ---------------------------------------------------------------- azioni
func _imposta(chiave: String, val: Variant) -> void:
	var parti := chiave.split(".")
	if parti.size() == 2:
		var o: Dictionary = d[parti[0]].duplicate()
		o[parti[1]] = val
		d[parti[0]] = o
	else:
		d[chiave] = val
	if chiave == "ruolo": # il gruppo (P/D/C/A) viene dal ruolo; il tipo torna il primo del ruolo nuovo
		d["pos"] = D.gruppo(val)
		d.erase("tipo")
	elif chiave == "pos": # solo il gruppo: ruolo predefinito del gruppo
		d["ruolo"] = D.Ruoli.PREDEFINITO.get(str(val), "ATT")
	if (chiave == "pos" or chiave == "ruolo") and str(val) == "P" and int(d.num) == 9:
		d.num = 1
	ridisegna()


func _numero(passo: int) -> void:
	d.num = posmod(int(d.num) - 1 + passo + 99, 99) + 1
	ridisegna()


func _casuale() -> void:
	var r := D.Asp.seeded(D.hash32([Time.get_ticks_usec(), randi()]))
	var seme := int(float(r.call()) * 1e9)
	if mode == "crest":
		d.crest = D.crest_from_seed(seme)
	elif tab == "kit":
		d.style = D.kit_style_from_seed(seme)
	elif tab == "me":
		d.name = D.random_name(seme)
	elif tab == "cele":
		var ids := Esultanze.ids()
		d.esultanza = ids[seme % ids.size()]
	elif tab == "body":
		d.merge(Fisico.daSeme(seme, d.get("pos", "A")), true)
	elif tab == "role":
		var tt: Array = D.Ruoli.tipi(str(d.get("ruolo", ""))).keys()
		if not tt.is_empty():
			d.tipo = tt[seme % tt.size()]
	else:
		# "Casuale" cambia solo la scheda aperta, il resto resta com'è
		var nuovo := D.look_casuale(seme)
		var l: Dictionary = d.look.duplicate()
		if tab == "hair":
			l.hair = nuovo.hair
			l.hairColor = nuovo.hairColor
		elif tab == "boots":
			l.boots = nuovo.boots
		else:
			for k: String in nuovo:
				if k != "hair" and k != "hairColor" and k != "boots":
					l[k] = nuovo[k]
		d.look = l
	ridisegna()


## nella creazione (Luis 2026-12-08): il tasto giallo va alla scheda dopo ("Prosegui"); nell'ultima del campione
## (Esultanza) diventa "Conferma tutto e prosegui" e parte l'allenamento guidato. Fuori dalla creazione "Salva".
func testo_prosegui() -> String:
	if flow != "new":
		return "Salva"
	if mode == "champ" and _ultima_scheda():
		return "Conferma tutto e prosegui"
	return "Prosegui"


func _ultima_scheda() -> bool:
	var schede := schede_del_modo()
	return schede.is_empty() or str(schede[-1][0]) == tab


func _prosegui() -> void:
	if flow == "new" and not _ultima_scheda():
		var schede := schede_del_modo()
		for i in schede.size() - 1:
			if str(schede[i][0]) == tab:
				_scheda(str(schede[i + 1][0]))
				return
	_conferma()


func _conferma() -> void:
	var c := carriera()
	if mode == "crest" and flow == "new":
		mode = "champ"
		tab = "face"
		_cambia_palco()
		return
	match flow:
		"new":
			if c == null:
				c = _carriera_nuova()
			c.create(d.club, d.kit)
			c.setCrest(d.crest)
			c.setKitStyle(d.style)
			var champ: Dictionary = c.addChampion({"name": d.name, "pos": d.pos, "ruolo": d.get("ruolo"), "look": d.look, "num": d.num,
				"tipo": tipo_scelto()})
			c.setEsultanza(champ.id, d.get("esultanza", Esultanze.PREDEFINITA))
			c.setFisico(champ.id, d.get("altezza"), d.get("corporatura"))
			c.setNazione(champ.id, d.get("naz"))
			gioca("allenamento")
		"crest":
			c.setCrest(d.crest)
			_esci("Stemma salvato")
		"kit":
			c.setKitStyle(d.style)
			_esci("Divisa salvata")
		"look":
			c.setLook(d.id, d.look)
			if d.get("champ", false):
				c.setEsultanza(d.id, d.get("esultanza"))
				c.setFisico(d.id, d.get("altezza"), d.get("corporatura"))
				if str(d.get("ruolo", "P")) != "P" and (d.ruolo != d.get("ruolo0") or tipo_scelto() != str(d.get("tipo0", ""))):
					c.setRuoloCampione(d.id, str(d.ruolo), tipo_scelto()) # solo se cambiati: niente tipo messo di nascosto
			_esci("Aspetto salvato")


# nessuna carriera ancora (primo avvio senza App): se ne crea una e la si dà ad App se c'è
func _carriera_nuova() -> Object:
	var c := Carriera.new()
	var ap := app()
	if ap != null and "carriera" in ap:
		ap.set("carriera", c)
	else:
		MenuSchermata.carriera_prova = c
	return c
