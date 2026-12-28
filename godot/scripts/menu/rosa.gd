# Rosa stile FUT (squad() di src/ui.js e src/ui-squad.js): schermata ferma con in alto le formazioni (o il
# pannello del giocatore scelto, o il confronto tra due giocatori), il campo visto dall'alto con le carte degli
# 11 titolari ai posti della formazione e la panchina che scorre di lato.
# Scambi trascinando (Luis 2026-12-02: "al posto di sostituire i giocatori toccando uno e poi l'altro vorrei si
# facesse trascinandoli"): il tocco sceglie un giocatore (pannello in alto) o lo toglie; trascinando una carta se ne
# sposta una copia sotto il dito, le altre mostrano i badge verdi/rossi (quanto cambia la squadra con lo scambio),
# quella sotto il dito respira e lasciandola lì i due si scambiano (_scambia_con, stesse regole di prima). Il vecchio
# percorso a tocchi (MenuRosa.pick_card, _tocca: scegli, confronto, scambia) resta per le prove e i controlli.
# Forma e infortuni (solo Godot): carte con croce rossa e barretta della forma; un infortunato non entra in campo.
# In alto tre tasti uguali (Luis 2026-11-24, rosa_scelte.gd): Formazione (8, C.FORMATIONS), Attacco e Difesa (stili di
# gioco, sim/stili.gd); ognuno mostra la scelta attuale e apre un menu a comparsa con una riga di spiegazione per
# scelta. La scelta si salva subito (formation + autoLineup, setStili). arg {"menu": "formazione"|"attacco"|"difesa"}
# apre già quel menu ({"stili": true} = attacco, come prima).
# Modo partita (Luis 2026-11-24, arg {"in_partita": true, "cambi": CambiPartita}): aperta sopra la partita ferma dalla
# pausa o dall'intervallo (gioco.gd). Niente Aspetto, Vendi né altre schermate: in alto "Cambi N/5" (quanti restano),
# in basso "Torna alla partita" (segnale `chiusa`). Regole dei cambi in scripts/partita/cambi_partita.gd: al massimo 5
# sostituzioni, chi è uscito resta in panchina segnato "USCITO", l'espulso non si tocca; formazione nuova = gli stessi
# 11 nei posti nuovi. Tutto si salva nella carriera come fuori partita.
# Carte infinite (Luis 2026-12-04: "rendili infiniti, poi quando si è in rosa in basso a sinistra del campo ci deve
# essere un pulsante che fa lo switch tra rosa, panchina e inventario"): il tasto in basso a sinistra del campo
# (TastoVista) cambia la vista: Rosa (il campo, sotto la panchina dei Carriera.PANCHINA_MAX convocati) e Riserve
# (tribuna nel codice: tutte le altre carte del club, una griglia che scorre). Luis 2026-12-09: nelle Riserve si
# tocca un giocatore → "Aggiungi alla rosa" → torna la Rosa coi giocatori illuminati (da_riserve) → toccandone uno il
# confronto delle statistiche e "Sostituisci" (Carriera.sostituisciConRiserva: chi esce va tra le riserve). Sotto
# c'è sempre la lista con cui si scambia: la panchina coi titolari, nelle Riserve la panchina. Trascinando una carta su
# un'altra si scambiano, trascinandola nel vuoto dell'altra lista si sposta (convocata o mandata in tribuna); nel
# pannello del giocatore anche i tasti "In panchina" / "In tribuna". In partita solo Titolari e Panchina (sotto, i
# titolari): dalla tribuna non entra nessuno. Bandierina della nazione sulle carte e nel pannello (nazioni.gd).
extends MenuSchermata

signal chiusa

const Rosa := preload("res://scripts/menu/rosa_logica.gd")
const Carta := preload("res://scripts/menu/carta_giocatore.gd")
const C := preload("res://sim/core.gd")
const Fisico := preload("res://scripts/carriera/fisico.gd")
const Stili := preload("res://sim/stili.gd")
const Scelte := preload("res://scripts/menu/rosa_scelte.gd")
const Mercato := preload("res://scripts/carriera/mercato_squadre.gd")
const Pacchetti := preload("res://scripts/carriera/pacchetti.gd")
const StatG := preload("res://scripts/menu/statistiche_giocatore.gd")
const Nazioni := preload("res://scripts/carriera/nazioni.gd")
const Istr := preload("res://sim/istruzioni.gd")
const ZoneS := preload("res://sim/zone.gd")
const ALTEZZA_SOPRA := 162.0       # .sqtop (150 nel web; 162 perché "Formazioni salvate" si veda intero, Luis 2026-12-02)
const MENU := ["formazione", "attacco", "difesa", "piazzati", "istr", "slot", "posto"]
const Sotto := preload("res://sim/sottostat.gd")
## calci piazzati (Luis 2026-11-26): nome a schermo e sotto-statistiche utili mostrate accanto a ogni giocatore
const PIAZZATI_NOMI := {"rig": "Rigorista", "punL": "Punizioni lontane", "punV": "Punizioni vicine", "angD": "Angolo destro", "angS": "Angolo sinistro"}
const PIAZZATI_STAT := {"rig": ["rig"], "punL": ["pun", "lon"], "punV": ["pun", "eff", "fin"], "angD": ["cro", "eff"], "angS": ["cro", "eff"]}
const RIGA_CAMPO := Color(1, 1, 1, 0.11)
const TASTO_TORNA := 52.0
const TASTO_STAT := 132.0         # px: larghezza del tasto Statistiche accanto a "Cerca acquirenti"
const TASTO_STRETTO := 92.0       # px: Statistiche e Istruzioni quando sono tutti e tre nella riga ...
const TASTO_STRETTO_FONT := 13    # ... col carattere più piccolo ...
const TASTO_STRETTO_MARGINE := 6.0 # ... e meno margine ai lati
const TASTO_A_CAPO_MARGINE := 2.0  # px sopra e sotto il testo di un tasto stretto che va a capo
const TASTO_A_CAPO_RIGHE := -3     # righe più vicine nel tasto che va a capo
const Z_MENU := 50                # menu a comparsa sopra tutte le carte
const FANTASMA_K := 1.12          # la copia della carta presa è un po' più grande ...
const FANTASMA_SU := 18.0         # ... e sta tanti px sopra il dito, che non la copra
const PRESA_ALFA := 0.35          # la carta presa resta al suo posto, sbiadita
## viste del tasto in basso a sinistra del campo (Luis 2026-12-04), nell'ordine in cui si passano
const VISTE := ["titolari", "tribuna"]  # fuori partita: Rosa (campo e panchina sotto) ⇄ Riserve (Luis 2026-12-09)
const VISTE_NOMI := {"titolari": "Rosa", "panchina": "Panchina", "tribuna": "Riserve"}
const TASTO_VISTA_H := 36.0
const TASTO_VISTA_MARGINE := 8.0  # px dal bordo del campo
const SPAZIO_TASTO := 52.0        # px in fondo al campo lasciati al tasto nelle viste Panchina e Tribuna
const GRIGLIA_SOPRA := 44.0       # px in alto per il titolo della vista Panchina / Tribuna
const GRIGLIA_COLONNE := 4
const GRIGLIA_GAP := 8.0
const GRIGLIA_SCALA_MAX := 1.15   # carte della panchina al massimo così grandi
const TRIBUNA_SCALA := 1.1        # carte della tribuna
const POSTO_VUOTO := Color(1, 1, 1, 0.2)
const LIVELLI_POSTO := ["Ruolo principale", "Seconda scelta", "Compatibili", "Altri ruoli"]
const VUOTO_RESPIRO := 0.9         # s: il posto vuoto in campo respira (va riempito)

var sel: Variant = null
var tgt: Variant = null
var just: Variant = null
var _menu := ""                    # menu a comparsa aperto: "" o uno di MENU
var _velo: Control = null
var _stat_aperte := false          # statistiche dettagliate del giocatore scelto aperte (arg {"statistiche": true})
var _stat_velo: Control = null
var _campo: Control
var _carte_campo: Array = []
var _panchina: ScrollContainer
var _scorri_panchina := 0
var _colori: Array = ["#c8102e", "#ffffff"]
var _k1 := 0
var _rate := func(p: Dictionary, r: String) -> int: return D.overall_as(p, r)
var in_partita := false            # aperta dalla pausa della partita (modo partita)
var cambi: Object = null           # CambiPartita (scripts/partita/cambi_partita.gd), solo in modo partita
var _carriera_partita: Object = null  # carriera della partita (arg "carriera"; senza, quella dell'App)
var _carte_panchina: Array = []    # carte della panchina (per trovare quella sotto il dito)
var _fantasma: Control = null      # copia della carta presa che segue il dito
var _presa: Control = null         # carta presa (resta al suo posto, sbiadita)
var _sotto: Control = null         # carta sotto il dito mentre si trascina
var vista := "titolari"            # "titolari" (campo), "panchina" (convocati) o "tribuna" (tutti gli altri)
var _carte_griglia: Array = []     # carte della vista Panchina o Tribuna (al posto del campo)
var _griglia: ScrollContainer = null  # la tribuna che scorre (vista Tribuna)
var _scorri_griglia := 0
var _posti_panchina: Array = []    # Rect2 dei posti della panchina nella vista Panchina (anche quelli vuoti)
var _tasto_v: Button = null        # tasto della vista, in basso a sinistra del campo
var _striscia := ""                # cosa c'è nella lista in basso: "panchina", "tribuna" o "titolari"
var da_riserve: Variant = null     # riserva scelta con "Aggiungi alla rosa": ora si tocca chi sostituire
var _vuoti := {}                   # posti vuoti in campo (Luis 2026-12-11): indice del posto → riquadro da toccare


func prepara() -> void:
	titolo = "Rosa"
	ferma = true
	if arg is Dictionary:
		sel = arg.get("sel")
		tgt = arg.get("tgt")
		_stat_aperte = bool(arg.get("statistiche", false))
		_menu = str(arg.get("menu", "attacco" if arg.get("stili", false) else ""))
		vista = str(arg.get("vista", vista)) # prove: {"vista": "panchina" | "tribuna"}
		da_riserve = arg.get("da_riserve") # prove: riserva già scelta con "Aggiungi alla rosa"
		if str(da_riserve) == "prima": # la prima delle riserve
			var trib: Array = carriera().tribuna() if carriera() != null else []
			da_riserve = trib[0].id if not trib.is_empty() else null
		if da_riserve != null:
			da_riserve = int(da_riserve)
			sel = da_riserve
		if not MENU.has(_menu.get_slice(":", 0).get_slice("/", 0)): # "piazzati:rig" = già dentro la scelta del rigorista
			_menu = ""
		in_partita = bool(arg.get("in_partita", false)) and arg.get("cambi") is Object
		if in_partita:
			cambi = arg.get("cambi")
			_carriera_partita = arg.get("carriera") if arg.get("carriera") is Object else null
			titolo = "Rosa e tattica"
			indietro = ""
			soldi = false
			_pillola_cambi()


func carriera() -> Object:
	return _carriera_partita if _carriera_partita != null else super.carriera()


