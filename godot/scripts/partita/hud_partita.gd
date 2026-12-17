# Interfaccia della partita (come #hud di src/index.tpl.html e le funzioni di src/main.js): punteggio con sigle e
# colori, tempo, minimappa, suggerimenti in basso, tasto Dribbling / Scatto, tasto pausa, scritte grandi ("Gol!", "Calcio
# d'angolo"...), frecce e scritta della visuale girata nel rallenty, bordo scuro del rallenty, anteprima del calcio,
# menu di pausa / intervallo / fine partita, contatore FPS piccolo. Tutto dentro l'area sicura dell'iPhone.
# Non decide niente: scripts/partita/gioco.gd la aggiorna e ascolta i segnali dei tasti.
extends CanvasLayer

signal pausa_premuta
signal dribbling_premuto
signal riprendi
signal secondo_tempo
signal esci
signal nuova_partita
signal report_premuto             # "Report" nella pausa: ultimi 20 s della partita col motivo (registrazione.gd)
signal rosa_premuta               # "Rosa e tattica" nella pausa / nell'intervallo (cambi, formazione, stili)

const C := preload("res://sim/core.gd")
const R := preload("res://sim/records.gd")
# shader caricati con load() quando servono, non con preload in una costante: una costante tiene lo shader vivo
# finché vive lo script, cioè fino a dopo lo spegnimento della grafica ("DummyShader leaked" sul Mac della build)
const SHADER_RALLENTY_PATH := "res://shaders/rallenty.gdshader"
const Minimappa := preload("res://scripts/partita/minimappa.gd")
const Anteprima := preload("res://scripts/partita/anteprima.gd")
const CerchioTesta := preload("res://scripts/partita/cerchio_testa.gd")
const BersaglioTiro := preload("res://scripts/partita/bersaglio_tiro.gd")
const TESTO_PARA := "Para!"

const MARGINE := 10.0
const CERCHIO_RALLENTY_R := 13.0           # timer del rallenty col pallone: raggio del cerchietto (punti logici),
const CERCHIO_RALLENTY_SP := 3.5           # spessore dell'arco
const CERCHIO_RALLENTY_COL := Color(1, 1, 1, 0.9)  # bianco: diverso dal giallo del colpo di testa
const TASTO_DAL_FONDO := 16.0     # punti tra il tasto Dribbling/Scatto e il fondo dell'area sicura
const GIALLO := Color("#ffe14a")
const ROSSO := Color("#ff6b6b")
const FONDO := Color(0.039, 0.063, 0.125, 0.85)
const BORDO := Color(1, 1, 1, 0.13)
const FPS_OGNI := 0.5             # secondi tra un aggiornamento del contatore e l'altro
const BIG_TOP := 0.27             # la scritta grande sta a questa frazione dell'altezza (come #big del web)
# nome del giochetto del dribbling (Luis 2026-11-26: la scritta grande copriva il portatore proprio nel momento chiave):
# più in alto (tra la cronaca e i giocatori, sotto il tabellone), più piccola e più breve
const NOTA_TOP := 0.195
const NOTA_DIM := 28
const BIG_DIM := 46
const NOTA_MS := 1500             # nome del giochetto: prima 700 ms, compariva già mentre spariva (Luis 2026-12-01)
const NOTA_CONTORNO := 9          # contorno scuro più spesso della nota: si legge anche sull'erba chiara
const BIG_CONTORNO := 10
const BIG_MARGINE := 14.0         # punti liberi ai lati della scritta grande (Luis 2026-12-01: "scritte a metà, fuori schermo")
const BIG_DIM_MIN := 18           # sotto questo carattere la scritta va a capo invece di rimpicciolirsi ancora
const FADE_DA := 0.85             # nero del taglio di scena (ripartenza lontana), poi sparisce in FADE_S
const FADE_S := 0.35
const RALLENTY_K := 10.0          # 1/s: il bordo del rallenty si accende e si spegne in ~0,15 s
const TESTO_CAM := "‹ › Trascina il campo per girare la visuale"
const FONT_GRASSETTO := 0.7      # quanto si ingrossa il carattere per titoli, punteggio e tasti
const CARTELLINO := Vector2(34, 48)      # cartellino sopra la scritta grande (punti logici)
const CARTELLINO_SU := 60.0              # ... quanto sta sopra la scritta
const CARTELLINO_GIRO := -0.14           # ... un po' inclinato, come alzato dall'arbitro (radianti)
const CARTELLINO_GIALLO := Color("#ffd400")
const CARTELLINO_ROSSO := Color("#e8202a")
# stile (2026-11-24, grafica più curata): pannelli con un filo di luce in alto e ombra sotto, punteggio nel suo
# riquadro, scritte grandi con l'ombra, lampo dorato e scritta che "salta" sul gol
const OMBRA_PANNELLO := Color(0, 0, 0, 0.32)
const LUCE_PANNELLO := Color(1, 1, 1, 0.22)        # bordo in alto dei pannelli scuri
const FONDO_PUNTI := Color(1, 1, 1, 0.1)           # riquadro del punteggio
const BORDO_TASTO := Color("#141414")              # bordo del tasto Dribbling/Scatto: si legge anche sull'erba chiara
const LAMPO_GOL := Color(1.0, 0.86, 0.3, 0.38)     # lampo sullo schermo al nostro gol (sparisce in LAMPO_S)
const LAMPO_S := 0.45
const BIG_SOTTO_DIM := 26                          # carattere della seconda riga della scritta grande
const BIG_SOTTO_MARGINE := 16.0
const PUNTI_SALTO := 1.45                          # il punteggio cambiato si ingrandisce così e torna giù
const TESTO_ANNULLA := "✕ Annulla"           # striscia in basso: alzando il dito lì la linea si annulla (gesti.gd)
const ANNULLA_ALTO := 44.0                     # = gesti.gd ANNULLA_PX
const TESTO_CAMBIO := "Cambio pronto"         # cambi in attesa che la palla esca (gioco.gd, cambi_partita.gd)
const CAMBIO_SOTTO := 92.0                         # ... scritta piccola sotto il tasto della pausa e la scritta della visuale

