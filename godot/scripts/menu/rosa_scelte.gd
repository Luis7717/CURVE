# Rosa: i tre tasti in alto (Formazione, Attacco, Difesa) e il loro menu a comparsa (Luis 2026-11-24).
# Tasto = due righe (cosa si sceglie, in piccolo; scelta attuale, in giallo). Menu = velo scuro su tutto lo schermo,
# riquadro con titolo e ×, una voce grande per scelta (nome + riga di spiegazione, con la formazione disegnata a
# puntini se c'è lo schema), la scelta attuale in giallo. Si chiude toccando fuori, con la × o scegliendo.
extends RefCounted

const T := preload("res://scripts/menu/tema_menu.gd")
const U := preload("res://scripts/menu/ui.gd")

const ALTEZZA_TASTO := 58.0
const ALTEZZA_VOCE := 58.0
const LARGHEZZA_MENU := 420.0     # al massimo; sull'iPhone è lo schermo meno i margini
const MARGINE_MENU := 14.0
const TESTA_MENU := 78.0          # titolo, × e bordi del riquadro: il resto dell'altezza è per le voci
const VELO := Color(0.02, 0.035, 0.07, 0.78)
const SCHEMA := Vector2(34, 44)   # formazione disegnata a puntini nella voce
const PUNTINO := 2.6
## zone di movimento (sim/zone.gd) disegnate come caselle accese su un campo verticale, porta nostra in basso
const ZONE_PICCOLE := Vector2(34, 44)  # nella voce di una scelta
const ZONE_GRANDI := Vector2(96, 124)  # in testa al menu delle istruzioni
const ZONE_TRE := Vector2(90, 116)     # in testa, quando i campi sono tre (anche la conduzione palla)
const ZONA_ACCESA := Color(0.33, 0.86, 0.36, 0.9)
const ZONA_SPENTA := Color(1, 1, 1, 0.05)
const COMPARSA := 0.16            # s: dissolvenza del menu


## tasto in alto: etichetta piccola sopra, scelta attuale in giallo sotto
static func tasto(etichetta: String, valore: String, cb: Callable) -> Button:
	var b := U.bottone("", "", cb, ALTEZZA_TASTO)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var st := T.stile(T.PANEL2, 14, T.LINE2, 1, Vector4(6, 6, 6, 6))
	b.add_theme_stylebox_override("normal", st)
	b.add_theme_stylebox_override("hover", st)
	b.add_theme_stylebox_override("pressed", T._premuto(st))
	var v := U.vbox(1)
	v.set_anchors_preset(Control.PRESET_FULL_RECT)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var e := U.testo(Lingua.t(etichetta).to_upper(), 10.5, T.DIM, T.PESO_NERO, HORIZONTAL_ALIGNMENT_CENTER)
	var val := U.testo(valore + "  ▾", 15, T.GOLD, T.PESO_NERO, HORIZONTAL_ALIGNMENT_CENTER)
	for l: Label in [e, val]:
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		l.clip_text = true
		l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		v.add_child(l)
	b.add_child(v)
	return b