func _pillola_cambi() -> void:
	pillola = Lingua.t("Cambi %d/%d") % [cambi.restano(), cambi.MAX_CAMBI]


## guida dei menu: non nella Rosa della pausa
func nome_guida() -> String:
	return "" if in_partita else super()


func costruisci() -> void:
	var c := carriera()
	var s := stato()
	if s.is_empty():
		return
	var k := D.kit(s.kit)
	_k1 = int(k[1])
	_colori = [D.hex(int(k[1])), D.hex(int(k[2]))]
	var F: Array = C.schema_ruoli(s.formation) # posti col ruolo specifico: [ruolo, x, y]
	var sp: Variant = c.player(sel) if sel != null else null
	if sp == null:
		sel = null
	var tp: Variant = c.player(tgt) if sp != null and tgt != null else null
	corpo.add_theme_constant_override("separation", 8)

	var sopra := Control.new()
	sopra.custom_minimum_size.y = ALTEZZA_SOPRA
	sopra.mouse_filter = Control.MOUSE_FILTER_PASS
	var pannello: Control
	if da_riserve != null and (c.player(da_riserve) == null or not c.inTribuna(da_riserve) or vista != "titolari"):
		da_riserve = null
	if da_riserve != null and tp != null:
		pannello = _confronto(sp, tp, F, true)
	elif da_riserve != null:
		pannello = _scegli_chi_sostituire(c.player(da_riserve))
	elif tp != null:
		pannello = _confronto(sp, tp, F)
	elif sp != null:
		pannello = _pannello_giocatore(sp, F)
	else:
		pannello = _controlli()
	pannello.set_anchors_preset(Control.PRESET_FULL_RECT)
	sopra.add_child(pannello)
	corpo.add_child(sopra)

	# campo (o la panchina, o la tribuna: tasto della vista in basso a sinistra)
	if not _viste().has(vista):
		vista = "titolari"
	var fm := MarginContainer.new()
	fm.add_theme_constant_override("margin_left", -10)
	fm.add_theme_constant_override("margin_right", -10)
	fm.size_flags_vertical = Control.SIZE_EXPAND_FILL
	fm.mouse_filter = Control.MOUSE_FILTER_PASS
	_campo = Control.new()
	_campo.mouse_filter = Control.MOUSE_FILTER_PASS
	_campo.draw.connect(_disegna_campo)
	_campo.set_meta("guida", "campo")
	_campo.resized.connect(_disponi_carte)
	fm.add_child(_campo)
	corpo.add_child(fm)
	_carte_campo = []
	_vuoti = {}
	_carte_griglia = []
	_griglia = null
	match vista:
		"panchina":
			_costruisci_panchina(c, sp, F)
		"tribuna":
			_costruisci_tribuna(c, sp, F)
		_:
			for i in s.lineup.size():
				var p: Variant = c.player(s.lineup[i])
				if p == null:
					_carte_campo.append(null)
					if not in_partita:
						var vu := _posto_vuoto(i, str(F[i][0]))
						_campo.add_child(vu)
						_vuoti[i] = vu
					continue
				var carta := _carta(p, F[i][0], sp, F)
				_campo.add_child(carta)
				_carte_campo.append(carta)
			for i in range(_carte_campo.size() - 1, -1, -1):   # guida: la carta della punta (in alto nel campo)
				if _carte_campo[i] != null:
					(_carte_campo[i] as Control).set_meta("guida", "carta")
					break
	_tasto_v = null
	if _viste().size() > 1:
		_tasto_v = _tasto_vista()
		_campo.add_child(_tasto_v)

	# lista in basso: quella con cui si scambia (panchina coi titolari e con la tribuna, tribuna con la panchina)
	var sotto: Array = []
	var nome_sotto := "PANCHINA"
	var conta := ""
	if vista == "panchina" and in_partita:
		_striscia = "titolari"
		nome_sotto = "IN CAMPO"
		for i in s.lineup.size():
			if c.player(s.lineup[i]) != null:
				sotto.append(i)
		conta = str(sotto.size())
	elif vista == "panchina":
		_striscia = "tribuna"
		nome_sotto = "RISERVE"
		sotto = Rosa.bench_order(c.tribuna())
		conta = str(sotto.size())
	else:
		_striscia = "panchina"
		sotto = Rosa.bench_order(c.bench())
		conta = "%d/%d" % [sotto.size(), c.PANCHINA_MAX] if c.rosaInfinita else str(sotto.size())
	var lbl := U.hbox(6)
	lbl.add_child(U.testo(nome_sotto, 11.5, T.DIM, T.PESO_NERO))
	lbl.add_child(U.testo(conta, 11.5, T.TXT, T.PESO_NERO))
	lbl.add_child(U.riempi())
	if in_partita:
		lbl.add_child(U.testo(Lingua.t("Cambi: %d/%d") % [cambi.restano(), cambi.MAX_CAMBI], 11.5, T.GOLD, T.PESO_FORTE))
	elif c.rosaInfinita: # carte infinite: la rosa non ha un massimo
		lbl.add_child(U.testo(Lingua.t("Rosa %d") % s.squad.size(), 11.5, T.DIM, T.PESO_FORTE))
	else:
		lbl.add_child(U.testo(Lingua.t("Rosa %d/24") % s.squad.size(), 11.5, T.DIM, T.PESO_FORTE))
	corpo.add_child(lbl)
	var bm := MarginContainer.new()
	bm.add_theme_constant_override("margin_left", -16)
	bm.add_theme_constant_override("margin_right", -16)
	bm.mouse_filter = Control.MOUSE_FILTER_PASS
	_panchina = ScrollContainer.new()
	_panchina.name = "StrisciaSotto"
	_panchina.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_panchina.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	_panchina.custom_minimum_size.y = Carta.H + 10
	_panchina.scroll_deadzone = 6
	_panchina.mouse_filter = Control.MOUSE_FILTER_PASS
	_panchina.set_meta("guida", "panchina")
	var riga := U.hbox(6)
	riga.add_child(U.spazio(0, 10))
	_carte_panchina = []
	for x: Variant in sotto:
		var box := Control.new()
		box.custom_minimum_size = Vector2(Carta.W, Carta.H + 8)
		box.mouse_filter = Control.MOUSE_FILTER_PASS
		var carta: MenuCarta
		if _striscia == "titolari": # in partita, vista Panchina: sotto ci sono i titolari col ruolo del loro posto
			carta = _carta(c.player(s.lineup[int(x)]), F[int(x)][0], sp, F)
		else:
			carta = _carta(x, "", sp, F)
		carta.position = Vector2(0, 3)
		carta.in_panchina = true
		carta.set_meta("clip", _panchina)
		_carte_panchina.append(carta)
		box.add_child(carta)
		riga.add_child(box)
	if sotto.is_empty() and _striscia == "tribuna":
		var vuota := U.testo("Nessuna riserva: i giocatori nuovi arrivano qui quando la panchina è piena.", 11.5, T.DIM, T.PESO_MEDIO)
		vuota.custom_minimum_size = Vector2(320, Carta.H)
		vuota.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		vuota.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		riga.add_child(vuota)
	riga.add_child(U.spazio(0, 10))
	_panchina.add_child(riga)
	bm.add_child(_panchina)
	corpo.add_child(bm)
	_rimetti_panchina.call_deferred(_scorri_panchina)
	if _griglia != null:
		_rimetti_griglia.call_deferred(_scorri_griglia)
	if in_partita:
		var torna := U.bottone("Torna alla partita", "BtnVai", _torna_alla_partita, TASTO_TORNA)
		torna.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		corpo.add_child(torna)
	# arg {"menu": "istr"} o "istr/spinta" (prove): istruzioni del giocatore scelto
	if sp != null and (_menu == "istr" or _menu.begins_with("istr/")):
		_menu = "istr:%d" % int(sp.id) + ("" if _menu == "istr" else ":" + _menu.get_slice("/", 1))
	_mostra_menu(_menu if sp == null or _menu.begins_with("istr:") else "")
	_mostra_statistiche()


func _torna_alla_partita() -> void:
	if U.al_tocco.is_valid():
		U.al_tocco.call()
	chiusa.emit()


func torna_indietro() -> void:
	if in_partita:
		_torna_alla_partita()
	else:
		super.torna_indietro()


# in partita non si va in altre schermate (la partita resta sotto)
func vai(nome: String, a: Variant = null) -> void:
	if in_partita:
		return
	if _manca_qualcuno():
		return
	super.vai(nome, a)


## posto vuoto in campo (Luis 2026-12-11: "non si può uscire dalla rosa finché non ci sono tutti i giocatori"):
## avvisa, fa lampeggiare il posto e ritorna true
func _manca_qualcuno() -> bool:
	var c := carriera()
	if c == null or not c.has_method("postiVuoti") or c.postiVuoti().is_empty():
		return false
	toast("Manca un giocatore in campo: tocca il posto vuoto e scegli chi ci gioca")
	for vu: Variant in _vuoti.values():
		if is_instance_valid(vu):
			var tw := (vu as Control).create_tween()
			tw.tween_property(vu, "self_modulate", Color(1.8, 1.8, 1.8), 0.12)
			tw.tween_property(vu, "self_modulate", Color.WHITE, 0.25)
	return true


## stato della carta in partita: "uscito", "espulso" o ""
func _stato_partita(id: Variant) -> String:
	if not in_partita:
		return ""
	if cambi.espulso(id):
		return "espulso"
	if cambi.uscito(id):
		return "uscito"
	return ""


func _carta(p: Dictionary, slot_pos: String, sp: Variant, F: Array) -> MenuCarta:
	var carta := Carta.new()
	carta.imposta(p, slot_pos, MenuFaccia.svg_tondo(D.look_of(p), _colori[0], _colori[1], MenuFaccia.fondo_di(_k1)), _delta(p, sp, F))
	carta.ritratto = {"look": D.look_of(p), "maglia": _colori[0], "colletto": _colori[1], "fondo": MenuFaccia.fondo_di(_k1)}
	carta.segna(sel == p.id, tgt == p.id, just is Array and (just as Array).has(p.id))
	if _illuminato(p): # dalle Riserve: da toccare per scegliere chi sostituire
		carta.illuminata = true
		carta.set_process(true)
	# energia solo in partita (Rosa della pausa): fuori tutti sono sempre al 100% (Luis 2026-12-17)
	carta.fisico(carriera().infortunio(p.id), cambi.energia(p.id) if in_partita else -1)
	carta.in_partita(_stato_partita(p.id))
	carta.toccata.connect(_tocca_carta)
	carta.trascinabile = true
	carta.set_meta("slot", slot_pos)
	carta.presa.connect(_prendi)
	carta.trascinata.connect(_trascina)
	carta.lasciata.connect(_lascia)
	return carta


# badge sulla carta: quanto cambia la squadra scambiandola col giocatore scelto; si mostra per chi gioca nello
# stesso ruolo e per ogni scambio che migliora (gli scambi assurdi, attaccante in porta, no)
func _delta(p: Dictionary, sp: Variant, F: Array) -> Variant:
	var s := stato()
	if sp == null or p.id == sp.id or not Rosa.can_swap(s.lineup, sp.id, p.id):
		return null
	if _stato_partita(p.id) != "":
		return null
	var d := Rosa.swap_delta(s.lineup, F, sp, p, _rate)
	return d if d > 0 or _ruolo_ora(p, F) == _ruolo_ora(sp, F) else null