var vista = null                  # per l'anteprima del calcio e per niente altro (world_to_screen)
var gesti = null

var _font_forte: FontVariation
var _sicura := Rect2()
var _rallenty: ColorRect
var _rallenty_mat: ShaderMaterial
var _rallenty_on := false
var _anteprima: Control
var _cerchio: Control             # cerchio del colpo di testa controllato (cerchio_testa.gd)
var _cerchio_para: Control        # lo stesso cerchio per il fermatempo della parata, con la scritta "Para!"
var _bersaglio: Control           # bersaglio del tiro sulla porta e scia del volo (bersaglio_tiro.gd)
var _cerchio_rallenty: Control    # timer del rallenty col pallone: cerchietto bianco sopra il portatore (timer_rallenty.gd)
var _segnapunti: PanelContainer
var _k0: ColorRect
var _k1: ColorRect
var _tn0: Label
var _tn1: Label
var _sc: Label
var _pausa: Button
var _orologio: PanelContainer
var _orologio_l: Label
var _fps: Label
var _mappa: Control
var _big: Label
var _big_sotto: Label             # seconda riga della scritta grande, più piccola (chi ha segnato, chi è ammonito...)
var _big_fino := 0
var _big_alta := false            # la scritta di adesso è una nota (piccola, in alto)
var _big_tween: Tween = null
var _cartellino: Panel            # cartellino giallo o rosso sopra la scritta grande (figlio di _big: sparisce con lei)
var _suggerimento: PanelContainer
var _suggerimento_l: Label
var _dribbling: Button
var _annulla: PanelContainer       # striscia rossa "✕ Annulla" in basso mentre il dito che disegna è lì (gesti.gd ANNULLA_PX)
var _cambio_pronto: PanelContainer   # "Cambio pronto": sostituzioni decise in pausa che aspettano la palla fuori
var _cam_tip: PanelContainer
var _frecce: Array[Label] = []
var _fade: ColorRect
var _overlay: ColorRect
var _overlay_box: VBoxContainer
var _fps_t := 0.0
var _lampo: ColorRect
var _lampo_tw: Tween = null
var _salto_tw: Tween = null
var _punti_prima := ""
var _peggiore_ms := 0.0
var _hint_testo := "-"
var _hint_caldo := false


func _ready() -> void:
	layer = 5
	# carattere di Godot ingrossato: uguale su PC e iPhone (un carattere di sistema cambierebbe misure e simboli)
	_font_forte = FontVariation.new()
	_font_forte.base_font = ThemeDB.fallback_font
	_font_forte.variation_embolden = FONT_GRASSETTO
	_crea_rallenty()
	_anteprima = Anteprima.new()
	_anteprima.hud = self
	_anteprima.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_anteprima)
	_cerchio = CerchioTesta.new()
	_cerchio.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_cerchio)
	_bersaglio = BersaglioTiro.new()
	_bersaglio.hud = self
	_bersaglio.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_bersaglio)
	_cerchio_para = CerchioTesta.new()
	_cerchio_para.testo = TESTO_PARA
	_cerchio_para.colore = CerchioTesta.COLORE_PARA
	_cerchio_para.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_cerchio_para)
	_cerchio_rallenty = CerchioTesta.new()
	_cerchio_rallenty.raggio = CERCHIO_RALLENTY_R
	_cerchio_rallenty.spessore = CERCHIO_RALLENTY_SP
	_cerchio_rallenty.colore = CERCHIO_RALLENTY_COL
	_cerchio_rallenty.testo = ""
	_cerchio_rallenty.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_cerchio_rallenty)
	_crea_segnapunti()
	_crea_angoli()
	_crea_centro()
	_crea_basso()
	_crea_overlay()
	get_viewport().size_changed.connect(_disponi)
	_disponi()


func _process(delta: float) -> void:
	_fps_t += delta
	_peggiore_ms = maxf(_peggiore_ms, delta * 1000.0)
	if _fps_t >= FPS_OGNI:
		_fps.text = Lingua.t("FPS %d · %.1f ms") % [Engine.get_frames_per_second(), _peggiore_ms]
		_fps_t = 0.0
		_peggiore_ms = 0.0
	var f: float = _rallenty_mat.get_shader_parameter("forza")
	f += ((1.0 if _rallenty_on else 0.0) - f) * minf(1.0, delta * RALLENTY_K)
	_rallenty_mat.set_shader_parameter("forza", f)
	if _big_fino > 0 and Time.get_ticks_msec() > _big_fino:
		_big_fino = 0
		_nuovo_tween_big().tween_property(_big, "modulate:a", 0.0, 0.18)