## menu a comparsa sopra tutto. voci = [{id, nome, spiega, schema (facoltativo: posti [ruolo, x, y] della formazione)}];
## area = rettangolo dove stare (area sicura); scegli(id) e chiudi() le chiama chi apre.
static func menu(titolo: String, voci: Array, scelto: String, area: Rect2, scegli: Callable, chiudi: Callable, sopra: Control = null) -> Control:
	var velo := ColorRect.new()
	velo.color = VELO
	velo.set_anchors_preset(Control.PRESET_FULL_RECT)
	velo.mouse_filter = Control.MOUSE_FILTER_STOP
	velo.gui_input.connect(func(ev: InputEvent) -> void:
		if (ev is InputEventMouseButton and not ev.pressed) or (ev is InputEventScreenTouch and not ev.pressed):
			chiudi.call())
	var w := minf(LARGHEZZA_MENU, area.size.x - 2.0 * MARGINE_MENU)
	var pann := U.pannello("PannelloRosa")
	pann.mouse_filter = Control.MOUSE_FILTER_STOP   # i tocchi sul riquadro non chiudono
	pann.custom_minimum_size.x = w
	var v := U.vbox(6)
	pann.add_child(v)
	var testa := U.hbox(8)
	var tit := U.testo(Lingua.t(titolo).to_upper(), 13, T.TXT, T.PESO_NERO)
	tit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tit.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	testa.add_child(tit)
	var x := U.bottone("×", "Chiudi", chiudi, 38)
	x.custom_minimum_size.x = 38
	testa.add_child(x)
	v.add_child(testa)
	if sopra != null: # (facoltativo) qualcosa sopra le voci: le zone del giocatore nelle istruzioni
		v.add_child(sopra)
	# tante voci (14 moduli, Luis 2026-11-26): la lista scorre dentro il riquadro, che resta nello schermo
	var lista := U.vbox(6)
	lista.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var i_scelto := 0
	for i in voci.size():
		var voce: Dictionary = voci[i]
		if str(voce.get("sezione", "")) != "": # titolo di un gruppo (posto vuoto della Rosa: ruolo, seconda scelta...)
			var sz := U.testo(Lingua.t(str(voce.sezione)).to_upper(), 11.5, T.GOLD, T.PESO_NERO)
			sz.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			lista.add_child(sz)
			continue
		if voce.id == scelto:
			i_scelto = i
		lista.add_child(_voce(voce, voce.id == scelto, scegli))
	var alta := voci.size() * (ALTEZZA_VOCE + 6.0) - 6.0
	var spazio := area.size.y - 2.0 * MARGINE_MENU - TESTA_MENU - (sopra.get_combined_minimum_size().y + 6.0 if sopra != null else 0.0)
	if alta <= spazio:
		v.add_child(lista)
	else:
		var sc := ScrollContainer.new()
		sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		sc.custom_minimum_size.y = spazio
		sc.scroll_deadzone = 6
		sc.add_child(lista)
		v.add_child(sc)
		# la scelta attuale in vista
		var giu := maxf(0.0, (i_scelto + 0.5) * (ALTEZZA_VOCE + 6.0) - spazio / 2.0)
		sc.ready.connect(func() -> void: sc.set_deferred("scroll_vertical", int(giu)))
	velo.add_child(pann)
	# al centro dell'area sicura, ricalcolato quando il velo prende la misura dello schermo o il riquadro cresce
	# (segnali dei nodi stessi: spariscono col menu chiuso)
	var centra := func() -> void:
		pann.size = pann.get_combined_minimum_size()
		pann.position = area.position + (area.size - pann.size) / 2.0
	velo.resized.connect(centra)
	pann.minimum_size_changed.connect(centra)
	velo.modulate.a = 0.0
	velo.ready.connect(func() -> void: velo.create_tween().tween_property(velo, "modulate:a", 1.0, COMPARSA))
	return velo


# una voce: (schema) nome + spiegazione; la scelta attuale ha fondo e bordo gialli
static func _voce(voce: Dictionary, on: bool, scegli: Callable) -> Button:
	var b := U.bottone("", "", scegli.bind(voce.id), ALTEZZA_VOCE)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var st := T.stile(Color(T.GOLD, 0.14) if on else T.PANEL2, 12, T.GOLD if on else T.LINE2, 2 if on else 1, Vector4.ZERO)
	b.add_theme_stylebox_override("normal", st)
	b.add_theme_stylebox_override("hover", st)
	b.add_theme_stylebox_override("pressed", T._premuto(st))
	var m := MarginContainer.new()
	m.set_anchors_preset(Control.PRESET_FULL_RECT)
	m.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for lato: String in ["margin_left", "margin_right"]:
		m.add_theme_constant_override(lato, 10)
	var h := U.hbox(10)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	m.add_child(h)
	if voce.has("schema"):
		h.add_child(_schema(voce.schema, on))
	elif voce.has("bandiera"):
		var bd := MenuBandiera.nodo(str(voce.bandiera), 30, 20)
		bd.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(bd)
	elif voce.has("zone"):
		h.add_child(campo_zone(voce.zone.celle, voce.zone.posto, ZONE_PICCOLE))
		if voce.has("zone2"): # compiti: senza palla e con la palla, uno accanto all'altro
			var z2 := campo_zone(voce.zone2.celle, voce.zone2.posto, ZONE_PICCOLE)
			z2.name = "CampoZone2" # due nodi con lo stesso nome nello stesso padre: Godot rinominerebbe il secondo
			h.add_child(z2)
	var col := U.vbox(1)
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var nome := U.testo(str(voce.nome), 16, T.GOLD if on else T.TXT, T.PESO_NERO)
	var sp := U.paragrafo(str(voce.spiega), 12, T.TXT if on else T.NOTE)
	sp.add_theme_constant_override("line_spacing", -2)
	sp.max_lines_visible = int(voce.get("righe", 2)) # compito: spiegazione + con la palla + fase offensiva
	for l: Label in [nome, sp]:
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		col.add_child(l)
	h.add_child(col)
	if voce.has("voto"): # valutazione a destra (posto vuoto della Rosa: quanto vale in quel posto)
		var vt := U.valutazione(int(voce.voto), MenuDati.ovr_cls(int(voce.voto)))
		vt.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		vt.mouse_filter = Control.MOUSE_FILTER_IGNORE
		h.add_child(vt)
	b.add_child(m)
	# alta quanto serve se la spiegazione va su due righe
	m.minimum_size_changed.connect(func() -> void: b.custom_minimum_size.y = maxf(ALTEZZA_VOCE, m.get_combined_minimum_size().y + 10.0))
	return b