func _ruolo_ora(p: Dictionary, F: Array) -> String:
	var i: int = stato().lineup.find(p.id)
	return F[i][0] if i >= 0 else D.ruolo_di(p)


# ruolo e valutazione dove sta adesso (posto in campo o panchina)
func _posto(p: Dictionary, F: Array) -> Dictionary:
	var i: int = stato().lineup.find(p.id)
	if i >= 0:
		return {"role": F[i][0], "o": D.overall_as(p, F[i][0]), "where": D.pos_name(F[i][0])}
	return {"role": D.ruolo_di(p), "o": D.overall(p), "where": "Riserve" if carriera().inTribuna(p.id) else "Panchina"}


func _disponi_carte() -> void:
	var s := stato()
	if s.is_empty() or _campo == null:
		return
	if _tasto_v != null and is_instance_valid(_tasto_v):
		_tasto_v.reset_size()
		_tasto_v.position = Vector2(TASTO_VISTA_MARGINE, _campo.size.y - _tasto_v.size.y - TASTO_VISTA_MARGINE)
	if vista == "panchina":
		_disponi_panchina()
		return
	if vista == "tribuna":
		return
	var L := Rosa.field_layout(C.schema(s.formation), _campo.size.x, _campo.size.y)
	for i in _carte_campo.size():
		var carta: Control = _carte_campo[i]
		if carta == null:
			carta = _vuoti.get(i)
		if carta == null:
			continue
		var pos: Vector2 = L.cards[i]
		carta.position = pos - Vector2(L.w, L.h) / 2.0
		carta.scale = Vector2.ONE * L.scale
	_campo.set_meta("scala", L.scale)


func _rimetti_panchina(x: int) -> void:
	if _panchina != null and is_instance_valid(_panchina):
		await get_tree().process_frame
		if is_instance_valid(_panchina):
			_panchina.scroll_horizontal = x


func _rimetti_griglia(y: int) -> void:
	if _griglia != null and is_instance_valid(_griglia):
		await get_tree().process_frame
		if is_instance_valid(_griglia):
			_griglia.scroll_vertical = y


# ---------------------------------------------------------------- viste: titolari, panchina, tribuna (Luis 2026-12-04)
## viste del tasto: in partita solo Titolari e Panchina (dalla tribuna non entra nessuno); come il web solo il campo
func _viste() -> Array:
	if in_partita:
		return ["titolari", "panchina"]
	return VISTE if carriera() != null and carriera().rosaInfinita else ["titolari"]


## tasto in basso a sinistra del campo: la vista dove porta (dalla Rosa "Riserve", dalle Riserve "Rosa"); toccato ci va
func _tasto_vista() -> Button:
	var v := _viste()
	var dopo: String = v[(v.find(vista) + 1) % v.size()]
	var b := U.bottone("⇄  " + Lingua.t(VISTE_NOMI[dopo]), "BtnFantasma", _cambia_vista, TASTO_VISTA_H)
	b.name = "TastoVista"
	b.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING # largo quanto il testo (col taglio sarebbe largo 0)
	b.set_meta("guida", "vista")
	b.z_index = 3 # sopra le carte
	b.add_theme_font_size_override("font_size", 13)
	b.add_theme_font_override("font", T.font(T.PESO_NERO))
	var fondo := T.stile(Color(0.04, 0.07, 0.12, 0.92), 18, T.GOLD, 1, Vector4(14, 0, 14, 0))
	for st: String in ["normal", "hover", "pressed", "focus"]:
		b.add_theme_stylebox_override(st, fondo)
	for k: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
		b.add_theme_color_override(k, T.GOLD)
	return b


func _cambia_vista() -> void:
	var v := _viste()
	vista = v[(v.find(vista) + 1) % v.size()]
	_scorri_panchina = 0
	_scorri_griglia = 0
	ridisegna()


## titolo in alto nelle viste Panchina e Tribuna: nome, quanti e una riga di spiegazione
func _titolo_griglia(nome: String, conta: String, spiega: String) -> void:
	var v := U.vbox(0)
	v.name = "TitoloVista"
	v.position = Vector2(14, 6)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var h := U.hbox(6)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(U.testo(nome, 13, T.GOLD, T.PESO_NERO))
	h.add_child(U.testo(conta, 13, T.TXT, T.PESO_NERO))
	v.add_child(h)
	v.add_child(U.testo(spiega, 11, T.DIM, T.PESO_MEDIO))
	_campo.add_child(v)


## vista Panchina: le carte dei convocati nei posti della panchina (disposti in _disponi_panchina)
func _costruisci_panchina(c: Object, sp: Variant, F: Array) -> void:
	var pan: Array = Rosa.bench_order(c.bench())
	if in_partita:
		_titolo_griglia("PANCHINA", str(pan.size()), "Trascina uno della panchina su un titolare per il cambio.")
	else:
		_titolo_griglia("PANCHINA", "%d/%d" % [pan.size(), c.PANCHINA_MAX], "I convocati: solo loro possono entrare in partita.")
	for p: Dictionary in pan:
		var carta := _carta(p, "", sp, F)
		_campo.add_child(carta)
		_carte_griglia.append(carta)


func _disponi_panchina() -> void:
	var c := carriera()
	var n := _carte_griglia.size() if in_partita else maxi(c.PANCHINA_MAX, _carte_griglia.size())
	n = maxi(n, 1)
	var cols := GRIGLIA_COLONNE
	var righe := int(ceil(float(n) / cols))
	var w := _campo.size.x
	var h := _campo.size.y
	var sc := minf(GRIGLIA_SCALA_MAX, (w - 24.0 - GRIGLIA_GAP * (cols - 1)) / cols / Carta.W)
	sc = minf(sc, (h - GRIGLIA_SOPRA - SPAZIO_TASTO - GRIGLIA_GAP * (righe - 1)) / righe / Carta.H)
	sc = maxf(sc, 0.5)
	var cw := Carta.W * sc
	var ch := Carta.H * sc
	var x0 := (w - (cw * cols + GRIGLIA_GAP * (cols - 1))) / 2.0
	_posti_panchina = []
	for i in n:
		_posti_panchina.append(Rect2(x0 + (i % cols) * (cw + GRIGLIA_GAP), GRIGLIA_SOPRA + (i / cols) * (ch + GRIGLIA_GAP), cw, ch))
	for k in _carte_griglia.size():
		var carta: Control = _carte_griglia[k]
		carta.position = (_posti_panchina[k] as Rect2).position
		carta.scale = Vector2.ONE * sc
	_campo.queue_redraw()


## vista Tribuna: tutte le altre carte del club in una griglia che scorre in su e in giù
func _costruisci_tribuna(c: Object, sp: Variant, F: Array) -> void:
	var trib: Array = Rosa.bench_order(c.tribuna())
	_titolo_griglia("RISERVE", str(trib.size()), "Tocca un giocatore e aggiungilo alla rosa.")
	_griglia = ScrollContainer.new()
	_griglia.name = "Tribuna"
	_griglia.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_griglia.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	_griglia.scroll_deadzone = 6
	_griglia.mouse_filter = Control.MOUSE_FILTER_PASS
	_griglia.set_anchors_preset(Control.PRESET_FULL_RECT)
	_griglia.offset_top = GRIGLIA_SOPRA - 4.0
	var m := MarginContainer.new()
	m.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	m.mouse_filter = Control.MOUSE_FILTER_PASS
	m.add_theme_constant_override("margin_top", 4)
	m.add_theme_constant_override("margin_bottom", int(SPAZIO_TASTO))
	var g := GridContainer.new()
	g.columns = GRIGLIA_COLONNE
	g.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	g.mouse_filter = Control.MOUSE_FILTER_PASS
	g.add_theme_constant_override("h_separation", int(GRIGLIA_GAP))
	g.add_theme_constant_override("v_separation", int(GRIGLIA_GAP))
	for p: Dictionary in trib:
		var box := Control.new()
		box.custom_minimum_size = Vector2(Carta.W, Carta.H) * TRIBUNA_SCALA
		box.mouse_filter = Control.MOUSE_FILTER_PASS
		var carta := _carta(p, "", sp, F)
		carta.scale = Vector2.ONE * TRIBUNA_SCALA
		carta.in_griglia = true
		carta.set_meta("clip", _griglia)
		box.add_child(carta)
		g.add_child(box)
		_carte_griglia.append(carta)
	m.add_child(g)
	_griglia.add_child(m)
	_campo.add_child(_griglia)
	if trib.is_empty():
		var vuota := U.paragrafo("Nessuna riserva: i giocatori nuovi arrivano qui quando la panchina è piena.", 12.5)
		vuota.set_anchors_preset(Control.PRESET_FULL_RECT)
		vuota.offset_left = 36
		vuota.offset_right = -36
		vuota.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		vuota.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		vuota.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_campo.add_child(vuota)


## tasto "In panchina" o trascinata nel vuoto della panchina: dalla tribuna ai convocati
func _convoca(id: Variant) -> void:
	var c := carriera()
	var err: String = c.convoca(id)
	if err != "":
		toast(err)
		_aggiorna()
		return
	just = [id]
	toast(Lingua.t("%s convocato in panchina") % str(c.player(id).name))
	_aggiorna()


## tasto "In tribuna" o trascinata nel vuoto della tribuna: tolto dai convocati
func _in_tribuna(id: Variant) -> void:
	var c := carriera()
	if c.mandaInTribuna(id):
		just = [id]
		toast(Lingua.t("%s va tra le riserve") % str(c.player(id).name))
	_aggiorna()


# ---------------------------------------------------------------- posto vuoto (Luis 2026-12-11)
## "Alle riserve" nel pannello di un titolare: va tra le riserve e il suo posto resta vuoto
func _alle_riserve(id: Variant) -> void:
	var c := carriera()
	var nome := str(c.player(id).name) if c.player(id) != null else "?"
	var err: String = c.mandaAlleRiserve(id)
	if err != "":
		toast(err)
		return
	sel = null
	tgt = null
	just = null
	toast(Lingua.t("%s va tra le riserve: tocca il posto vuoto e scegli chi ci gioca") % nome)
	_aggiorna()