# ---------------------------------------------------------------- costruzione
func _stile(fondo: Color, raggio: int, bordo: Color = BORDO) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = fondo
	s.set_corner_radius_all(raggio)
	s.border_color = bordo
	s.set_border_width_all(1 if bordo.a > 0.0 else 0)
	s.content_margin_left = 12
	s.content_margin_right = 12
	s.content_margin_top = 6
	s.content_margin_bottom = 6
	if fondo.a > 0.5 and fondo.get_luminance() < 0.2:   # pannelli scuri: ombra sotto e filo di luce in alto
		s.shadow_color = OMBRA_PANNELLO
		s.shadow_size = 5
		s.shadow_offset = Vector2(0, 2)
		s.border_color = LUCE_PANNELLO
		s.border_width_top = 1
		s.border_width_left = 0
		s.border_width_right = 0
		s.border_width_bottom = 0
		s.anti_aliasing = true
	return s


func _etichetta(dim: int, colore: Color = Color.WHITE, forte: bool = true) -> Label:
	var l := Label.new()
	l.add_theme_font_size_override("font_size", dim)
	l.add_theme_color_override("font_color", colore)
	if forte:
		l.add_theme_font_override("font", _font_forte)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


func _ombra(l: Label, spessore: int = 6) -> void:
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.7))
	l.add_theme_constant_override("outline_size", spessore)


func _crea_rallenty() -> void:
	_rallenty = ColorRect.new()
	_rallenty.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rallenty.set_anchors_preset(Control.PRESET_FULL_RECT)
	_rallenty_mat = ShaderMaterial.new()
	_rallenty_mat.shader = load(SHADER_RALLENTY_PATH)
	_rallenty_mat.set_shader_parameter("forza", 0.0)
	_rallenty.material = _rallenty_mat
	add_child(_rallenty)


func _crea_segnapunti() -> void:
	_segnapunti = PanelContainer.new()
	_segnapunti.add_theme_stylebox_override("panel", _stile(FONDO, 12))
	_segnapunti.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var riga := HBoxContainer.new()
	riga.add_theme_constant_override("separation", 10)
	riga.alignment = BoxContainer.ALIGNMENT_CENTER
	riga.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_k0 = _colore_kit()
	_tn0 = _etichetta(15)
	_sc = _etichetta(21, GIALLO)
	_sc.custom_minimum_size.x = 54
	_sc.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_sc.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.45))
	_sc.add_theme_constant_override("shadow_offset_y", 2)
	var riquadro := PanelContainer.new()
	var sr := StyleBoxFlat.new()
	sr.bg_color = FONDO_PUNTI
	sr.set_corner_radius_all(8)
	sr.content_margin_left = 6
	sr.content_margin_right = 6
	riquadro.add_theme_stylebox_override("panel", sr)
	riquadro.mouse_filter = Control.MOUSE_FILTER_IGNORE
	riquadro.add_child(_sc)
	_sc.resized.connect(func() -> void: _sc.pivot_offset = _sc.size / 2.0)
	_tn1 = _etichetta(15)
	_k1 = _colore_kit()
	for n: Control in [_k0, _tn0, riquadro, _tn1, _k1]:
		riga.add_child(n)
	_segnapunti.add_child(riga)
	add_child(_segnapunti)


func _colore_kit() -> ColorRect:
	var k := ColorRect.new()
	k.custom_minimum_size = Vector2(6, 18)   # striscia sottile col colore della maglia
	k.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	k.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return k


func _crea_angoli() -> void:
	_pausa = Button.new()
	_pausa.text = "II"
	_pausa.focus_mode = Control.FOCUS_NONE
	_pausa.custom_minimum_size = Vector2(42, 42)
	_pausa.add_theme_font_override("font", _font_forte)
	_pausa.add_theme_font_size_override("font_size", 15)
	for st in ["normal", "hover", "pressed", "focus"]:
		_pausa.add_theme_stylebox_override(st, _stile(Color(0.039, 0.063, 0.125, 0.8), 12, Color(1, 1, 1, 0.19)))
	_pausa.pressed.connect(func() -> void: pausa_premuta.emit())
	add_child(_pausa)
	_fps = _etichetta(10, Color(0.85, 1.0, 0.85, 0.85), false)
	_ombra(_fps, 3)
	_fps.visible = false # Luis 2026-11-23: non serve più (resta il conteggio per le prove)
	add_child(_fps)
	_orologio = PanelContainer.new()
	var so := _stile(FONDO, 10)
	so.content_margin_left = 9
	so.content_margin_right = 9
	_orologio.add_theme_stylebox_override("panel", so)
	_orologio.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_orologio_l = _etichetta(14)
	_orologio_l.custom_minimum_size.x = 30
	_orologio_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_orologio.add_child(_orologio_l)
	add_child(_orologio)
	_mappa = Minimappa.new()
	_mappa.size = Vector2(78, 118)
	add_child(_mappa)
	_cambio_pronto = _pillola()
	var lc: Label = _cambio_pronto.get_child(0)
	lc.text = TESTO_CAMBIO
	lc.add_theme_font_size_override("font_size", 11)
	lc.add_theme_color_override("font_color", GIALLO)
	_cambio_pronto.visible = false
	add_child(_cambio_pronto)
	_annulla = PanelContainer.new()
	_annulla.add_theme_stylebox_override("panel", _stile(Color(0.78, 0.12, 0.14, 0.82), 0))
	_annulla.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_annulla.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_annulla.offset_top = -ANNULLA_ALTO
	var la := _etichetta(15)
	la.text = TESTO_ANNULLA
	la.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	la.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_annulla.add_child(la)
	_annulla.visible = false
	add_child(_annulla)


