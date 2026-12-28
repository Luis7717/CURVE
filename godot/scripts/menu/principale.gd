# Menu principale (title() di src/ui.js senza "new"): logo CURVE, frase, tre etichette, "Continua carriera",
# "Allenamento libero" (tiri, punizioni, rigori a punti) e "Nuova carriera". Senza carriera salvata porta subito alla nuova carriera (come il web).
# Dietro i pulsanti c'è lo sfondo 3D del campione che palleggia (con_3d, vedi MenuSchermata.crea_sfondo); senza
# (--senza-3d o scena mancante) resta la sfumatura con il campo disegnato.
extends MenuSchermata

const I := preload("res://scripts/menu/icone.gd")
const OMBRA_A := 0.82            # quanto è scura la sfumatura dietro ai testi
const OMBRA_SOTTO := 44.0        # px di sfumatura oltre l'ultima riga in alto
const OMBRA_TARGHETTE := 46.0    # px di sfumatura sopra le targhette

var _ombra_su: TextureRect
var _ombra_giu: TextureRect
var _testi: Control
var _targhette: Control


func prepara() -> void:
	con_testata = false
	ferma = true
	con_3d = true
	velo_3d = 0.2


func costruisci() -> void:
	var s := stato()
	if s.is_empty():
		# niente carriera: si crea subito (title('new') del web)
		vai.call_deferred("nuova_carriera")
		return
	# Luis 2026-12-28: logo e frase in alto, targhette sopra i pulsanti, in mezzo si vede il campione
	var hero := Control.new()
	hero.size_flags_vertical = Control.SIZE_EXPAND_FILL
	hero.mouse_filter = Control.MOUSE_FILTER_IGNORE
	corpo.add_child(hero)
	var v := U.vbox(0)
	v.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	hero.add_child(v)
	if sfondo_3d == null:
		var campo := MenuDisegno.nuovo(I.campo_titolo(), Vector2(400, 300), Vector2(0, 0))
		campo.modulate.a = 0.5
		campo.set_anchors_preset(Control.PRESET_FULL_RECT)
		hero.add_child(campo)
		hero.move_child(campo, 0)
		var palla := MenuDisegno.nuovo(I.pallone(), Vector2(64, 64), Vector2(64, 64))
		palla.ombra = Color(0, 0, 0, 0.5)
		palla.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		v.add_child(palla)
		v.add_child(U.spazio(14))
	v.add_child(logo(52))
	var sub := U.testo("Disegna la giocata. Vinci il campionato.", 16, T.TXT, T.PESO_FORTE, HORIZONTAL_ALIGNMENT_CENTER)
	sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(U.spazio(10))
	v.add_child(sub)
	var claim := U.hbox(8)
	claim.alignment = BoxContainer.ALIGNMENT_CENTER
	for t in ["CAMPIONATO", "PACCHETTI", "A UN DITO"]:
		var p := U.pannello("Claim")
		p.add_theme_stylebox_override("panel", T.stile(Color(T.BG0, 0.72), 999, T.LINE2, 1, Vector4(12, 6, 12, 6))) # fondo scuro: sotto passano scarpe e pallone
		p.add_child(U.testo(t, 12, T.TXT, T.PESO_FORTE))
		claim.add_child(p)
	corpo.add_child(claim)
	_testi = v
	_targhette = claim
	if sfondo_3d != null:
		_ombra_su = _ombra(true)
		_ombra_giu = _ombra(false)
		claim.item_rect_changed.connect(_metti_ombre)
		v.item_rect_changed.connect(_metti_ombre)
	var btn := U.bottone("CONTINUA CARRIERA", "BtnGrande", func() -> void: vai("hub"))
	corpo.add_child(btn)
	corpo.add_child(U.bottone("Allenamento libero", "", func() -> void: vai("allenamento_libero")))
	corpo.add_child(U.bottone("Nuova carriera", "BtnFantasma", func() -> void: vai("nuova_carriera")))


# sfumatura scura solo dietro ai testi (in alto e intorno alle targhette), tra lo sfondo 3D e i pulsanti
func _ombra(su: bool) -> TextureRect:
	var g := Gradient.new()
	var scuro := Color(T.BG0, OMBRA_A)
	g.offsets = PackedFloat32Array([0.0, 0.6, 1.0])
	g.colors = PackedColorArray([scuro, Color(T.BG0, OMBRA_A * 0.8), Color(T.BG0, 0.0)]) if su \
		else PackedColorArray([Color(T.BG0, 0.0), Color(T.BG0, OMBRA_A * 0.8), scuro])
	var tx := GradientTexture2D.new()
	tx.gradient = g
	tx.width = 4
	tx.height = 128
	tx.fill_to = Vector2(0, 1)
	var o := TextureRect.new()
	o.name = "OmbraSu" if su else "OmbraGiu"
	o.texture = tx
	o.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	o.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sfondo.add_child(o)
	return o


func _metti_ombre() -> void:
	if not is_inside_tree() or not is_instance_valid(_targhette):
		return
	var da := sfondo.get_global_rect().position
	var testi := _testi.get_global_rect()
	var t := _targhette.get_global_rect()
	_ombra_su.position = Vector2.ZERO
	_ombra_su.size = Vector2(sfondo.size.x, testi.end.y - da.y + OMBRA_SOTTO)
	_ombra_giu.position = Vector2(0, t.position.y - da.y - OMBRA_TARGHETTE)
	_ombra_giu.size = Vector2(sfondo.size.x, sfondo.size.y - _ombra_giu.position.y)


## logo CURVE (Luis 2026-12-03, nome del gioco "CURVE: One-Finger Football"; prima TIRO A GIRO): corsivo pesante
## con "VE" gialla, sotto "ONE-FINGER FOOTBALL" piccolo, giallo e spaziato
static func logo(dim: float) -> Control:
	var v := VBoxContainer.new()
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", 0)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var h := HBoxContainer.new()
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	h.add_theme_constant_override("separation", 0)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(h)
	for parte: Array in [["CUR", MenuTema.TXT], ["VE", MenuTema.GOLD]]:
		var l := MenuUi.testo(parte[0], dim * 1.15, parte[1], 900, HORIZONTAL_ALIGNMENT_CENTER)
		l.add_theme_font_override("font", MenuTema.font(900, true))
		l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.45))
		l.add_theme_constant_override("shadow_offset_y", 4)
		l.add_theme_constant_override("shadow_offset_x", 0)
		l.add_theme_constant_override("shadow_outline_size", 0)
		h.add_child(l)
	var spaziato := FontVariation.new()
	spaziato.base_font = MenuTema.font(900)
	spaziato.spacing_glyph = maxi(1, int(dim * 0.07))
	var sotto := MenuUi.testo("ONE-FINGER FOOTBALL", maxf(10.0, dim * 0.24), MenuTema.GOLD, 900, HORIZONTAL_ALIGNMENT_CENTER)
	sotto.add_theme_font_override("font", spaziato)
	sotto.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(sotto)
	return v