# formazione a puntini: porta in basso, attacco in alto (come le carte nella Rosa)
static func _schema(F: Array, on: bool) -> Control:
	var c := Control.new()
	c.custom_minimum_size = SCHEMA
	c.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.draw.connect(func() -> void:
		var r := Rect2(Vector2.ZERO, SCHEMA)
		c.draw_rect(r, Color(1, 1, 1, 0.05))
		c.draw_rect(r, Color(1, 1, 1, 0.14), false, 1.0)
		c.draw_line(Vector2(0, SCHEMA.y / 2.0), Vector2(SCHEMA.x, SCHEMA.y / 2.0), Color(1, 1, 1, 0.14), 1.0)
		for slot: Array in F:
			var px: float = SCHEMA.x / 2.0 + float(slot[1]) * (SCHEMA.x / 2.0 - 4.0)
			var py: float = SCHEMA.y - 3.0 - float(slot[2]) / 0.72 * (SCHEMA.y - 6.0)
			var colore: Color = T.GOLD if on else T.TXT
			if slot[0] == "P":
				colore = T.DIM
			c.draw_circle(Vector2(px, py), PUNTINO, colore, true, -1.0, true))
	return c


## campo verticale di 5 corsie × 6 fasce (sim/zone.gd), caselle di celle (Vector2i colonna, riga; riga 0 = la nostra
## area, in basso) accese in verde, posto = punto del giocatore (x −1..1 da sinistra a destra, y 0..1 dal basso)
static func campo_zone(celle: Array, posto: Vector2, dim: Vector2) -> Control:
	const ZoneS := preload("res://sim/zone.gd")
	var c := Control.new()
	c.name = "CampoZone"
	c.custom_minimum_size = dim
	c.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	c.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.draw.connect(func() -> void:
		var cw := dim.x / ZoneS.COLONNE
		var ch := dim.y / ZoneS.RIGHE
		for col in ZoneS.COLONNE:
			for rr in ZoneS.RIGHE:
				var cella := Rect2(col * cw + 0.5, dim.y - (rr + 1) * ch + 0.5, cw - 1.0, ch - 1.0)
				c.draw_rect(cella, ZONA_ACCESA if celle.has(Vector2i(col, rr)) else ZONA_SPENTA)
		var r := Rect2(Vector2.ZERO, dim)
		c.draw_rect(r, Color(1, 1, 1, 0.22), false, 1.0)
		c.draw_line(Vector2(0, dim.y / 2.0), Vector2(dim.x, dim.y / 2.0), Color(1, 1, 1, 0.22), 1.0)
		var px: float = dim.x / 2.0 + posto.x * (dim.x / 2.0 - 4.0)
		var py: float = dim.y - 4.0 - posto.y * (dim.y - 8.0)
		var rag := maxf(PUNTINO, dim.x / 26.0)
		c.draw_circle(Vector2(px, py), rag + 1.2, Color(0, 0, 0, 0.6), true, -1.0, true)
		c.draw_circle(Vector2(px, py), rag, T.GOLD, true, -1.0, true))
	return c