func _crea_centro() -> void:
	_big = _etichetta(BIG_DIM)
	_big.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_big.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.55))
	_big.add_theme_constant_override("outline_size", BIG_CONTORNO)
	_big.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.4))
	_big.add_theme_constant_override("shadow_offset_x", 0)
	_big.add_theme_constant_override("shadow_offset_y", 4)
	_big.modulate.a = 0.0
	add_child(_big)
	_big_sotto = _etichetta(BIG_SOTTO_DIM)
	_big_sotto.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_big_sotto.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART   # testi lunghi (fine allenamento) vanno a capo
	_big_sotto.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.6))
	_big_sotto.add_theme_constant_override("outline_size", 7)
	_big.add_child(_big_sotto)
	_cartellino = Panel.new()
	_cartellino.size = CARTELLINO
	_cartellino.pivot_offset = CARTELLINO / 2.0
	_cartellino.rotation = CARTELLINO_GIRO
	_cartellino.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cartellino.visible = false
	_big.add_child(_cartellino)
	_cam_tip = _pillola()
	_cam_tip.get_child(0).text = TESTO_CAM
	_cam_tip.visible = false
	add_child(_cam_tip)
	for k in ["‹", "›"]:
		var f := _etichetta(30, Color(1, 1, 1, 0.38), false)
		f.text = k
		_ombra(f, 4)
		f.visible = false
		add_child(f)
		_frecce.append(f)


func _pillola() -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", _stile(Color(0.039, 0.063, 0.125, 0.77), 999))
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var l := _etichetta(13)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	p.add_child(l)
	return p


func _crea_basso() -> void:
	_suggerimento = _pillola()
	_suggerimento_l = _suggerimento.get_child(0)
	_suggerimento.visible = false
	add_child(_suggerimento)
	_dribbling = Button.new()
	_dribbling.text = "Dribbling" # nel duello; "Scatto" nella fuga (mostra_dribbling)
	_dribbling.focus_mode = Control.FOCUS_NONE
	_dribbling.custom_minimum_size = Vector2(170, 58)
	_dribbling.add_theme_font_override("font", _font_forte)
	_dribbling.add_theme_font_size_override("font_size", 19)
	for st in ["normal", "hover", "pressed", "focus"]:
		var s := _stile(GIALLO if st != "pressed" else GIALLO.darkened(0.15), 999, BORDO_TASTO)
		s.set_border_width_all(2)
		s.shadow_color = Color("#b39400")
		s.shadow_offset = Vector2(0, 0 if st == "pressed" else 6)
		s.shadow_size = 1
		_dribbling.add_theme_stylebox_override(st, s)
	for c in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		_dribbling.add_theme_color_override(c, Color("#141414"))
	_dribbling.visible = false
	_dribbling.pressed.connect(func() -> void: dribbling_premuto.emit())
	add_child(_dribbling)
	_fade = ColorRect.new()
	_fade.color = Color(0, 0, 0, 0)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_fade)
	_lampo = ColorRect.new()
	_lampo.color = LAMPO_GOL
	_lampo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_lampo.set_anchors_preset(Control.PRESET_FULL_RECT)
	_lampo.visible = false
	add_child(_lampo)


func _crea_overlay() -> void:
	_overlay = ColorRect.new()
	_overlay.color = Color(0.027, 0.043, 0.078, 0.9)
	_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	_overlay.visible = false
	_overlay_box = VBoxContainer.new()
	_overlay_box.add_theme_constant_override("separation", 12)
	_overlay.add_child(_overlay_box)
	add_child(_overlay)


# area sicura in punti logici (tacca / Dynamic Island in alto, barra home in basso), come scripts/hud.gd
func _area_sicura() -> Rect2:
	var vista_px := get_viewport().get_visible_rect().size
	var sicura := Rect2(Vector2.ZERO, vista_px)
	if OS.has_feature("mobile"):
		var schermo := Vector2(DisplayServer.screen_get_size())
		var s := DisplayServer.get_display_safe_area()
		if schermo.x > 0 and schermo.y > 0:
			var k := vista_px / schermo
			sicura = Rect2(Vector2(s.position) * k, Vector2(s.size) * k)
	return sicura


