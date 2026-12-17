# Carta di un giocatore nella Rosa (card() di src/ui-squad.js, .fc del web): valutazione nel ruolo del posto,
# ruolo, ritratto, nome breve; fuori ruolo = ruolo vero in arancio a sinistra, a destra quanto cambia la squadra
# scambiandola col giocatore scelto (verde/rosso). Bordo per fascia di valutazione; scelta = gialla, confronto =
# bianca che pulsa, appena scambiata = lampo giallo che si spegne. Stato fisico (solo Godot, fisico()): croce rossa
# sugli infortunati; nella Rosa della pausa anche la barretta dell'energia in partita (fisico(..., energia)).
# In partita (Rosa e tattica dalla pausa, in_partita()): "USCITO" su chi è già uscito (grigia, non rientra) ed
# "ESPULSO" col cartellino rosso sull'espulso.
# Bandierina della nazione (Luis 2026-12-04, nazioni.gd / bandiera.gd) a destra del ritratto.
# Disegnata tutta in _draw (un nodo per carta: la Rosa ne mostra decine e si ridisegna a ogni tocco).
# Un tocco (dito giù e su senza spostarsi) manda `toccata`. Trascinando (Luis 2026-12-02: "al posto di sostituire i
# giocatori toccando uno e poi l'altro vorrei si facesse trascinandoli") la carta si prende: `presa`, poi `trascinata`
# a ogni movimento e `lasciata` quando il dito si alza (posizioni sullo schermo); la Rosa sposta una copia sotto il dito
# e scambia col giocatore dove la si lascia. In panchina (in_panchina) il trascinamento di lato fa scorrere la panchina
# come prima: la carta si prende solo tirandola più in su (o giù) che di lato.
class_name MenuCarta
extends Control

const T := preload("res://scripts/menu/tema_menu.gd")
const D := preload("res://scripts/menu/menu_dati.gd")
const Nazioni := preload("res://scripts/carriera/nazioni.gd")

signal toccata(id: Variant)
signal presa(id: Variant, pos: Vector2)
signal trascinata(id: Variant, pos: Vector2)
signal lasciata(id: Variant, pos: Vector2)

const W := 64.0
const H := 70.0
const TOCCO_MAX := 10.0          # px: oltre è un trascinamento, non un tocco
const BORDO := {"o1": Color(0.718, 0.761, 0.839, 0.31), "o2": Color(0.561, 0.827, 1.0, 0.55), "o3": Color(0.29, 0.922, 0.624, 0.61), "o4": Color("#ffd93d")}
const FONDO_A := Color("#1b2b49")
const FONDO_B := Color("#101b30")
const FONDO_O4_A := Color("#2a2c34")
const FONDO_O4_B := Color("#16171d")
const FONDO_SEL_A := Color("#2c3f66")
const FONDO_SEL_B := Color("#1a2846")
const ARANCIO := Color("#ffbf70")
const LAMPO := 1.0               # s: lampo giallo dopo lo scambio (fcJust)
const PULSA := 1.1               # s: respiro del bordo del confronto (fcTgt)
const BANDIERA := Rect2(49, 22, 11, 7.5)   # bandierina della nazione, a destra del ritratto (Luis 2026-12-04)

var id: Variant = null
var ovr := 50
var cls := "o1"
var ruolo := "C"
var ruolo_vero := ""             # se diverso da ruolo: fuori ruolo
var nome := ""
var delta: Variant = null        # int o null
var scelta := false
var confronto := false
var appena := false
var illuminata := false           # da scegliere (Rosa → Riserve → Aggiungi alla rosa): bordo giallo che respira
var faccia_svg := ""
var ritratto := {}                # {look, maglia, colletto, fondo}: ritratto 3D (ritratti.gd) al posto della faccina
var infortunio := 0              # giornate che mancano (0 = sano)
var energia := -1                # energia in partita 0..100 (Rosa della pausa), -1 = niente barretta (Rosa del menu)
var stato_partita := ""          # in partita: "uscito", "espulso" o ""
var capitano := false            # il campione è il capitano: "C" gialla accanto al ritratto (Luis 2026-11-26)
var trascinabile := false        # la Rosa la fa prendere col dito (presa / trascinata / lasciata)
var in_panchina := false         # in panchina: di lato scorre la panchina, si prende solo tirando su o giù
var in_griglia := false          # nella tribuna (lista che scorre in su e in giù): si prende tirandola di lato
var nazione := ""                # nazionalità (scripts/carriera/nazioni.gd): bandierina accanto al ritratto

