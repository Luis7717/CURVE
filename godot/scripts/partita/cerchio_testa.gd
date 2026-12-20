# Cerchio del colpo di testa controllato (e, con la scritta "Para!", del fermatempo della parata): intorno al giocatore che deve colpire, si svuota mentre passano i secondi del
# fermatempo (fermatempo_testa.gd), con la scritta piccola "Di testa!" sopra. Discreto ma leggibile sul telefono.
# Lo muove l'HUD (hud_partita.gd → cerchio_testa()) con la posizione sullo schermo del giocatore.
# Lo stesso disegno, più piccolo, bianco e senza scritta, fa da timer del rallenty col pallone (timer_rallenty.gd):
# raggio, spessore, colore e testo si cambiano dopo new().
extends Control

const RAGGIO := 30.0           # raggio del cerchio (punti logici)
const SPESSORE := 5.0          # spessore dell'arco che resta
const COLORE := Color("#b84dff")   # viola del logo (Luis 2026-12-04, prima giallo): il cerchio del colpo di testa
const COLORE_PARA := Color("#ffe14a")   # giallo per la parata (l'HUD lo mette dopo new())
const FONDO := Color(1, 1, 1, 0.28)   # cerchio intero, sottile, sotto l'arco
const OMBRA := Color(0, 0, 0, 0.45)
# scritta del colpo di testa bianca col bordo viola (Luis 2026-12-19, nei video "Respingi!" viola sul prato si leggeva
# male); quella della parata resta gialla
const TESTO_BIANCO := Color(1, 1, 1)
const BORDO_VIOLA := 5
const PUNTI := 48
const TESTO := "Di testa!"
const BORDO_SCHERMO := 8.0   # punti minimi tra la scritta e il bordo dello schermo
const TESTO_DIM := 15
const TESTO_SU := 30.0         # punti tra il cerchio e la scritta: sopra il triangolo del giocatore controllato

var raggio := RAGGIO
var spessore := SPESSORE
var colore := COLORE
var testo := TESTO             # "" = senza scritta
var centro := Vector2.ZERO
var frazione := 1.0            # 1 = pieno, 0 = vuoto
var _font: Font


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_font = ThemeDB.fallback_font
	visible = false


func mostra(c: Vector2, f: float) -> void:
	centro = c
	frazione = clampf(f, 0.0, 1.0)
	visible = true
	queue_redraw()


func nascondi() -> void:
	if visible:
		visible = false


func _draw() -> void:
	draw_arc(centro, raggio, 0.0, TAU, PUNTI, OMBRA, spessore + 3.0, true)
	draw_arc(centro, raggio, 0.0, TAU, PUNTI, FONDO, 2.0, true)
	if frazione > 0.0:
		# parte dall'alto e si svuota in senso orario
		var a0 := -PI / 2.0
		draw_arc(centro, raggio, a0, a0 + TAU * frazione, maxi(4, int(PUNTI * frazione)), colore, spessore, true)
	if testo == "":
		return
	var scritta := Lingua.t(testo)
	var w := _font.get_string_size(scritta, HORIZONTAL_ALIGNMENT_LEFT, -1, TESTO_DIM).x
	var p := centro + Vector2(-w / 2.0, -raggio - TESTO_SU)
	# col giocatore vicino al bordo la scritta resta tutta dentro lo schermo (Luis 2026-12-01: "scritte a metà")
	p.x = clampf(p.x, BORDO_SCHERMO, maxf(BORDO_SCHERMO, size.x - w - BORDO_SCHERMO))
	p.y = maxf(p.y, BORDO_SCHERMO + TESTO_DIM)
	if colore == COLORE:
		draw_string_outline(_font, p, scritta, HORIZONTAL_ALIGNMENT_LEFT, -1, TESTO_DIM, BORDO_VIOLA + 3, OMBRA)
		draw_string_outline(_font, p, scritta, HORIZONTAL_ALIGNMENT_LEFT, -1, TESTO_DIM, BORDO_VIOLA, COLORE)
		draw_string(_font, p, scritta, HORIZONTAL_ALIGNMENT_LEFT, -1, TESTO_DIM, TESTO_BIANCO)
		return
	draw_string_outline(_font, p, scritta, HORIZONTAL_ALIGNMENT_LEFT, -1, TESTO_DIM, 4, OMBRA)
	draw_string(_font, p, scritta, HORIZONTAL_ALIGNMENT_LEFT, -1, TESTO_DIM, colore)