func _disponi() -> void:
	var tutto := get_viewport().get_visible_rect().size
	_sicura = _area_sicura()
	var s := _sicura
	_rallenty_mat.set_shader_parameter("dim", tutto)
	var top := s.position.y + 8.0
	_pausa.position = Vector2(s.position.x + MARGINE, top)
	_cambio_pronto.reset_size()
	_cambio_pronto.position = Vector2(s.position.x + MARGINE, top + CAMBIO_SOTTO)
	_segnapunti.reset_size()
	_segnapunti.position = Vector2(s.position.x + (s.size.x - _segnapunti.size.x) / 2.0, top)
	_orologio.reset_size()
	_orologio.position = Vector2(s.end.x - MARGINE - _orologio.size.x, top + 4.0)
	_mappa.position = Vector2(s.end.x - MARGINE - _mappa.size.x, top + 46.0)
	_fps.position = Vector2(s.end.x - MARGINE - _mappa.size.x, top + 46.0 + _mappa.size.y + 3.0)
	_big.size = Vector2(tutto.x, 0)
	_big.position = Vector2(0, tutto.y * big_top(_big_alta))
	_big.pivot_offset = Vector2(tutto.x / 2.0, 30.0)
	_big_sotto.size = Vector2(tutto.x - 2.0 * BIG_SOTTO_MARGINE, 0)
	_cartellino.position = Vector2((tutto.x - CARTELLINO.x) / 2.0, -CARTELLINO_SU)
	_adatta_pillola(_cam_tip, s.size.x - 12.0 - 96.0)
	_cam_tip.position = Vector2(s.position.x + 12.0 + (s.size.x - 108.0 - _cam_tip.size.x) / 2.0, top + 52.0)
	_frecce[0].position = Vector2(s.position.x + 6.0, tutto.y * 0.46)
	_frecce[1].position = Vector2(s.end.x - 6.0 - _frecce[1].get_combined_minimum_size().x, tutto.y * 0.46)
	_metti_suggerimento()
	_overlay_box.position = Vector2(s.position.x + 18.0, s.position.y + 26.0)
	_overlay_box.size = Vector2(s.size.x - 36.0, s.size.y - 50.0)


func _metti_suggerimento() -> void:
	var s := _sicura
	_adatta_pillola(_suggerimento, s.size.x - 24.0)
	_suggerimento.position = Vector2(s.position.x + (s.size.x - _suggerimento.size.x) / 2.0, s.end.y - 14.0 - _suggerimento.size.y)
	# tasto Dribbling / Scatto in fondo all'area sicura (nel web stava 62 punti più su e copriva i piedi del
	# portatore e il pallone da cui si disegna), ma sempre sopra il suggerimento (che può andare a capo)
	_dribbling.reset_size()
	var fondo := s.end.y - TASTO_DAL_FONDO
	if _suggerimento.visible:
		fondo = minf(fondo, _suggerimento.position.y - 10.0)
	_dribbling.position = Vector2(s.position.x + (s.size.x - _dribbling.size.x) / 2.0, fondo - _dribbling.size.y)


# una pillola larga quanto il suo testo, al massimo `largo` punti: oltre, il testo va a capo tra le parole
# (a mano: le Label con autowrap dentro un contenitore calcolano l'altezza prima di sapere la larghezza)
func _adatta_pillola(p: PanelContainer, largo: float) -> void:
	var l: Label = p.get_child(0)
	if not l.has_meta("testo"):
		l.set_meta("testo", l.text)
	var font := l.get_theme_font("font")
	var dim := l.get_theme_font_size("font_size")
	var spazio := largo - 24.0 # meno i margini della pillola
	l.autowrap_mode = TextServer.AUTOWRAP_OFF
	l.text = _a_capo(String(l.get_meta("testo")), font, dim, spazio)
	l.custom_minimum_size = Vector2.ZERO
	p.size = Vector2.ZERO
	p.reset_size()


static func _a_capo(testo: String, font: Font, dim: int, spazio: float) -> String:
	var righe := PackedStringArray()
	var riga := ""
	for parola in testo.split(" ", false):
		var prova := parola if riga == "" else riga + " " + parola
		if riga != "" and font.get_string_size(prova, HORIZONTAL_ALIGNMENT_LEFT, -1, dim).x > spazio:
			righe.append(riga)
			riga = parola
		else:
			riga = prova
	if riga != "":
		righe.append(riga)
	return "\n".join(righe)


# ---------------------------------------------------------------- aggiornamenti dal gioco
## sigle e colori delle due squadre (una volta a inizio partita)
func imposta_squadre(sigla0: String, colore0: Color, sigla1: String, colore1: Color) -> void:
	_tn0.text = sigla0
	_tn1.text = sigla1
	_k0.color = colore0
	_k1.color = colore1
	_disponi()


## punteggio, minuto e minimappa (ogni 100 ms)
func aggiorna(m, me: int) -> void:
	var punti := "%d – %d" % [m.score[0], m.score[1]]
	if punti != _sc.text:
		if _punti_prima != "":
			_salta_punteggio()
		_punti_prima = punti
	_sc.text = punti
	_orologio_l.text = "%d'" % m.minute()
	_mappa.m = m
	_mappa.me = me
	_mappa.queue_redraw()


## scritta discreta "Cambio pronto" sotto la pausa (cambi in attesa che la palla esca)
func mostra_cambio_pronto(si: bool) -> void:
	_cambio_pronto.visible = si


## striscia "✕ Annulla" in basso (gesti.annulla): alzando il dito lì la linea non parte
func mostra_annulla(si: bool) -> void:
	if _annulla != null:
		_annulla.visible = si


func annulla_visibile() -> bool:
	return _annulla != null and _annulla.visible


func cambio_pronto_visibile() -> bool:
	return _cambio_pronto.visible


## testo in basso; caldo = giallo e grande (parata, rigore)
func suggerimento(testo: String, caldo: bool) -> void:
	if testo == _hint_testo and caldo == _hint_caldo:
		return
	_hint_testo = testo
	_hint_caldo = caldo
	_suggerimento.visible = testo != ""
	_suggerimento_l.text = testo
	_suggerimento_l.set_meta("testo", testo)
	_suggerimento.add_theme_stylebox_override("panel", _stile(GIALLO if caldo else Color(0.039, 0.063, 0.125, 0.77), 999, GIALLO if caldo else BORDO))
	_suggerimento_l.add_theme_color_override("font_color", Color("#141414") if caldo else Color.WHITE)
	_suggerimento_l.add_theme_font_size_override("font_size", 16 if caldo else 13)
	_metti_suggerimento()


