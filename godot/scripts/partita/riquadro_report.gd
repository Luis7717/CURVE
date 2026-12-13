# Riquadro del report nel menu di pausa (Luis 2026-12-13, "nel menu pausa appare un report ed sono gli ultimi 20
# secondi di quello che è apparso a video... se succedono più cose posso farlo più volte"): titolo, spiegazione, campo
# del motivo (un tocco apre la tastiera del gioco, MenuTastiera in modo frase), SALVA REPORT (spento finché il motivo
# è vuoto) e Annulla. Non salva niente da solo: salva(motivo) lo raccoglie gioco.gd (registrazione.gd), chiuso() se si
# annulla. Stile e tasti dei menu (tema dei menu messo qui sopra: sta nello strato della partita).
class_name RiquadroReport
extends Control

const T := preload("res://scripts/menu/tema_menu.gd")
const U := preload("res://scripts/menu/ui.gd")
const TEMA := "res://assets/tema/tema.tres"
const MOTIVO_MAX := 300        # lettere del motivo
const VELO := Color(0.02, 0.035, 0.07, 0.86)

signal salva(motivo: String)
signal chiuso

var motivo := ""
var area := Rect2()            # area sicura dello schermo (vuota = tutto lo schermo)
var tastiera: Control = null


func _init(area_: Rect2 = Rect2()) -> void:
	area = area_
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	if ResourceLoader.exists(TEMA):
		theme = load(TEMA)
	costruisci()


func _area() -> Rect2:
	if area.size.x > 0.0:
		return area
	var vis := get_viewport_rect().size if is_inside_tree() else Vector2(390, 844)
	return Rect2(Vector2.ZERO, vis)


func costruisci() -> void:
	for c: Node in get_children():
		if c != tastiera:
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
	var spiega := U.testo("Scrivi cosa non va. Si salvano gli ultimi 20 secondi di partita.", 13, T.DIM, T.PESO_MEDIO)
	spiega.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(spiega)
	var campo := U.bottone(motivo if motivo != "" else Lingua.t("Tocca qui per scrivere il motivo"), "Scheda", apri_tastiera, 92)
	campo.name = "CampoMotivo"
	campo.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	campo.alignment = HORIZONTAL_ALIGNMENT_LEFT
	v.add_child(campo)
	var ok := U.bottone("SALVA REPORT", "BtnGrande", _salva)
	ok.name = "TastoSalvaReport"
	ok.disabled = motivo.strip_edges() == ""
	v.add_child(ok)
	var no := U.bottone("Annulla", "BtnFantasma", func() -> void: chiuso.emit())
	no.name = "TastoAnnullaReport"
	v.add_child(no)
	add_child(box)


func apri_tastiera() -> void:
	_togli(tastiera)
	tastiera = MenuTastiera.nuova(motivo, MOTIVO_MAX, _area(), func(t: String) -> void:
		motivo = t
		_togli(tastiera)
		tastiera = null
		costruisci(), func() -> void:
		_togli(tastiera)
		tastiera = null, "MOTIVO DEL REPORT", true)
	add_child(tastiera)


func _salva() -> void:
	if motivo.strip_edges() != "":
		salva.emit(motivo.strip_edges())


# fuori dall'albero subito (il riquadro si rifà nello stesso fotogramma), libero dopo
static func _togli(n: Node) -> void:
	if n != null and is_instance_valid(n):
		if n.get_parent() != null:
			n.get_parent().remove_child(n)
		n.queue_free()