## riquadro del posto vuoto in campo: bordo giallo, + e il ruolo; toccato apre chi ci può giocare
func _posto_vuoto(i: int, ruolo: String) -> Control:
	var b := Button.new()
	b.name = "PostoVuoto%d" % i
	b.focus_mode = Control.FOCUS_NONE
	b.size = Vector2(Carta.W, Carta.H)
	b.custom_minimum_size = Vector2(Carta.W, Carta.H)
	var st := T.stile(Color(0.04, 0.07, 0.12, 0.72), 10, T.GOLD, 2, Vector4.ZERO)
	for k: String in ["normal", "hover", "pressed", "focus"]:
		b.add_theme_stylebox_override(k, st)
	b.pressed.connect(_apri_posto.bind(i))
	b.set_meta("guida", "posto_vuoto")
	var v := U.vbox(0)
	v.set_anchors_preset(Control.PRESET_FULL_RECT)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var piu := U.testo("+", 28, T.GOLD, T.PESO_NERO, HORIZONTAL_ALIGNMENT_CENTER)
	var r := U.testo(Lingua.t(ruolo), 12, T.TXT, T.PESO_NERO, HORIZONTAL_ALIGNMENT_CENTER)
	for l: Label in [piu, r]:
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		v.add_child(l)
	b.add_child(v)
	var tw := b.create_tween().set_loops()
	tw.tween_property(b, "modulate:a", 0.6, VUOTO_RESPIRO).set_trans(Tween.TRANS_SINE)
	tw.tween_property(b, "modulate:a", 1.0, VUOTO_RESPIRO).set_trans(Tween.TRANS_SINE)
	return b


## posto vuoto toccato: con una riserva già scelta ("Aggiungi") la mette lì, altrimenti apre la lista
func _apri_posto(i: int) -> void:
	if U.al_tocco.is_valid():
		U.al_tocco.call()
	if da_riserve != null:
		var id: Variant = da_riserve
		da_riserve = null
		_riempi_posto(i, str(id))
		return
	sel = null
	tgt = null
	_apri_menu("posto:%d" % i)


func _riempi_posto(i: int, id: String) -> void:
	if id == "" or not id.is_valid_int():
		return
	var c := carriera()
	var err: String = c.riempiPosto(i, int(id))
	_menu = ""
	if err != "":
		toast(err)
	else:
		just = [int(id)]
		toast(Lingua.t("%s entra come %s") % [str(c.player(int(id)).name), Lingua.t(D.pos_name(c.ruoliPosti()[i]))])
	_aggiorna()


# campo: strisce, sfumatura verde scura, righe bianche leggere (.field e .fl del web)
func _disegna_campo() -> void:
	var w := _campo.size.x
	var h := _campo.size.y
	var sb := T.stile(Color("#0b2419"), 16, T.LINE, 1, Vector4.ZERO)
	_campo.draw_style_box(sb, Rect2(0, 0, w, h))
	var a := Color("#123526")
	_campo.draw_polygon(PackedVector2Array([Vector2(2, 2), Vector2(w - 2, 2), Vector2(w - 2, h * 0.7), Vector2(2, h * 0.7)]),
		PackedColorArray([a, a, Color(a, 0), Color(a, 0)]))
	var passo := h * 0.22
	var y := 0.0
	while y < h - 2.0:
		_campo.draw_rect(Rect2(2, maxf(2.0, y), w - 4, minf(passo * 0.5, h - 2.0 - y)), Color(1, 1, 1, 0.027))
		y += passo
	var r := Rect2(6, 6, w - 12, h - 12)
	var linee := T.stile(Color(0, 0, 0, 0), 6, RIGA_CAMPO, 1, Vector4.ZERO)
	linee.draw_center = false
	linee.set_border_width_all(2)
	_campo.draw_style_box(linee, r)
	_campo.draw_line(Vector2(r.position.x, h / 2.0), Vector2(r.end.x, h / 2.0), RIGA_CAMPO, 1.5, true)
	_campo.draw_arc(Vector2(w / 2.0, h / 2.0), 38.0, 0.0, TAU, 48, RIGA_CAMPO, 1.5, true)
	var bw := r.size.x * 0.52
	var bh := r.size.y * 0.12
	var bx := r.position.x + r.size.x * 0.24
	_campo.draw_polyline(PackedVector2Array([Vector2(bx, r.position.y), Vector2(bx, r.position.y + bh), Vector2(bx + bw, r.position.y + bh), Vector2(bx + bw, r.position.y)]), RIGA_CAMPO, 1.5, true)
	_campo.draw_polyline(PackedVector2Array([Vector2(bx, r.end.y), Vector2(bx, r.end.y - bh), Vector2(bx + bw, r.end.y - bh), Vector2(bx + bw, r.end.y)]), RIGA_CAMPO, 1.5, true)
	if vista == "panchina": # posti liberi della panchina: riquadro tenue con un + (ci si trascina uno della tribuna)
		for k in range(_carte_griglia.size(), _posti_panchina.size()):
			var pr: Rect2 = _posti_panchina[k]
			var vuoto := T.stile(Color(0, 0, 0, 0.18), 12, POSTO_VUOTO, 1, Vector4.ZERO)
			_campo.draw_style_box(vuoto, pr)
			var c := pr.get_center()
			var l := minf(pr.size.x, pr.size.y) * 0.14
			_campo.draw_line(c - Vector2(l, 0), c + Vector2(l, 0), POSTO_VUOTO, 2.0, true)
			_campo.draw_line(c - Vector2(0, l), c + Vector2(0, l), POSTO_VUOTO, 2.0, true)


# ---------------------------------------------------------------- tocchi
## tocco su una carta: la sceglie (pannello del giocatore) o, se era già scelta, la toglie. Gli scambi si trascinano.
func _tocca_carta(id: Variant) -> void:
	if U.al_tocco.is_valid():
		U.al_tocco.call()
	if _vietato_toast(id):
		return
	if da_riserve != null: # dalle Riserve: il giocatore toccato è chi sostituire (confronto e Sostituisci)
		if id != da_riserve:
			sel = da_riserve
			tgt = null if tgt == id else id
			just = null
			_aggiorna()
		return
	sel = null if sel == id else id
	tgt = null
	just = null
	_aggiorna()


## espulso o già uscito (in partita): avvisa e ritorna true
func _vietato_toast(id: Variant) -> bool:
	var vietato := _stato_partita(id)
	if vietato == "":
		return false
	var c := carriera()
	var nome: String = c.player(id).name if c.player(id) != null else "?"
	toast((Lingua.t("%s è espulso: non si può cambiare") if vietato == "espulso" else Lingua.t("%s è già uscito: non può rientrare")) % nome)
	return true


## percorso a tocchi (MenuRosa.pick_card: scegli, confronto, scambia); lo usano le prove e i controlli
func _tocca(id: Variant) -> void:
	if U.al_tocco.is_valid():
		U.al_tocco.call()
	if _vietato_toast(id):
		return
	var c := carriera()
	var nuovo := Rosa.pick_card({"sel": sel, "tgt": tgt}, stato().lineup, id, func(x: Variant) -> bool: return c.player(x) != null)
	if nuovo.swap != null:
		_scambia_con(nuovo.swap[0], nuovo.swap[1])
		return
	sel = nuovo.sel
	tgt = nuovo.tgt
	just = nuovo.just
	_aggiorna()


## scambia a e b (titolare con panchina o due titolari) con le regole di sempre: cambi della partita, campione
## sempre in campo fuori partita, infortunati fuori. Ritorna true se li ha scambiati.
func _scambia_con(a: Variant, b: Variant) -> bool:
	var c := carriera()
	var s := stato()
	sel = null
	tgt = null
	just = null
	if a == b or c.player(a) == null or c.player(b) == null:
		_aggiorna()
		return false
	if _vietato_toast(a) or _vietato_toast(b):
		return false
	if not s.lineup.has(a) and not s.lineup.has(b): # due riserve: panchina ⇄ tribuna (fuori partita)
		if not in_partita and c.scambiaRiserve(a, b):
			just = [a, b]
			_aggiorna()
			return true
		toast("Trascinalo su uno della panchina" if c.inTribuna(a) and c.inTribuna(b) else "Trascinalo su un giocatore in campo")
		_aggiorna()
		return false
	if c.inTribuna(a) or c.inTribuna(b): # dalla tribuna non si entra in campo: prima la panchina
		toast("Dalle riserve si entra in campo con Aggiungi alla rosa")
		_aggiorna()
		return false
	if in_partita:
		var err: String = cambi.errore_scambio(s.lineup, a, b, func(x: Variant) -> String: return str(c.player(x).name))
		if err != "":
			toast(err)
			return false
	if not in_partita and c.campioneInPanchina(a, b):
		toast(Lingua.t("%s è il tuo campione: resta sempre in campo") % c.campione().name)
		return false
	if c.entraInfortunato(a, b):
		var chi: Variant = b if s.lineup.has(a) else a
		toast(Lingua.t("%s è infortunato: non può giocare (ancora %d)") % [c.player(chi).name, c.infortunio(chi)])
		return false
	var prima: Array = s.lineup.duplicate()
	c.swap(a, b, in_partita)
	if in_partita and stato().lineup != prima:
		cambi.registra(prima, a, b)
		_pillola_cambi()
	just = [a, b]
	_aggiorna()
	return true


# ---------------------------------------------------------------- trascinamento
## carta presa col dito: copia che segue il dito, originale sbiadita, badge dello scambio su tutte le altre
func _prendi(id: Variant, pos: Vector2) -> void:
	_lascia_fantasma()
	var c := carriera()
	var p: Variant = c.player(id)
	var carta := _carta_di(id)
	if p == null or carta == null:
		return
	if _vietato_toast(id):
		return
	if U.al_tocco.is_valid():
		U.al_tocco.call()
	var F: Array = C.schema_ruoli(stato().formation)
	var f := Carta.new()
	f.imposta(p, str(carta.get_meta("slot", "")), carta.faccia_svg, null)
	f.ritratto = carta.ritratto
	f.fisico(carta.infortunio, carta.energia)
	f.segna(true, false, false)
	f.mouse_filter = Control.MOUSE_FILTER_IGNORE
	f.top_level = true
	f.z_index = 100
	f.scale = carta.get_global_transform().get_scale() * FANTASMA_K
	add_child(f)
	_fantasma = f
	_presa = carta
	carta.modulate.a = PRESA_ALFA
	for k: Control in _tutte_le_carte():
		if k != carta:
			k.delta = _delta(c.player(k.id), p, F)
			k.queue_redraw()
	_trascina(id, pos)


func _trascina(_id: Variant, pos: Vector2) -> void:
	if _fantasma == null or not is_instance_valid(_fantasma):
		return
	# la copia sta sopra il dito (non sotto: il dito la coprirebbe)
	_fantasma.global_position = pos - Vector2(Carta.W * _fantasma.scale.x / 2.0, Carta.H * _fantasma.scale.y + FANTASMA_SU)
	var t := _carta_sotto(pos)
	if t == _sotto:
		return
	if _sotto != null and is_instance_valid(_sotto):
		_sotto.segna(false, false, false)
	_sotto = t
	if t != null:
		t.segna(false, true, false)


func _lascia(id: Variant, pos: Vector2) -> void:
	var t := _carta_sotto(pos)
	var dove := _zona(pos)
	_lascia_fantasma()
	var c := carriera()
	if t != null:
		_scambia_con(id, t.id)
	elif dove == "panchina" and c.inTribuna(id) and not in_partita: # nel vuoto della panchina: convocato
		_convoca(id)
	elif dove == "tribuna" and c.inPanchina(id) and not in_partita: # nel vuoto della tribuna: non convocato
		_in_tribuna(id)
	else:
		_aggiorna() # niente sotto il dito: tutto torna com'era