## tasto in basso: visibile nel duello ("Dribbling") e nella fuga (scatto = true: "Scatto")
func mostra_dribbling(si: bool, scatto: bool = false) -> void:
	_dribbling.visible = si
	var testo := "Scatto" if scatto else "Dribbling"
	if _dribbling.text != testo:
		_dribbling.text = testo
		_dribbling.reset_size()


## cerchio del colpo di testa intorno al punto `c` dello schermo, pieno per la frazione `f`; f < 0 = nascosto
## testo = scritta sopra il cerchio ("" = quella di sempre, "Di testa!")
func cerchio_testa(c: Vector2, f: float, testo: String = "") -> void:
	if f < 0.0:
		_cerchio.nascondi()
	else:
		_cerchio.testo = testo if testo != "" else CerchioTesta.TESTO
		_cerchio.mostra(c, f)


func cerchio_testa_visibile() -> bool:
	return _cerchio.visible


## cerchio "Para!" del fermatempo della parata intorno al punto `c` dello schermo; f < 0 = nascosto
func cerchio_parata(c: Vector2, f: float) -> void:
	if f < 0.0:
		_cerchio_para.nascondi()
	else:
		_cerchio_para.mostra(c, f)


func cerchio_parata_visibile() -> bool:
	return _cerchio_para.visible


## bersaglio del tiro sulla porta: dati {x, h, rx, rh, gy, volo} (parata_regia.gd); vuoto = nascosto
func bersaglio_tiro(dati: Dictionary) -> void:
	_bersaglio.imposta(dati)


func bersaglio_visibile() -> bool:
	return _bersaglio.visible


## timer del rallenty col pallone: cerchietto sopra il portatore (punto `c` dello schermo), pieno per la frazione `f`;
## f < 0 = nascosto
func cerchio_rallenty(c: Vector2, f: float) -> void:
	if f < 0.0:
		_cerchio_rallenty.nascondi()
	else:
		_cerchio_rallenty.mostra(c, f)


func cerchio_rallenty_visibile() -> bool:
	return _cerchio_rallenty.visible


func rallenty(si: bool) -> void:
	_rallenty_on = si


## visuale girata col dito: "" = niente, "tip" = scritta + frecce, "arr" = solo frecce
func aiuto_visuale(chiave: String) -> void:
	_cam_tip.visible = chiave == "tip"
	for f in _frecce:
		f.visible = chiave != ""


## a che frazione dell'altezza sta la scritta: quella grande al centro, la nota (nome del giochetto) più su
static func big_top(alta: bool) -> float:
	return NOTA_TOP if alta else BIG_TOP


## scritta piccola in alto che dura poco (nome del giochetto del dribbling): non copre i giocatori né il tabellone
func nota(testo: String, classe: String = "", ms: int = NOTA_MS) -> void:
	big(testo, classe, ms, "", true)


## carattere della scritta grande perché `testo` (anche su più righe) stia in `largo` punti: `dim` se ci sta, sennò
## più piccolo fino a `minimo` (Luis 2026-12-01: "Dribbling fallito" a 46 punti sbordava a destra)
static func dim_che_entra(font: Font, testo: String, dim: int, largo: float, minimo: int = BIG_DIM_MIN, bordo: float = 0.0) -> int:
	var d := dim
	while d > minimo and larghezza_testo(font, testo, d) + bordo > largo:
		d -= 1
	return d


static func larghezza_testo(font: Font, testo: String, dim: int) -> float:
	var w := 0.0
	for riga in testo.split("\n"):
		w = maxf(w, font.get_string_size(riga, HORIZONTAL_ALIGNMENT_LEFT, -1, dim).x)
	return w


## larghezza utile per la scritta grande: area sicura meno i margini
func largo_big() -> float:
	var s := _sicura if _sicura.size.x > 0.0 else get_viewport().get_visible_rect()
	return s.size.x - 2.0 * BIG_MARGINE