var _t := 0.0
var _giu := Vector2.INF
var _tira := false               # la carta è presa e segue il dito
var _sb := StyleBoxFlat.new()


func _init() -> void:
	custom_minimum_size = Vector2(W, H)
	size = Vector2(W, H)
	mouse_filter = Control.MOUSE_FILTER_PASS
	_sb.set_corner_radius_all(12)
	_sb.anti_aliasing = true
	_sb.corner_detail = 6


## riempie la carta: p = giocatore, slot_pos = ruolo del posto in campo ("" = panchina)
func imposta(p: Dictionary, slot_pos: String, faccia: String, d: Variant) -> void:
	id = p.id
	var vero: String = D.ruolo_di(p)
	ruolo = slot_pos if slot_pos != "" else vero
	ovr = D.overall_as(p, slot_pos) if slot_pos != "" else D.overall(p)
	cls = D.ovr_cls(ovr)
	# fuori ruolo = non nel suo ruolo, né nella seconda scelta, né in un ruolo compatibile (sim/ruoli.gd)
	ruolo_vero = vero if slot_pos != "" and D.fuori_ruolo(p, slot_pos) else ""
	nome = MenuRosa.short_name(p.get("name", ""))
	capitano = bool(p.get("champ", false))
	nazione = Nazioni.di(p)
	faccia_svg = faccia
	delta = d
	tooltip_text = "%s, %s %d, %s" % [str(p.get("name", "")), D.pos_name(ruolo), ovr, Lingua.t(nazione)]
	set_process(appena or confronto)
	queue_redraw()


## giornate di infortunio (0 = sano); energia 0..100 solo in partita (Luis 2026-12-17: "la stanchezza va tolta solo
## dal menu rosa"), -1 = niente barretta
func fisico(infortunio_: int, energia_: int = -1) -> void:
	infortunio = infortunio_
	energia = energia_
	if infortunio > 0:
		tooltip_text += Lingua.t(" · infortunato (%d)") % infortunio
	queue_redraw()


## in partita: "uscito" (già sostituito), "espulso" o "" (normale)
func in_partita(stato: String) -> void:
	stato_partita = stato
	if stato != "":
		tooltip_text += " · " + stato
	queue_redraw()


func segna(sel: bool, tgt: bool, just: bool) -> void:
	scelta = sel
	confronto = tgt
	appena = just
	_t = 0.0
	z_index = 2 if (sel or tgt) else 0
	set_process(just or tgt)
	queue_redraw()


func _process(dt: float) -> void:
	_t += dt
	if appena and _t >= LAMPO and not confronto and not illuminata:
		appena = false
		set_process(false)
	queue_redraw()


func _gui_input(ev: InputEvent) -> void:
	if ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT:
		if ev.pressed:
			_giu = ev.position
			_tira = false
		elif _tira:
			accept_event()
			_tira = false
			_giu = Vector2.INF
			lasciata.emit(id, get_global_transform() * ev.position)
		elif _giu != Vector2.INF:
			if ev.position.distance_to(_giu) <= TOCCO_MAX:
				accept_event()
				toccata.emit(id)
			_giu = Vector2.INF
	elif ev is InputEventMouseMotion:
		if _tira:
			accept_event()
			trascinata.emit(id, get_global_transform() * ev.position)
		elif _giu != Vector2.INF:
			var d: Vector2 = ev.position - _giu
			if d.length() > TOCCO_MAX:
				_giu = Vector2.INF
				if prende(d, trascinabile, in_panchina, in_griglia):
					_tira = true
					accept_event()
					presa.emit(id, get_global_transform() * ev.position)