func _lascia_fantasma() -> void:
	if _fantasma != null and is_instance_valid(_fantasma):
		_fantasma.queue_free()
	_fantasma = null
	if _presa != null and is_instance_valid(_presa):
		_presa.modulate.a = 1.0
	_presa = null
	_sotto = null


func _tutte_le_carte() -> Array:
	var out: Array = []
	for k: Variant in _carte_campo + _carte_griglia + _carte_panchina:
		if k != null and is_instance_valid(k):
			out.append(k)
	return out


func _carta_di(id: Variant) -> Control:
	for k: Control in _tutte_le_carte():
		if k.id == id:
			return k
	return null


## carta sotto il punto pos dello schermo (non quella presa); nelle liste che scorrono (panchina in basso, tribuna)
## solo dentro la parte che si vede
func _carta_sotto(pos: Vector2) -> Control:
	for k: Control in _tutte_le_carte():
		if k == _presa or not k.get_global_rect().has_point(pos):
			continue
		var clip: Variant = k.get_meta("clip") if k.has_meta("clip") else null
		if clip != null and (not is_instance_valid(clip) or not (clip as Control).get_global_rect().has_point(pos)):
			continue
		return k
	return null


## dove cade il dito lasciando una carta nel vuoto: "panchina", "tribuna" o "" (nelle viste Panchina e Tribuna il
## campo è una lista e la striscia in basso l'altra)
func _zona(pos: Vector2) -> String:
	var nel_campo := _campo != null and is_instance_valid(_campo) and _campo.get_global_rect().has_point(pos)
	var nella_striscia := _panchina != null and is_instance_valid(_panchina) and _panchina.get_global_rect().has_point(pos)
	if vista == "panchina":
		return "panchina" if nel_campo else ("tribuna" if nella_striscia and _striscia == "tribuna" else "")
	if vista == "tribuna":
		return "tribuna" if nel_campo else ("panchina" if nella_striscia else "")
	return ""


func _aggiorna() -> void:
	_scorri_panchina = _panchina.scroll_horizontal if _panchina != null and is_instance_valid(_panchina) else 0
	_scorri_griglia = _griglia.scroll_vertical if _griglia != null and is_instance_valid(_griglia) else 0
	ridisegna()


func _scambia() -> void:
	if sel != null and tgt != null:
		_tocca(tgt)


func _chiudi() -> void:
	sel = null
	tgt = null
	just = null
	da_riserve = null
	_aggiorna()


# ---------------------------------------------------------------- dalle riserve alla rosa (Luis 2026-12-09)
## "Aggiungi alla rosa" nel pannello di una riserva: torna la Rosa, coi giocatori da toccare illuminati
func _aggiungi_alla_rosa(id: Variant) -> void:
	da_riserve = id
	sel = id
	tgt = null
	just = null
	vista = "titolari"
	_scorri_panchina = 0
	_aggiorna()


## mentre si sceglie chi sostituire: titolari e panchina si illuminano (non il campione, che resta in campo)
func _illuminato(p: Dictionary) -> bool:
	if da_riserve == null or p.id == da_riserve:
		return false
	var c := carriera()
	var ch: Variant = c.campione()
	return (stato().lineup.has(p.id) or c.inPanchina(p.id)) and (ch == null or ch.id != p.id)


## tasto Sostituisci del confronto: la riserva prende il posto del giocatore toccato
func _sostituisci() -> void:
	var c := carriera()
	var r: Variant = da_riserve
	var chi: Variant = tgt
	if r == null or chi == null:
		return
	var err: String = c.sostituisciConRiserva(r, chi)
	if err != "":
		toast(err)
		return
	toast(Lingua.t("%s entra, %s va tra le riserve") % [str(c.player(r).name), str(c.player(chi).name)])
	da_riserve = null
	sel = null
	tgt = null
	just = [r, chi]
	_aggiorna()


func _in_panchina_da_riserve(id: Variant) -> void:
	da_riserve = null
	sel = null
	_convoca(id)


## pannello in alto mentre si sceglie chi sostituire: la riserva, la scritta e Annulla (o In panchina se c'è posto)
func _scegli_chi_sostituire(p: Dictionary) -> Control:
	var c := carriera()
	var pann := U.pannello("PannelloRosa")
	pann.name = "SceltaSostituto"
	var v := U.vbox(6)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	pann.add_child(v)
	var testa := U.hbox(9)
	testa.add_child(MenuFaccia.nuovo(D.look_of(p), _colori[0], _colori[1], 40, _k1))
	var nm := U.vbox(2)
	nm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	nm.add_child(U.corto(str(p.name), 16, T.TXT, T.PESO_NERO))
	nm.add_child(U.testo(D.ruolo_testo(p), 11.5, T.DIM, T.PESO_MEDIO))
	testa.add_child(nm)
	testa.add_child(U.valutazione(D.overall(p), D.ovr_cls(D.overall(p))))
	v.add_child(testa)
	var spiega := U.paragrafo("Tocca il giocatore della rosa da sostituire: vedrai il confronto.", 12.5, T.GOLD, T.PESO_FORTE)
	v.add_child(spiega)
	var bt := U.hbox(8)
	var ann := U.bottone("Annulla", "BtnFantasma", _chiudi, 44)
	ann.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bt.add_child(ann)
	if c.panchinaIds().size() < c.PANCHINA_MAX: # posto libero in panchina: ci va senza togliere nessuno
		var pan := U.bottone("In panchina", "BtnFantasma", _in_panchina_da_riserve.bind(p.id), 44)
		pan.name = "TastoInPanchina"
		pan.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		bt.add_child(pan)
	v.add_child(bt)
	return pann


func _formazione(f: String) -> void:
	_menu = ""
	if f == stato().formation or not C.FORMATIONS.has(f):
		_chiudi()
		return
	var c := carriera()
	if in_partita: # gli stessi 11 nei posti nuovi: nessuno entra dalla panchina
		var s := stato()
		s.lineup = cambi.formazione_stessi_11(C.schema(f), s.lineup, func(id: Variant, r: String) -> int: return D.overall_as(c.player(id), r), c.ruoliPosti(f))
		s.formation = f
		salva()
		_chiudi()
		return
	stato().formation = f
	c.autoLineup()
	salva()
	_chiudi()


## "Scarta" (pacchetti, Luis 2026-12-01: "i giocatori poi si possono solo scartare per crediti"): il primo tocco
## chiede conferma (il tasto diventa "Conferma"), il secondo scarta e dà i crediti secondo il livello
var _scarta_id: Variant = null


func _scarta(id: int) -> void:
	if _scarta_id != id:
		_scarta_id = id
		ridisegna()
		return
	_scarta_id = null
	var c := carriera()
	var p: Variant = c.player(id)
	var cr: int = Pacchetti.scarto(c, p) if p != null else 0
	var err := Pacchetti.scarta(c, id)
	if err != "":
		toast(err)
		return
	sel = null
	toast(Lingua.t("Scartato: +%d crediti") % cr)


## "Cerca acquirenti" (mercato con le squadre, nascosto finché Pacchetti.MERCATO_VISIBILE è falso): il giocatore va in lista e alla giornata dopo arriva un'offerta
## (Mercato → Offerte); toccato di nuovo, esce dalla lista
func _cerca_acquirenti(id: int) -> void:
	var s := stato()
	var ora := Mercato.cerca_acquirenti(carriera(), id, not Mercato.in_vendita(s, id))
	toast(Lingua.t("In vendita: dopo la prossima partita arriva un'offerta") if ora else Lingua.t("Tolto dalla vendita"))


# ---------------------------------------------------------------- pannelli in alto
func _controlli() -> Control:
	var s := stato()
	var c := carriera()
	var v := U.vbox(10)
	var g := U.griglia(3, 6, 6)
	for t: Array in [["Formazione", str(s.formation), "formazione"], ["Attacco", Stili.CORTI[c.stileAtt()], "attacco"], ["Difesa", Stili.CORTI[c.stileDif()], "difesa"]]:
		var tb := Scelte.tasto(t[0], t[1], _apri_menu.bind(t[2]))
		tb.set_meta("guida", t[2])   # guida dei menu (guida.gd)
		g.add_child(tb)
	v.add_child(g)
	var forza := U.bb(Lingua.t("[font_size=13]Forza squadra [/font_size][font_size=20][color=#ffd93d][b]%d[/b][/color][/font_size]") % int(c.myRating()), 13, T.DIM)
	forza.autowrap_mode = TextServer.AUTOWRAP_OFF
	forza.fit_content = true
	forza.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	forza.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var riga_forza := U.hbox(8)
	riga_forza.add_child(forza)
	var pz := U.bottone("Calci piazzati  ▾", "BtnFantasma", _apri_menu.bind("piazzati"), 32)
	pz.add_theme_font_size_override("font_size", 13)
	pz.custom_minimum_size.x = 150
	pz.set_meta("guida", "piazzati")
	riga_forza.add_child(pz)
	v.add_child(riga_forza)
	if not in_partita: # 5 formazioni salvate con tattiche e istruzioni (Luis 2026-11-28)
		var sl := U.bottone("Formazioni salvate  ▾", "BtnFantasma", _apri_menu.bind("slot"), 32)
		sl.name = "TastoSlot"
		sl.set_meta("guida", "slot")
		# scritta gialla e marcata, ben leggibile (Luis 2026-12-02)
		sl.add_theme_font_size_override("font_size", 14)
		sl.add_theme_font_override("font", T.font(T.PESO_NERO))
		for k: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
			sl.add_theme_color_override(k, T.GOLD)
		sl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		v.add_child(sl)
	if in_partita:
		v.add_child(U.paragrafo(Lingua.t("Trascina uno della panchina su un titolare per il cambio: restano %d cambi su %d.") % [cambi.restano(), cambi.MAX_CAMBI], 12.5))
	else:
		v.add_child(U.paragrafo("Tocca un giocatore per vederlo, trascinalo su un altro per scambiarli.", 12.5))
	return v


# ---------------------------------------------------------------- menu a comparsa (formazione, attacco, difesa)
func _apri_menu(quale: String) -> void:
	_menu = quale
	_mostra_menu(quale)


func _chiudi_menu() -> void:
	_menu = ""
	_mostra_menu("")