## scritta grande al centro (big() del web); classe "g" = gialla, "b" = rossa; alta = piccola e più su (nota())
func big(testo: String, classe: String = "", ms: int = 1400, piccolo: String = "", alta: bool = false) -> void:
	_big_alta = alta
	testo = Lingua.t(testo)   # tradotto prima di misurarlo (la Label lo tradurrebbe solo dopo)
	var tutto := get_viewport().get_visible_rect().size
	var largo := largo_big()
	var font := _big.get_theme_font("font")
	_big.add_theme_constant_override("outline_size", NOTA_CONTORNO if alta else BIG_CONTORNO)
	_big.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8 if alta else 0.55))
	var bordo := float(NOTA_CONTORNO if alta else BIG_CONTORNO)
	var dim := dim_che_entra(font, testo, NOTA_DIM if alta else BIG_DIM, largo, BIG_DIM_MIN, bordo)
	if larghezza_testo(font, testo, dim) + bordo > largo: # anche al minimo non entra: a capo tra le parole
		testo = _a_capo(testo, font, dim, largo - bordo)
	_big.add_theme_font_size_override("font_size", dim)
	_big.text = testo
	# la Label si allarga da sola col testo lungo e non torna più stretta: si rimette larga quanto lo schermo, centrata
	_big.size = Vector2(tutto.x, 0)
	_big.position = Vector2(0, tutto.y * big_top(alta))
	var colore := GIALLO if classe == "g" else (ROSSO if classe == "b" else Color.WHITE)
	_big.add_theme_color_override("font_color", colore)
	_big_sotto.text = piccolo
	_big_sotto.add_theme_color_override("font_color", colore.lerp(Color.WHITE, 0.35))
	_big_sotto.position = Vector2(BIG_SOTTO_MARGINE, _big.get_combined_minimum_size().y - 6.0)
	_big_fino = Time.get_ticks_msec() + ms
	_cartellino.visible = false
	_big.modulate.a = 0.0
	_big.scale = Vector2(0.8, 0.8)
	var tw := _nuovo_tween_big().set_parallel()
	tw.tween_property(_big, "modulate:a", 1.0, 0.18)
	if testo == "GOL!":
		# il nostro gol: la scritta arriva grande e rimbalza, lampo dorato sullo schermo
		_big.scale = Vector2(1.9, 1.9)
		tw.tween_property(_big, "scale", Vector2.ONE, 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		_lampeggia()
	else:
		tw.tween_property(_big, "scale", Vector2.ONE, 0.18)


func _lampeggia() -> void:
	if _lampo_tw != null and _lampo_tw.is_valid():
		_lampo_tw.kill()
	_lampo.visible = true
	_lampo.modulate.a = 1.0
	var tw := create_tween()
	_lampo_tw = tw
	tw.tween_property(_lampo, "modulate:a", 0.0, LAMPO_S).set_ease(Tween.EASE_OUT)
	tw.tween_callback(func() -> void: _lampo.visible = false)


# il punteggio appena cambiato si ingrandisce e torna giù
func _salta_punteggio() -> void:
	if _salto_tw != null and _salto_tw.is_valid():
		_salto_tw.kill()
	_sc.scale = Vector2(PUNTI_SALTO, PUNTI_SALTO)
	var tw := create_tween()
	_salto_tw = tw
	tw.tween_property(_sc, "scale", Vector2.ONE, 0.5).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)


# un solo tween alla volta sulla scritta grande: una scritta nuova durante la dissolvenza della vecchia resterebbe invisibile
func _nuovo_tween_big() -> Tween:
	if _big_tween != null and _big_tween.is_valid():
		_big_tween.kill()
	_big_tween = create_tween()
	return _big_tween


## cartellino ("yellow" o "red") sopra la scritta grande appena mostrata con big(); sparisce con lei
func mostra_cartellino(colore: String) -> void:
	var s := _stile(CARTELLINO_ROSSO if colore == "red" else CARTELLINO_GIALLO, 4, Color(0, 0, 0, 0.55))
	s.set_border_width_all(2)
	s.shadow_color = Color(0, 0, 0, 0.45)
	s.shadow_size = 6
	_cartellino.add_theme_stylebox_override("panel", s)
	_cartellino.visible = true


## colore del cartellino mostrato ("" se nessuno), per le prove
func cartellino_mostrato() -> String:
	if not _cartellino.visible or _big_fino <= 0:
		return ""
	var s := _cartellino.get_theme_stylebox("panel") as StyleBoxFlat
	return "red" if s != null and s.bg_color == CARTELLINO_ROSSO else "yellow"


func testo_big() -> String:
	if _big_fino <= 0:
		return ""
	return _big.text + ("\n" + _big_sotto.text if _big_sotto.text != "" else "")


## taglio di scena (ripartenza lontana): nero che sparisce
func fade() -> void:
	_fade.color.a = FADE_DA
	var tw := create_tween()
	tw.tween_property(_fade, "color:a", 0.0, FADE_S)


func aggiorna_anteprima() -> void:
	_anteprima.queue_redraw()


## il punto dello schermo cade su un tasto o su un menu aperto? (allora non è un gesto sul campo)
func tocca_hud(p: Vector2) -> bool:
	if _overlay.visible:
		return true
	for b: Control in [_pausa, _dribbling]:
		if b.visible and b.get_global_rect().grow(6.0).has_point(p):
			return true
	return false


func overlay_aperto() -> bool:
	return _overlay.visible


# ---------------------------------------------------------------- menu (pausa, intervallo, fine)
func _svuota_overlay() -> void:
	for n in _overlay_box.get_children():
		_overlay_box.remove_child(n)
		n.queue_free()
	_overlay.visible = true


func _titolo(testo: String, dim: int = 30, colore: Color = Color.WHITE) -> Label:
	var l := _etichetta(dim, colore)
	l.text = testo
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_overlay_box.add_child(l)
	return l


func _tasto(testo: String, grande: bool, azione: Callable) -> Button:
	var b := Button.new()
	b.text = testo
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(0, 60 if grande else 52)
	b.add_theme_font_override("font", _font_forte)
	b.add_theme_font_size_override("font_size", 18 if grande else 16)
	var fondo := Color("#ffd93d") if grande else Color(1, 1, 1, 0.04)
	for st in ["normal", "hover", "pressed", "focus"]:
		b.add_theme_stylebox_override(st, _stile(fondo.darkened(0.12) if st == "pressed" else fondo, 16, Color(0, 0, 0, 0) if grande else Color(1, 1, 1, 0.2)))
	var testo_c := Color("#15130a") if grande else Color("#cbd7ee")
	for c in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		b.add_theme_color_override(c, testo_c)
	if azione.is_valid():
		b.pressed.connect(azione)
	_overlay_box.add_child(b)
	return b