## uno spostamento d del dito (oltre TOCCO_MAX) prende la carta? In panchina (che scorre di lato) solo se va più
## su/giù che di lato; nella griglia della tribuna (che scorre in su e in giù) solo se va più di lato
static func prende(d: Vector2, trascinabile_: bool, panchina: bool, griglia := false) -> bool:
	if griglia:
		return trascinabile_ and absf(d.x) > absf(d.y)
	return trascinabile_ and (not panchina or absf(d.y) > absf(d.x))


func _draw() -> void:
	var r := Rect2(Vector2.ZERO, Vector2(W, H))
	# alone sotto (box-shadow): scelta = giallo, confronto = azzurrino che respira, lampo dopo lo scambio
	var alone := Color(0, 0, 0, 0.5)
	var alone_px := 4
	if scelta:
		alone = Color(1, 0.851, 0.239, 0.4)
		alone_px = 3
	elif confronto or illuminata:
		var f := 0.5 + 0.5 * sin(_t / PULSA * TAU)
		if illuminata and not confronto:
			alone = Color(1, 0.851, 0.239, lerpf(0.75, 0.35, f))
			alone_px = int(lerpf(4.0, 8.0, f))
		else:
			alone = Color(0.812, 0.878, 1.0, lerpf(0.5, 0.25, f))
			alone_px = int(lerpf(3.0, 5.0, f))
	if appena and _t < LAMPO:
		var k := 1.0 - _t / LAMPO
		alone = alone.lerp(Color(1, 0.851, 0.239, 0.8), k)
		alone_px = int(lerpf(float(alone_px), 8.0, k))
	_sb.bg_color = FONDO_SEL_A if scelta else (FONDO_O4_A if cls == "o4" else FONDO_A)
	_sb.border_color = T.GOLD if (scelta or (illuminata and not confronto)) else (Color.WHITE if confronto else BORDO[cls])
	_sb.set_border_width_all(2 if (scelta or confronto or illuminata) else 1)
	_sb.shadow_color = alone
	_sb.shadow_size = alone_px
	_sb.shadow_offset = Vector2(0, 0 if (scelta or confronto or appena or illuminata) else 3)
	draw_style_box(_sb, r)
	# sfumatura verso il basso (linear-gradient del web)
	var b := FONDO_SEL_B if scelta else (FONDO_O4_B if cls == "o4" else FONDO_B)
	var basso := Rect2(2, H * 0.45, W - 4, H * 0.55 - 2)
	draw_polygon(PackedVector2Array([basso.position, Vector2(basso.end.x, basso.position.y), basso.end, Vector2(basso.position.x, basso.end.y)]),
		PackedColorArray([Color(b, 0), Color(b, 0), Color(b, 0.9), Color(b, 0.9)]))
	# riga in alto: valutazione e ruolo
	var f_nero := T.font(900)
	draw_string(f_nero, Vector2(5, 16), str(ovr), HORIZONTAL_ALIGNMENT_LEFT, -1, 14, T.TXT)
	var nr := Lingua.t(D.pos_name(ruolo))
	var f_pos := T.font(850)
	var lw := f_pos.get_string_size(nr, HORIZONTAL_ALIGNMENT_LEFT, -1, 9).x + 8.0
	var rp := Rect2(W - 5.0 - lw, 4, lw, 14)
	_rett(rp, T.POS_BG.get(D.gruppo(ruolo), T.PANEL2), 5)
	draw_string(f_pos, Vector2(rp.position.x + 4, rp.position.y + 10.5), nr, HORIZONTAL_ALIGNMENT_LEFT, -1, 9, Color.WHITE)
	# ritratto
	var rr := Rect2((W - 30.0) / 2.0, 20, 30, 30)
	if not ritratto.is_empty() and MenuFaccia.disegna_ritratto(self, rr, ritratto.look, ritratto.maglia, ritratto.colletto, ritratto.fondo):
		pass
	elif faccia_svg != "":
		var tx := MenuSvg.texture(faccia_svg, 30.0 * MenuSvg.scala_schermo() / 40.0)
		if tx != null:
			draw_texture_rect(tx, Rect2((W - 30.0) / 2.0, 20, 30, 30), false)
	if nazione != "":
		MenuBandiera.disegna(self, BANDIERA, nazione)
	if capitano: # fascia da capitano: C gialla sull'angolo del ritratto
		draw_circle(Vector2(47, 46), 6.5, Color("#101b30"), true, -1.0, true)
		draw_circle(Vector2(47, 46), 5.5, T.GOLD, true, -1.0, true)
		draw_string(f_nero, Vector2(43.6, 49.4), "C", HORIZONTAL_ALIGNMENT_LEFT, -1, 9, Color("#2a1600"))
	# fuori ruolo (a sinistra) e variazione della squadra (a destra)
	if ruolo_vero != "":
		var t := Lingua.t(D.pos_name(ruolo_vero))
		var w := f_pos.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 8).x + 6.0
		_rett(Rect2(2, 32, w, 12), ARANCIO, 4)
		draw_string(f_pos, Vector2(5, 41), t, HORIZONTAL_ALIGNMENT_LEFT, -1, 8, Color("#2a1600"))
	if delta != null:
		var dv := int(delta)
		var t := ("+%d" % dv) if dv > 0 else (("−%d" % -dv) if dv < 0 else "=")
		var col := T.GOOD if dv > 0 else (T.BAD if dv < 0 else Color(1, 1, 1, 0.18))
		var fg := Color("#05140c") if dv > 0 else (Color("#1a0507") if dv < 0 else Color("#dbe4f3"))
		var w := f_nero.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x + 6.0
		_rett(Rect2(W - 2.0 - w, 32, w, 13), col, 4)
		draw_string(f_nero, Vector2(W - 2.0 - w + 3.0, 42), t, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, fg)
	# nome breve, tagliato coi puntini se non ci sta
	var fn := T.font(T.PESO_FORTE)
	var testo := _taglia(fn, nome, 10.5, W - 8.0)
	var tw := fn.get_string_size(testo, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x
	draw_string(fn, Vector2((W - tw) / 2.0, 63), testo, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, T.TXT)
	_disegna_fisico()
	_disegna_partita()


# in partita: velo scuro e fascia "USCITO" / "ESPULSO" (col cartellino rosso)
func _disegna_partita() -> void:
	if stato_partita == "":
		return
	_rett(Rect2(0, 0, W, H), Color(0.02, 0.03, 0.06, 0.62), 12)
	var espulso := stato_partita == "espulso"
	var testo := Lingua.t("ESPULSO" if espulso else Lingua.t("USCITO"))
	var f := T.font(900)
	_rett(Rect2(3, 27, W - 6, 15), T.BAD if espulso else Color(0.42, 0.46, 0.55), 4)
	var tw := f.get_string_size(testo, HORIZONTAL_ALIGNMENT_LEFT, -1, 9).x
	draw_string(f, Vector2((W - tw) / 2.0, 38), testo, HORIZONTAL_ALIGNMENT_LEFT, -1, 9, Color.WHITE)
	if espulso:
		_rett(Rect2(W - 15, 5, 10, 14), Color("#e8202a"), 2)


# croce rossa (infortunato) a sinistra del ritratto; in partita la barretta dell'energia sotto il nome
func _disegna_fisico() -> void:
	if energia >= 0:
		var col := T.GOOD if energia >= 80 else (Color("#f1c75a") if energia >= 50 else T.BAD)
		var w := W - 16.0
		draw_rect(Rect2(8, H - 6, w, 3), Color(1, 1, 1, 0.12))
		draw_rect(Rect2(8, H - 6, w * clampf(energia / 100.0, 0.0, 1.0), 3), col)
	if infortunio > 0:
		_rett(Rect2(3, 21, 15, 15), T.BAD, 4)
		draw_rect(Rect2(9, 23.5, 3, 10), Color.WHITE)
		draw_rect(Rect2(5.5, 27, 10, 3), Color.WHITE)


func _rett(r: Rect2, c: Color, raggio: int) -> void:
	var s := StyleBoxFlat.new()
	s.bg_color = c
	s.set_corner_radius_all(raggio)
	s.anti_aliasing = true
	draw_style_box(s, r)


static func _taglia(f: Font, t: String, _dim: float, larghezza: float) -> String:
	if f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x <= larghezza:
		return t
	var s := t
	while s.length() > 1 and f.get_string_size(s + "…", HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x > larghezza:
		s = s.substr(0, s.length() - 1)
	return s + "…"