func _mostra_menu(quale: String) -> void:
	if _velo != null and is_instance_valid(_velo):
		_velo.queue_free()
	_velo = null
	if quale == "":
		return
	var c := carriera()
	var voci: Array = []
	var titolo_menu := ""
	var scelto := ""
	var sopra: Control = null # zone del giocatore in testa al menu delle istruzioni
	if quale == "piazzati": # le 5 scelte, ognuna con chi batte adesso
		titolo_menu = "Calci piazzati"
		for k: String in D.Car.PIAZZATI:
			voci.append({"id": k, "nome": PIAZZATI_NOMI[k], "spiega": _piazzato_ora(k)})
	elif quale == "slot": # le 5 formazioni salvate
		titolo_menu = "Formazioni salvate"
		for k in D.Car.SLOT_FORMAZIONI:
			var t: String = c.testoSlot(k)
			voci.append({"id": str(k), "nome": Lingua.t("Formazione %d") % (k + 1), "spiega": t if t != "" else Lingua.t("Vuota: tocca per salvarci la squadra di adesso.")})
	elif quale.begins_with("slot:"): # usa o salva lo slot
		var k := int(quale.get_slice(":", 1))
		titolo_menu = Lingua.t("Formazione %d") % (k + 1)
		var t: String = c.testoSlot(k)
		if t != "":
			voci.append({"id": "carica", "nome": "Usa questa formazione", "spiega": t + Lingua.t(", con titolari, istruzioni e calci piazzati.")})
		voci.append({"id": "salva", "nome": "Salva qui la squadra di adesso", "spiega": "%s · %s · %s%s" % [str(stato().formation),
			Stili.CORTI[c.stileAtt()], Stili.CORTI[c.stileDif()], " (prende il posto di quella salvata)" if t != "" else ""]})
	elif quale.begins_with("istr:"): # istruzioni del posto del titolare scelto (Luis 2026-11-28, sim/istruzioni.gd)
		var pz := quale.split(":")
		var g: Variant = c.player(int(pz[1]))
		var ruolo := _ruolo_istr(g)
		if pz.size() == 2: # le istruzioni del suo ruolo, ognuna con la scelta attuale
			titolo_menu = Lingua.t("Istruzioni del posto · %s") % D.pos_name(ruolo) # valgono per chi gioca lì
			if not Istr.Compiti.del_ruolo(ruolo).is_empty(): # il compito in cima (Luis 2026-12-06, i ruoli di FC)
				voci.append(_voce_compito(c.istruzioni(g.id), ruolo))
			# con la palla, fase offensiva e fase difensiva vengono dal compito (Luis 2026-12-12 e 2026-12-22: "un solo
			# tasto per scegliere il tipo di giocatore"); il portiere, senza compiti, tiene le sue tre istruzioni
			if Istr.Compiti.del_ruolo(ruolo).is_empty():
				for k: String in Istr.del_ruolo(ruolo):
					var ora := Istr.di(c.istruzioni(g.id), k)
					voci.append({"id": k, "nome": "%s: %s" % [Lingua.t(Istr.nome(k)), Lingua.t(Istr.nome_scelta(k, ora))], "spiega": Istr.scelte(k)[Istr.verso(c.istruzioni(g.id), k) + 1][2]})
			sopra = _zone_testa(g, ruolo, c.istruzioni(g.id))
		elif pz[2] == Istr.Compiti.CHIAVE and pz.size() == 3: # i compiti del ruolo
			titolo_menu = "Compito"
			var ora_c: String = String(c.istruzioni(g.id).get(Istr.Compiti.CHIAVE, ""))
			scelto = ora_c.get_slice("/", 0) if not Istr.Compiti.modo(ruolo, ora_c).is_empty() else "standard"
			voci.append({"id": "standard", "nome": Istr.Compiti.STANDARD, "spiega": _spiega_compito(Istr.Compiti.STANDARD_SPIEGA, ruolo, ""), "righe": 5})
			for cp: Array in Istr.Compiti.del_ruolo(ruolo):
				voci.append({"id": cp[0], "nome": cp[1], "spiega": cp[2]})
		elif pz[2] == Istr.Compiti.CHIAVE: # i modi di un compito, con le zone senza e con la palla
			var cp2 := Istr.Compiti.compito(ruolo, pz[3])
			titolo_menu = str(cp2[1]) if not cp2.is_empty() else "Compito"
			scelto = String(c.istruzioni(g.id).get(Istr.Compiti.CHIAVE, "")).get_slice("/", 1) 				if String(c.istruzioni(g.id).get(Istr.Compiti.CHIAVE, "")).get_slice("/", 0) == pz[3] else ""
			for md: Array in (cp2[3] if not cp2.is_empty() else []):
				var valore := "%s/%s" % [pz[3], md[0]]
				var ist_c := Istr.Compiti.istruzioni(ruolo, valore)
				ist_c[Istr.Compiti.CHIAVE] = valore
				var voce_m := {"id": md[0], "nome": Istr.Compiti.MODI[md[0]], "spiega": _spiega_compito(md[1], ruolo, valore), "righe": 5}
				var z_d := _zone_di(g, ruolo, ist_c, false)
				if not z_d.celle.is_empty(): # il portiere non ha caselle
					voce_m["zone"] = z_d
					voce_m["zone2"] = _zone_di(g, ruolo, ist_c, true)
				voci.append(voce_m)
		else: # le tre scelte di un'istruzione
			var k2 := pz[2]
			titolo_menu = Istr.nome(k2)
			scelto = Istr.di(c.istruzioni(g.id), k2)
			var di_zona := ZoneS.istr_di_zona(k2)
			var di_cond := ZoneS.istr_di_conduzione(k2) # "Con la palla": il campo è la conduzione palla
			for sc: Array in Istr.scelte(k2):
				var voce := {"id": sc[0], "nome": sc[1], "spiega": sc[2]}
				if di_cond:
					var ist_c2: Dictionary = c.istruzioni(g.id).duplicate()
					ist_c2[k2] = sc[0]
					voce["zone"] = _zone_di(g, ruolo, ist_c2, true, true)
				elif di_zona: # come cambiano le caselle con questa scelta (Luis 2026-12-04, le zone di FC)
					var ist: Dictionary = c.istruzioni(g.id).duplicate()
					ist[k2] = sc[0]
					var fase := ZoneS.fase_istr(k2, sc[0])
					if fase == "":
						fase = ZoneS.fase_istr(k2, Istr.scelte(k2)[0][0])
					voce["zone"] = _zone_di(g, ruolo, ist, fase == "a")
				voci.append(voce)
	elif quale.begins_with("posto:"): # posto vuoto: chi ci può giocare (Luis 2026-12-11)
		var i := int(quale.get_slice(":", 1))
		var rp: Array = c.ruoliPosti()
		var ruolo: String = rp[i] if i >= 0 and i < rp.size() else ""
		titolo_menu = Lingua.t("Posto vuoto · %s") % Lingua.t(D.pos_name(ruolo))
		var liv := -1
		for g: Dictionary in c.candidatiPosto(i):
			if int(g.livello) != liv:
				liv = int(g.livello)
				voci.append({"id": "", "sezione": LIVELLI_POSTO[liv]})
			var pg: Dictionary = g.p
			var dove := "Panchina" if c.inPanchina(pg.id) else "Riserve"
			voci.append({"id": str(pg.id), "nome": str(pg.name), "voto": int(g.voto), "bandiera": Nazioni.di(pg),
				"spiega": "%s · %s" % [D.ruolo_testo(pg), Lingua.t(dove)]})
		if voci.is_empty():
			voci.append({"id": "", "sezione": "Nessun giocatore libero: apri un pacchetto o sposta un titolare"})
	elif quale.begins_with("piazzati:"): # chi batte: automatico o uno dei titolari (non il portiere)
		var k := quale.get_slice(":", 1)
		titolo_menu = str(PIAZZATI_NOMI.get(k, k))
		var ora: Variant = c.piazzati().get(k)
		scelto = "auto" if ora == null else str(ora)
		voci.append({"id": "auto", "nome": "Automatico", "spiega": "Batte il più vicino al pallone, come sempre." if k.begins_with("pun") else "Batte il migliore in campo, come sempre."})
		for id: Variant in stato().lineup:
			var g: Variant = c.player(id)
			if g != null and g.pos != "P" and _stato_partita(id) == "":
				voci.append({"id": str(g.id), "nome": str(g.name) + ("  (C)" if g.get("champ", false) else ""), "spiega": "%s · %s" % [D.pos_name(D.ruolo_di(g)), _piazzato_stat(g, k)]})
	match quale:
		"formazione":
			titolo_menu = "Formazione"
			scelto = str(stato().formation)
			for f: String in C.FORMATIONS:
				voci.append({"id": f, "nome": f, "spiega": C.FORMAZIONE_SPIEGA.get(f, ""), "schema": C.schema(f)})
		"attacco", "difesa":
			var att := quale == "attacco"
			titolo_menu = "Stile offensivo" if att else "Stile difensivo"
			scelto = c.stileAtt() if att else c.stileDif()
			for nome: String in (Stili.ATTACCO if att else Stili.DIFESA):
				voci.append({"id": nome, "nome": Stili.NOMI[nome], "spiega": Stili.SPIEGA[nome]})
	_velo = Scelte.menu(titolo_menu, voci, scelto, sicura, _scelto.bind(quale), _chiudi_menu, sopra)
	_velo.z_index = Z_MENU # sopra la carta scelta (che sta più in alto delle altre)
	add_child(_velo)


# "Punizioni 61 · Tiri da lontano 68": le sotto-statistiche che contano per quel calcio piazzato
func _piazzato_stat(g: Dictionary, k: String) -> String:
	var pezzi: PackedStringArray = []
	for st: String in PIAZZATI_STAT.get(k, []):
		pezzi.append("%s %d" % [Sotto.NOMI[st], int(Sotto.valore(g, st))])
	return " · ".join(pezzi)


# chi batte adesso il calcio piazzato k (riga sotto il nome nel menu)
func _piazzato_ora(k: String) -> String:
	var c := carriera()
	var id: Variant = c.piazzati().get(k)
	var g: Variant = c.player(id) if id != null else null
	if g == null:
		return "Automatico: batte il più vicino al pallone." if k.begins_with("pun") else "Automatico: batte il migliore in campo."
	if not stato().lineup.has(g.id) or _stato_partita(g.id) != "":
		return Lingua.t("%s (non è in campo: per ora automatico)") % g.name
	return "%s · %s" % [g.name, _piazzato_stat(g, k)]


func _scelto(id: String, quale: String) -> void:
	if quale.begins_with("posto:"):
		_riempi_posto(int(quale.get_slice(":", 1)), id)
		return
	if quale == "formazione":
		_formazione(id)
		return
	if quale == "piazzati":
		_apri_menu("piazzati:" + id)
		return
	if quale == "slot":
		_apri_menu("slot:" + id)
		return
	if quale.begins_with("slot:"):
		var k := int(quale.get_slice(":", 1))
		var c := carriera()
		_menu = ""
		if id == "carica" and c.caricaSlot(k):
			toast(Lingua.t("Formazione %d: %s") % [k + 1, c.testoSlot(k)])
		elif id == "salva" and c.salvaSlot(k):
			toast(Lingua.t("Salvata nella formazione %d") % (k + 1))
		_aggiorna()
		return
	if quale.begins_with("istr:"):
		var pz := quale.split(":")
		if pz.size() == 2:
			_apri_menu(quale + ":" + id)
		elif pz[2] == Istr.Compiti.CHIAVE: # compito: Standard, poi il modo del compito scelto
			if pz.size() == 3 and id != "standard":
				_apri_menu(quale + ":" + id)
				return
			carriera().setCompito(int(pz[1]), "" if pz.size() == 3 else "%s/%s" % [pz[3], id])
			_menu = "istr:" + pz[1]
			_aggiorna()
		else:
			carriera().setIstruzione(int(pz[1]), pz[2], id)
			_menu = "istr:" + pz[1]
			_aggiorna()
		return
	if quale.begins_with("piazzati:"):
		carriera().setPiazzato(quale.get_slice(":", 1), null if id == "auto" else int(id))
		_menu = "piazzati"
		_aggiorna()
		return
	_menu = ""
	if quale == "attacco":
		carriera().setStili(id, null)
	else:
		carriera().setStili(null, id)
	_aggiorna()