func _spazio(h: float) -> void:
	var s := Control.new()
	s.custom_minimum_size.y = h
	s.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_overlay_box.add_child(s)


func _nota(testo: String) -> void:
	var l := _etichetta(14, Color("#a9b8d6"), false)
	l.text = testo
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_overlay_box.add_child(l)


func nascondi_overlay() -> void:
	_overlay.visible = false


## menu di pausa: riprendi, (rosa e tattica), esci (con conferma: "Tocca di nuovo per confermare", come nel web).
## con_rosa = partita della carriera: c'è il tasto "Rosa e tattica" (rosa_premuta)
## report = quanti report già salvati in questa partita (-1 = niente tasto Report: partita non registrata)
func mostra_pausa(testo_esci: String, con_rosa := false, report := -1) -> void:
	_svuota_overlay()
	_spazio(_sicura.size.y * 0.06)
	_titolo("Pausa")
	_spazio(8)
	_tasto("Riprendi", true, func() -> void: riprendi.emit())
	if con_rosa:
		_tasto("Rosa e tattica", false, func() -> void: rosa_premuta.emit())
	if report >= 0:
		var br := _tasto("Report", false, func() -> void: report_premuto.emit())
		br.name = "TastoReport"
		if report > 0:
			_nota(Lingua.t("Report salvati: %d") % report)
	var b_esci := _tasto(testo_esci, false, Callable())
	b_esci.pressed.connect(func() -> void:
		if b_esci.get_meta("ok", false):
			esci.emit()
		else:
			b_esci.set_meta("ok", true)
			b_esci.text = "Tocca di nuovo per confermare")
	_spazio(10)
	_nota("Attacco: il portatore corre da solo; ogni linea dal pallone è un calcio: in porta = tiro, altrimenti passaggio. Dritta = rasoterra, curva = alta a effetto.\nDifesa: disegna linee dai tuoi giocatori, oppure tieni premuto per muovere il difensore.\nPortiere: tira una linea dal portiere al punto della porta.")


func mostra_intervallo(gol0: int, gol1: int, con_rosa := false) -> void:
	_svuota_overlay()
	_spazio(_sicura.size.y * 0.06)
	_titolo("Intervallo")
	_titolo("%d – %d" % [gol0, gol1], 40, GIALLO)
	_spazio(8)
	_tasto("Secondo tempo", true, func() -> void: secondo_tempo.emit())
	if con_rosa:
		_tasto("Rosa e tattica", false, func() -> void: rosa_premuta.emit())


## schermata di fine partita: d = {titolo, sigle, colori, gol, marcatori: [[squadra, testo]], statistiche: [[nome, a, b]],
## tasto (facoltativo: testo del tasto in fondo, predefinito "Nuova partita")}
func mostra_fine(d: Dictionary) -> void:
	_svuota_overlay()
	_spazio(_sicura.size.y * 0.03)
	_titolo(d.titolo, 16, Color("#a9b8d6"))
	_titolo("Fine partita", 30)
	_overlay_box.add_child(_riga_risultato(d))
	var esito: String = d.esito
	_titolo(esito, 20, GIALLO if esito == "Vittoria!" else (ROSSO if esito == "Sconfitta" else Color.WHITE))
	for mk: Array in d.marcatori:
		var l := _etichetta(14, Color.WHITE, false)
		l.text = mk[1]
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT if mk[0] == 0 else HORIZONTAL_ALIGNMENT_RIGHT
		_overlay_box.add_child(l)
	_spazio(6)
	var griglia := GridContainer.new()
	griglia.columns = 3
	griglia.add_theme_constant_override("h_separation", 12)
	griglia.add_theme_constant_override("v_separation", 4)
	for st: Array in d.statistiche:
		for k in 3:
			var l := _etichetta(14, Color("#cbd7ee") if k == 1 else Color.WHITE, k != 1)
			l.text = str(st[[1, 0, 2][k]])
			l.horizontal_alignment = [HORIZONTAL_ALIGNMENT_RIGHT, HORIZONTAL_ALIGNMENT_CENTER, HORIZONTAL_ALIGNMENT_LEFT][k]
			l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			griglia.add_child(l)
	_overlay_box.add_child(griglia)
	_spazio(10)
	_tasto(String(d.get("tasto", "Nuova partita")), true, func() -> void: nuova_partita.emit())


func _riga_risultato(d: Dictionary) -> HBoxContainer:
	var riga := HBoxContainer.new()
	riga.alignment = BoxContainer.ALIGNMENT_CENTER
	riga.add_theme_constant_override("separation", 12)
	for k in 3:
		if k == 1:
			var l := _etichetta(44, GIALLO)
			l.text = "%d – %d" % [d.gol[0], d.gol[1]]
			riga.add_child(l)
			continue
		var t := 0 if k == 0 else 1
		var box := VBoxContainer.new()
		box.alignment = BoxContainer.ALIGNMENT_CENTER
		var kc := ColorRect.new()
		kc.color = d.colori[t]
		kc.custom_minimum_size = Vector2(26, 8)
		kc.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		box.add_child(kc)
		var l := _etichetta(20)
		l.text = d.sigle[t]
		box.add_child(l)
		riga.add_child(box)
	return riga
