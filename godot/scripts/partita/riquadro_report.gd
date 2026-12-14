# Riquadro del report nel menu di pausa (Luis 2026-12-13, "nel menu pausa appare un report ed sono gli ultimi 20
# secondi di quello che è apparso a video... se succedono più cose posso farlo più volte"): titolo, spiegazione, campo
# del motivo (TextEdit con la tastiera del telefono, Luis 2026-12-14: "fammi scrivere con la tastiera di sistema"),
# SALVA REPORT (spento finché il motivo è vuoto) e Annulla. Non salva niente da solo: salva(motivo) lo raccoglie gioco.gd (registrazione.gd), chiuso() se si
# annulla. Stile e tasti dei menu (tema dei menu messo qui sopra: sta nello strato della partita).
class_name RiquadroReport
extends Control

const T := preload("res://scripts/menu/tema_menu.gd")
const U := preload("res://scripts/menu/ui.gd")
const TEMA := "res://assets/tema/tema.tres"
const MOTIVO_MAX := 600        # lettere del motivo
const CAMPO_ALTO := 150.0      # altezza della casella del motivo
const VELO := Color(0.02, 0.035, 0.07, 0.86)

signal salva(motivo: String)
signal chiuso

var motivo := ""
var area := Rect2()            # area sicura dello schermo (vuota = tutto lo schermo)
var campo: TextEdit = null
var _ok: Button = null


func _init(area_: Rect2 = Rect2()) -> void:
	area = area_
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	if ResourceLoader.exists(TEMA):
		theme = load(TEMA)
	costruisci()


func _ready() -> void:
	apri_tastiera.call_deferred()   # la tastiera del telefono subito: si scrive il problema


func _area() -> Rect2:
	if area.size.x > 0.0:
		return area
	var vis := get_viewport_rect().size if is_inside_tree() else Vector2(390, 844)
	return Rect2(Vector2.ZERO, vis)


func costruisci() -> void:
	for c: Node in get_children():
		_togli(c)
	var velo := ColorRect.new()
	velo.color = VELO
	velo.set_anchors_preset(Control.PRESET_FULL_RECT)
	velo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(velo)
	var a := _area()
	var box := U.pannello("PannelloRosa")
	box.position = Vector2(a.position.x + 16.0, a.position.y + 70.0)
	box.size = Vector2(a.size.x - 32.0, 0.0)
	var v := U.vbox(12)
	box.add_child(v)
	v.add_child(U.testo("REPORT", 15, T.TXT, T.PESO_NERO))
	var spiega := U.testo("Si salvano il video degli ultimi 10 secondi, i tocchi e tutto quello che è successo in partita.", 13, T.DIM, T.PESO_MEDIO)
	spiega.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(spiega)
	v.add_child(U.testo("IL PROBLEMA", 13, T.GOLD, T.PESO_NERO))
	campo = TextEdit.new()
	campo.name = "CampoMotivo"
	campo.text = motivo
	campo.placeholder_text = Lingua.t("Tocca qui e scrivi cosa è successo, perché secondo te succede e cosa invece dovrebbe succedere")
	campo.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	campo.custom_minimum_size.y = CAMPO_ALTO
	campo.add_theme_font_override("font", T.font(T.PESO_MEDIO))
	campo.add_theme_font_size_override("font_size", 15)
	campo.add_theme_stylebox_override("normal", _sfondo_campo(T.LINE))
	campo.add_theme_stylebox_override("focus", _sfondo_campo(T.GOLD))
	campo.text_changed.connect(_scritto)
	v.add_child(campo)
	_ok = U.bottone("SALVA REPORT", "BtnGrande", _salva)
	_ok.name = "TastoSalvaReport"
	_ok.disabled = motivo.strip_edges() == ""
	v.add_child(_ok)
	var no := U.bottone("Annulla", "BtnFantasma", func() -> void: chiuso.emit())
	no.name = "TastoAnnullaReport"
	v.add_child(no)
	add_child(box)


## tocca la casella: si apre la tastiera del telefono
func apri_tastiera() -> void:
	if campo != null:
		campo.grab_focus()


## testo cambiato nella casella: al massimo MOTIVO_MAX lettere, SALVA acceso se c'è qualcosa
func scrivi(testo: String) -> void:
	if campo != null and campo.text != testo:
		campo.text = testo
	_scritto()


func _scritto() -> void:
	if campo == null:
		return
	if campo.text.length() > MOTIVO_MAX:
		campo.text = campo.text.left(MOTIVO_MAX)
		campo.set_caret_line(campo.get_line_count() - 1)
		campo.set_caret_column(campo.get_line(campo.get_line_count() - 1).length())
	motivo = campo.text
	if _ok != null:
		_ok.disabled = motivo.strip_edges() == ""


static func _sfondo_campo(bordo: Color) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = Color(0.06, 0.1, 0.18, 1.0)
	s.border_color = bordo
	s.set_border_width_all(2)
	s.set_corner_radius_all(12)
	s.set_content_margin_all(12)
	return s


func _salva() -> void:
	if motivo.strip_edges() != "":
		salva.emit(motivo.strip_edges())


# fuori dall'albero subito (il riquadro si rifà nello stesso fotogramma), libero dopo
static func _togli(n: Node) -> void:
	if n != null and is_instance_valid(n):
		if n.get_parent() != null:
			n.get_parent().remove_child(n)
		n.queue_free()