# ---------------------------------------------------------------- istruzioni ai giocatori (sim/istruzioni.gd)
# ruolo per le istruzioni: quello del posto se è titolare, altrimenti il suo
func _ruolo_istr(g: Variant) -> String:
	if not g is Dictionary:
		return ""
	var i: int = stato().lineup.find(g.id)
	var R := C.schema_ruoli(str(stato().formation))
	return str(R[i][0]) if i >= 0 and i < R.size() else D.ruolo_di(g)


# riga del compito in cima alle istruzioni del posto: "Compito: Tornante · Supporto" (o Standard) e cosa fa
func _voce_compito(ist: Dictionary, ruolo: String) -> Dictionary:
	var valore: Variant = ist.get(Istr.Compiti.CHIAVE)
	var nc := Istr.Compiti.nomi(ruolo, valore)
	var nome := Lingua.t(Istr.Compiti.STANDARD) if nc.is_empty() else "%s · %s" % [Lingua.t(nc[0]), Lingua.t(nc[1])]
	var spiega: String = Istr.Compiti.STANDARD_SPIEGA if nc.is_empty() else String(Istr.Compiti.modo(ruolo, valore)[1])
	return {"id": Istr.Compiti.CHIAVE, "nome": Lingua.t("Compito: %s") % nome, "spiega": _spiega_compito(spiega, ruolo, valore), "righe": 5}


# spiegazione del compito con quello che fa con la palla e in fase offensiva (Luis 2026-12-12: "vengono messi
# all'interno delle descrizioni"): "Sale sulla fascia... · Con la palla: Cerca il fondo · Fase offensiva: Sovrapposizione"
func _spiega_compito(spiega: String, ruolo: String, valore: Variant) -> String:
	var pezzi: Array = [Lingua.t(spiega)]
	for r: Array in Istr.righe_compito(ruolo, valore):
		pezzi.append("%s: %s" % [Lingua.t(r[0]), Lingua.t(r[1])])
	return "\n".join(pezzi)


# zone di movimento del titolare g nel suo posto (sim/zone.gd): {celle, posto} per Scelte.campo_zone
func _zone_di(g: Dictionary, ruolo: String, ist: Dictionary, con_palla: bool, conduzione: bool = false) -> Dictionary:
	var R := C.schema_ruoli(str(stato().formation))
	var i: int = stato().lineup.find(g.id)
	var bx: float = float(R[i][1]) if i >= 0 and i < R.size() else 0.0
	var by: float = float(R[i][2]) if i >= 0 and i < R.size() else 0.3
	var dietro := 0
	for e: Array in R:
		if str(e[0]) in ["TD", "TS", "DC"]:
			dietro += 1
	var r_menu := ZoneS.ruolo_menu(ruolo, dietro == 3)
	var celle := ZoneS.caselle_conduzione(r_menu, bx, ist) if conduzione else ZoneS.caselle_ruolo(r_menu, bx, ist, con_palla)
	return {"celle": celle, "posto": Vector2(bx, clampf(by / 0.72, 0.0, 1.0) * 0.62 + 0.06)}


# in testa al menu delle istruzioni: le caselle senza palla, con la palla e dove porta il pallone (conduzione palla,
# Luis 2026-12-06), una accanto all'altra
func _zone_testa(g: Dictionary, ruolo: String, ist: Dictionary) -> Control:
	var h := U.hbox(10)
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	h.name = "ZoneGiocatore"
	for fase: String in ["d", "a", "c"]:
		var z := _zone_di(g, ruolo, ist, fase == "a", fase == "c")
		if z.celle.is_empty():
			h.free()
			return null
		var col := U.vbox(4)
		col.add_child(U.testo({"d": "Fase difensiva", "a": "Fase offensiva", "c": "Conduzione palla"}[fase], 12, T.NOTE, T.PESO_NERO))
		col.add_child(Scelte.campo_zone(z.celle, z.posto, Scelte.ZONE_TRE))
		h.add_child(col)
	return h


# tasto della riga da tre: carattere e margini laterali più piccoli (le scritte non si tagliano su 390 punti)
func _tasto_stretto(b: Button) -> void:
	b.add_theme_font_size_override("font_size", TASTO_STRETTO_FONT)
	# fuori dall'albero il tema del menu non c'è ancora: si copierebbe il riquadro grigio predefinito anche sui tasti
	# gialli (BtnVai, Luis 2026-12-11: "Aggiungi alla rosa" scuro su scuro, illeggibile); si aspetta di esserci
	if not b.is_inside_tree():
		b.tree_entered.connect(_margini_stretti.bind(b), CONNECT_ONE_SHOT)
		return
	_margini_stretti(b)


func _margini_stretti(b: Button) -> void:
	for st: String in ["normal", "hover", "pressed", "disabled"]:
		var sb: StyleBox = b.get_theme_stylebox(st)
		if sb != null:
			var copia := sb.duplicate() as StyleBox
			copia.content_margin_left = TASTO_STRETTO_MARGINE
			copia.content_margin_right = TASTO_STRETTO_MARGINE
			if b.autowrap_mode != TextServer.AUTOWRAP_OFF: # due righe: poco margine sopra e sotto, resta alto 44
				copia.content_margin_top = TASTO_A_CAPO_MARGINE
				copia.content_margin_bottom = TASTO_A_CAPO_MARGINE
			b.add_theme_stylebox_override(st, copia)


# tasto "Istruzioni" del pannello del titolare: mostra le scelte del suo posto diverse da "come sempre"; null se il
# ruolo non ne ha o se è in panchina
func _tasto_istruzioni(p: Dictionary, ruolo: String) -> Control:
	# solo per chi è in campo (Luis 2026-11-28): le istruzioni sono del posto, non del giocatore
	if Istr.del_ruolo(ruolo).is_empty() or not stato().lineup.has(p.id):
		return null
	# segnato in giallo se ha istruzioni diverse da "come sempre" (il riassunto è nel menu)
	var cambiate := Istr.testo(carriera().istruzioni(p.id), ruolo) != ""
	var b := U.bottone(Lingua.t("Istruzioni") + (" •" if cambiate else ""), "BtnFantasma", _apri_menu.bind("istr:%d" % int(p.id)), 44)
	b.name = "TastoIstruzioni"
	b.custom_minimum_size.x = TASTO_STRETTO
	b.clip_text = true
	if cambiate:
		b.add_theme_color_override("font_color", T.GOLD)
	return b


# ---------------------------------------------------------------- statistiche dettagliate (statistiche_giocatore.gd)
func _apri_statistiche() -> void:
	_stat_aperte = true
	_mostra_statistiche()


func _chiudi_statistiche() -> void:
	_stat_aperte = false
	_mostra_statistiche()


func _mostra_statistiche() -> void:
	if _stat_velo != null and is_instance_valid(_stat_velo):
		_stat_velo.queue_free()
	_stat_velo = null
	var p: Variant = carriera().player(sel) if sel != null and tgt == null else null
	if not _stat_aperte or p == null:
		_stat_aperte = false
		return
	var F: Array = C.schema_ruoli(stato().formation)
	_stat_velo = StatG.vista(p, int(_posto(p, F).o), _colori, _k1, sicura, _chiudi_statistiche)
	add_child(_stat_velo)


# prima il nome: se non ci stanno tutti e due, della nazione resta solo la bandierina (Luis 2026-12-28)
func _nazione_se_entra(riga: BoxContainer, nome: Label, nazione: Label) -> void:
	var serve := 0.0
	for q: Control in riga.get_children():
		if q != nome and q != nazione:
			serve += q.get_combined_minimum_size().x
	for l: Label in [nome, nazione]:
		serve += l.get_theme_font("font").get_string_size(tr(l.text), HORIZONTAL_ALIGNMENT_LEFT, -1, l.get_theme_font_size("font_size")).x
	serve += riga.get_theme_constant("separation") * (riga.get_child_count() - 1)
	nazione.visible = serve <= riga.size.x


func _pannello_giocatore(p: Dictionary, F: Array) -> Control:
	var c := carriera()
	var at := _posto(p, F)
	var pann := U.pannello("PannelloRosa")
	var v := U.vbox(0)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	pann.add_child(v)
	var testa := U.hbox(9)
	testa.add_child(MenuFaccia.nuovo(D.look_of(p), _colori[0], _colori[1], 40, _k1))
	var nm := U.vbox(2)
	nm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var riga_nome := U.hbox(6) # nome e, a destra, la nazionalità con la bandierina (Luis 2026-12-04)
	if p.get("champ", false): # C gialla fissa come sulla carta (Luis 2026-12-28: "· capitano" veniva tagliato)
		riga_nome.add_child(U.segno_capitano(16.0))
	var tn_nome := U.corto(str(p.name), 16, T.TXT, T.PESO_NERO)
	riga_nome.add_child(tn_nome)
	var naz := Nazioni.di(p)
	riga_nome.add_child(MenuBandiera.nodo(naz, 18, 12))
	var tn_naz := U.testo(Lingua.t(naz), 11.5, T.DIM, T.PESO_FORTE)
	tn_naz.name = "TestoNazione"
	riga_nome.add_child(tn_naz)
	riga_nome.resized.connect(_nazione_se_entra.bind(riga_nome, tn_nome, tn_naz))
	nm.add_child(riga_nome)
	var fis := Fisico.di(p)
	var info := D.ruolo_testo(p) + " · " + Fisico.testo(fis)
	if c.infortunio(p.id) > 0:
		info += Lingua.t(" · INFORTUNATO (%d)") % c.infortunio(p.id)
	elif in_partita: # energia in partita (Luis 2026-12-17: fuori partita tutti sempre al 100%)
		info += Lingua.t(" · energia %d%%") % cambi.energia(p.id)
	if at.where != D.pos_name(D.ruolo_di(p)) and at.where != "Panchina" and at.where != "Riserve":
		info += Lingua.t(" · in campo %s%s") % [at.where, Lingua.t(" (fuori ruolo)") if D.fuori_ruolo(p, str(at.role)) else ""]
	info += Lingua.t(" · %d anni") % int(p.age)
	if p.get("num") != null:
		info += Lingua.t(" · n. %d") % int(p.num)
	var riga_info := U.paragrafo(info, 11.5, T.DIM, T.PESO_MEDIO) # va a capo: coi puntini si perdevano età e valore
	riga_info.add_theme_constant_override("line_spacing", 0)
	riga_info.max_lines_visible = 2
	nm.add_child(riga_info)
	testa.add_child(nm)
	testa.add_child(U.valutazione(at.o, D.ovr_cls(at.o)))
	var x := U.bottone("×", "Chiudi", _chiudi, 38)
	x.custom_minimum_size.x = 38
	x.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	testa.add_child(x)
	v.add_child(testa)
	v.add_child(U.riempi())
	var keys: Array = D.GK_STATS if p.pos == "P" else D.STATS
	var g := U.griglia(keys.size(), 4, 4)
	var mods := Fisico.modificatori(fis)   # in partita il fisico aggiunge o toglie questi punti (fisico.gd)
	for kn: Array in keys:
		var val := D.stat_of(p, kn[0])
		var cella := U.pannello("StatPiccola")
		cella.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var cv := U.vbox(0)
		var dm := int(mods.get(kn[0], 0))
		var etichetta: String = kn[1] if dm == 0 else "%s%s%d" % [kn[1], "+" if dm > 0 else "−", absi(dm)]
		cv.add_child(U.testo(etichetta, 9.5, T.DIM if dm == 0 else (T.STAT.o3 if dm > 0 else Color("#ff8a80")), T.PESO_NERO, HORIZONTAL_ALIGNMENT_CENTER))
		cv.add_child(U.testo(str(val), 15, T.STAT[D.ovr_cls(val)], 900, HORIZONTAL_ALIGNMENT_CENTER))
		cella.add_child(cv)
		g.add_child(cella)
	v.add_child(g)
	v.add_child(U.riempi())
	var ti := _tasto_istruzioni(p, str(at.role)) # nella riga dei tasti (Luis 2026-11-28)
	if in_partita: # in partita niente Aspetto né Vendi
		var st := _stato_partita(p.id)
		var nota := "Espulso: non si può cambiare" if st == "espulso" else ("Già uscito: non rientra" if st == "uscito" else "Trascinalo su un altro per scambiarli")
		var rn := U.hbox(8)
		var tn := U.testo(nota, 12.5, T.BAD if st != "" else T.DIM, T.PESO_FORTE, HORIZONTAL_ALIGNMENT_CENTER)
		tn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		rn.add_child(tn)
		if ti != null and st != "uscito":
			_tasto_stretto(ti)
			ti.custom_minimum_size.x = TASTO_STAT
			rn.add_child(ti)
		v.add_child(rn)
		return pann
	# solo il campione creato all'inizio si può modificare (Luis 2026-11-24) e lui non si vende mai (2026-11-25):
	# il campione ha Aspetto, gli altri Cerca acquirenti (mercato con le squadre, 2026-11-25); tutti Statistiche
	var mio: bool = p.get("champ", false)
	var bt := U.hbox(8)
	var stat := U.bottone("Statistiche", "BtnFantasma", _apri_statistiche, 44)
	if mio:
		var asp := U.bottone("Aspetto", "", func() -> void: vai("editor", {"flow": "look", "id": p.id}), 44)
		asp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		stat.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		bt.add_child(asp)
		if ti != null:
			bt.add_child(ti)
			ti.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			for b: Button in [asp, ti, stat]:
				_tasto_stretto(b)
		bt.add_child(stat)
		v.add_child(bt)
		return pann
	var vendi: Button
	if Pacchetti.MERCATO_VISIBILE:
		var gia := Mercato.in_vendita(stato(), p.id)
		vendi = U.bottone("In vendita · togli" if gia else "Cerca acquirenti", "BtnFantasma", _cerca_acquirenti.bind(int(p.id)), 44)
	else:
		var cr := Pacchetti.scarto(c, p)
		vendi = U.bottone(Lingua.t("Conferma +%d") % cr if _scarta_id == p.id else Lingua.t("Scarta +%d") % cr, "BtnFantasma", _scarta.bind(int(p.id)), 44)
	vendi.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	# riserve (carte infinite, Luis 2026-12-04): dalla panchina alla tribuna e viceversa
	var terzo: Control = ti
	var aggiungi: Button = null
	if terzo == null and c.rosaInfinita and not stato().lineup.has(p.id):
		var in_pan: bool = c.inPanchina(p.id)
		if in_pan:
			terzo = U.bottone("Nelle riserve", "BtnFantasma", _in_tribuna.bind(p.id), 44)
			terzo.name = "TastoRiserve"
			terzo.custom_minimum_size.x = TASTO_STRETTO # come Istruzioni: col taglio del testo sarebbe largo 0
		else: # dalle Riserve (Luis 2026-12-09): si sceglie nella Rosa chi sostituire
			# Luis 2026-12-11: "il tasto deve essere come Sostituisci": giallo col carattere pieno, il più largo della
			# riga; "Aggiungi" (tra le riserve si capisce) perché "Aggiungi alla rosa" non ci stava e si tagliava
			aggiungi = U.bottone("Aggiungi", "BtnVai", _aggiungi_alla_rosa.bind(p.id), 44)
			aggiungi.name = "TastoAggiungi"
			aggiungi.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			aggiungi.size_flags_stretch_ratio = 1.25
	# dai titolari: "Alle riserve" (Luis 2026-12-11), il posto resta vuoto finché non si sceglie chi ci gioca
	var riserve_b: Button = null
	if c.rosaInfinita and stato().lineup.has(p.id):
		riserve_b = U.bottone("Alle riserve", "BtnFantasma", _alle_riserve.bind(p.id), 44)
		riserve_b.name = "TastoAlleRiserve"
	stat.custom_minimum_size.x = TASTO_STAT if terzo == null and aggiungi == null else TASTO_STRETTO
	if riserve_b != null: # quattro tasti: larghi uguali, il testo va a capo se non ci sta
		bt.add_theme_constant_override("separation", 6)
		for b: Button in [vendi, terzo, riserve_b, stat]:
			if b == null:
				continue
			b.custom_minimum_size.x = 0
			b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			b.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING
			b.add_theme_constant_override("line_spacing", TASTO_A_CAPO_RIGHE)
	bt.add_child(vendi)
	if aggiungi != null:
		bt.add_child(aggiungi)
		for b: Button in [vendi, stat]: # gli altri due stretti, Aggiungi col carattere pieno
			_tasto_stretto(b)
	if terzo != null:
		bt.add_child(terzo)
		for b: Button in [vendi, terzo, stat]: # tre tasti in una riga: carattere più piccolo e meno margine
			_tasto_stretto(b)
	if riserve_b != null:
		bt.add_child(riserve_b)
		_tasto_stretto(riserve_b)
		if terzo == null:
			for b: Button in [vendi, stat]:
				_tasto_stretto(b)
	bt.add_child(stat)
	v.add_child(bt)
	return pann


# confronto: valori di a (scelto) e b (toccato), verde chi è meglio, rosso chi è peggio
func _confronto(a: Dictionary, b: Dictionary, F: Array, riserva := false) -> Control:
	var s := stato()
	var pa := _posto(a, F)
	var pb := _posto(b, F)
	var keys: Array = D.STATS
	if a.pos == "P" or b.pos == "P":
		keys = [["por", "POR"]] + D.STATS.filter(func(kn: Array) -> bool: return kn[0] != "tes")
	var ora := 0
	for i in s.lineup.size():
		var p: Variant = carriera().player(s.lineup[i])
		ora += D.overall_as(p, F[i][0]) if p != null else 30
	var dopo := ora + Rosa.swap_delta(s.lineup, F, a, b, _rate)
	var r_ora := D._round_js(ora / 11.0)
	var r_dopo := D._round_js(dopo / 11.0)
	var pann := U.pannello("PannelloRosa")
	var v := U.vbox(0)
	pann.add_child(v)
	var testa := U.hbox(6)
	testa.add_child(_lato(a, pa, false))
	testa.add_child(U.testo("⇄", 18, T.GOLD, 900))
	testa.add_child(_lato(b, pb, true))
	v.add_child(testa)
	v.add_child(U.riempi())
	var tab := U.pannello("Riquadro")
	var g := U.griglia(keys.size() + 1, 2, 1)
	tab.add_child(g)
	g.add_child(U.spazio(0, 12))
	for kn: Array in keys:
		g.add_child(U.testo(kn[1], 9.5, T.DIM, T.PESO_NERO, HORIZONTAL_ALIGNMENT_CENTER))
	for riga in 2:
		var x: Dictionary = a if riga == 0 else b
		var y: Dictionary = b if riga == 0 else a
		g.add_child(_pallino(riga == 1))
		for kn: Array in keys:
			var vx := D.stat_of(x, kn[0])
			var vy := D.stat_of(y, kn[0])
			var col := T.GOOD if vx > vy else (T.BAD if vx < vy else Color("#dbe4f3"))
			var l := U.testo(str(vx), 14, col, 900, HORIZONTAL_ALIGNMENT_CENTER)
			l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			g.add_child(l)
	v.add_child(tab)
	v.add_child(U.riempi())
	var basso := U.hbox(8)
	var col_dopo := "#4aeb9f" if r_dopo > r_ora else ("#ff7079" if r_dopo < r_ora else "#ffd93d")
	var f := U.bb(Lingua.t("Forza %d → [font_size=20][color=%s][b]%d[/b][/color][/font_size]") % [r_ora, col_dopo, r_dopo], 13, T.DIM)
	f.size_flags_horizontal = Control.SIZE_FILL
	f.autowrap_mode = TextServer.AUTOWRAP_OFF
	f.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	basso.add_child(f)
	var ann := U.bottone("Annulla", "BtnFantasma", _chiudi, 44)
	ann.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	basso.add_child(ann)
	var sc := U.bottone("Sostituisci" if riserva else "Scambia", "BtnVai", _sostituisci if riserva else _scambia, 44)
	sc.name = "TastoSostituisci" if riserva else "TastoScambia"
	sc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.size_flags_stretch_ratio = 1.25
	basso.add_child(sc)
	v.add_child(basso)
	return pann


func _lato(p: Dictionary, at: Dictionary, destra: bool) -> Control:
	var h := U.hbox(7)
	h.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.alignment = BoxContainer.ALIGNMENT_END if destra else BoxContainer.ALIGNMENT_BEGIN
	var faccia := MenuFaccia.nuovo(D.look_of(p), _colori[0], _colori[1], 32, _k1)
	var nv := U.vbox(0)
	nv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var n := U.corto(Rosa.short_name(p.name), 14, T.TXT, T.PESO_NERO)
	n.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT if destra else HORIZONTAL_ALIGNMENT_LEFT
	nv.add_child(n)
	var col: Color = MenuTema.STAT[D.ovr_cls(at.o)]
	var pallino := "[color=#cfe0ff]●[/color]" if destra else "[color=#ffd93d]●[/color]"
	var riga := U.bb(Lingua.t("%s%s %s [color=#%s][b]%d[/b][/color]%s") % ["[right]" if destra else "", pallino, Lingua.t(str(at.where)), col.to_html(false), int(at.o), "[/right]" if destra else ""], 11, T.DIM)
	riga.autowrap_mode = TextServer.AUTOWRAP_OFF
	nv.add_child(riga)
	if destra:
		h.add_child(nv)
		h.add_child(faccia)
	else:
		h.add_child(faccia)
		h.add_child(nv)
	return h


func _pallino(b: bool) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(12, 16)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.draw.connect(func() -> void: c.draw_circle(c.size / 2.0, 4.0, Color("#cfe0ff") if b else T.GOLD, true, -1.0, true))
	return c
