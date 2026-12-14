# Istruzioni ai giocatori nel motore (Luis 2026-11-28; dati e nomi in istruzioni.gd). Ogni giocatore resta nel suo
# posto della formazione: l'istruzione sposta solo quanto sale o scende, quanto si allarga, cosa fa senza palla e come
# porta il pallone. Legge p.src.istr ({chiave: scelta}) col ruolo del posto (p.ruolo; senza, il ruolo predefinito del
# gruppo). Senza `istr` o con le scelte di mezzo (Equilibrato) niente cambia: tutti i metodi chiamano super() e tornano.
# Tre istruzioni per ruolo, una per momento (riordinate lo stesso giorno):
#  CON LA PALLA
#  - portiere (rinvio): Rinvio lungo = sulla rimessa dal fondo calcia alto verso la punta più avanzata e la squadra sale;
#    Costruzione dal basso = passa corto a un difensore libero, i centrali si aprono ai lati dell'area e il mediano scende;
#  - terzini ed esterni (palla_fascia): Cerca il fondo = porta palla sulla fascia fino in fondo; Conduzione interna =
#    stringe verso il centro (guida automatica e CPU: istrAutoGx / istrCarryGx);
#  - ali (palla_ala): Cerca il fondo / Accentramento al tiro (come sopra, dentro verso la porta);
#  - attaccante (palla_att): Gioco di sponda = come Gioco a due tocchi (passa prima, guida lenta); Punta la porta = come
#    Conduzione palla e in più verso il centro della porta;
#  - centrali (imposta): Appoggio corto / Conduzione in avanti (solo nella propria metà);
#  - mediano, centrocampista, trequartista (con_palla): Gioco a due tocchi = la CPU passa prima e la guida automatica
#    rallenta; Conduzione palla = la CPU passa meno se non è pressata e la guida va più veloce;
#  FASE OFFENSIVA (palla nostra, ce l'ha un compagno)
#  - portiere (libero): Portiere classico = resta sulla linea; Portiere libero = sale fuori area dietro la difesa;
#  - terzini (spinta): Terzino bloccato = indietro e più dentro; Sovrapposizione = sale tanto e, col pallone sulla sua
#    fascia nella metà avversaria, fino al fondo;
#  - centrali (salita): Resta in linea = più bassi; Difesa alta = si alzano fino a metà campo;
#  - mediano: Regista basso = scende tra i due centrali; Accompagna la manovra = più alto;
#  - centrocampista (mezzala): Mezzala di copertura = più basso e mai in area; Box to box = più alto e attacca l'area;
#  - esterni (ampiezza): Ampiezza = sulla linea laterale; Attacca il mezzo spazio = stretto tra terzino e centrale;
#  - trequartista (area): Gioca tra le linee = sotto le punte, mai in area; Inserimento in area = più alto ed entra;
#  - ali (cross): col pallone sull'altra fascia nell'ultimo terzo Attende al limite / Attacca il secondo palo;
#  - attaccante (movimento): Viene incontro = sotto la linea verso il pallone, niente tagli; Attacco della profondità =
#    sempre sulla linea del fuorigioco e tagli più spessi;
#  FASE DIFENSIVA (palla loro)
#  - portiere (uscite): Resta sulla linea = più vicino alla porta e prende meno cross; Uscite alte = il contrario;
#  - terzini, centrali, mediano (marcatura): Copertura della profondità = più basso, resta vicino al suo posto;
#    Marcatura stretta = addosso all'avversario vicino, davanti a lui verso il pallone;
#  - centrocampista (pressing): Mantiene la posizione = un po' più basso e mai fuori zona; Pressione sul portatore =
#    esce sul portatore entro PRESSING_R;
#  - esterni (ripiego) e trequartista (ripiego_coc): Resta alto in transizione = più alto; Ripiegamento / Ripiega a
#    centrocampo = molto più basso (gli esterni anche più dentro, vicini al terzino);
#  - ali e attaccante (pressione): Resta alto in transizione = più alto; Pressione sui difensori = addosso ai difensori
#    quando impostano.
extends "attacco.gd"

const Istr := preload("istruzioni.gd")
const RuoliI := preload("ruoli.gd")

const SPINTA_SU := 0.08        # Sovrapposizione: più alto (frazione del campo) ...
const SPINTA_FONDO := 0.08     # ... e ancora di più col pallone sulla sua fascia oltre SPINTA_FONDO_DA
const SPINTA_FONDO_DA := 0.5
const SPINTA_GIU := -0.12      # Terzino bloccato: più basso ...
const SPINTA_DENTRO := 0.75    # ... e più dentro (frazione della sua x)
const SALITA_GIU := -0.05      # Resta in linea: centrali più bassi quando attacchiamo
const SALITA_SU := 0.1         # Difesa alta: più alti ...
const SALITA_MAX := 0.48       # ... fino a metà campo (frazione del campo dalla sua porta)
const MEZZO_X := 0.42          # Attacca il mezzo spazio: x in attacco (frazione della metà larghezza)
const TORNA_DIF := -0.1        # Ripiegamento difensivo: in difesa molto più basso ...
const TORNA_DENTRO := 0.85     # ... un po' più dentro, vicino al terzino (frazione della sua x)
const ABBASSA_Y := 0.2         # Regista basso: in attacco al massimo qui (frazione del campo dalla sua porta) ...
const ABBASSA_X := 0.15        # ... e quasi al centro (frazione della sua x)
const MEDIANO_SU := 0.09       # Accompagna la manovra: più alto in attacco
const MEZZALA_ATT := 0.07      # centrocampista: su o giù in attacco
const POSIZIONE_GIU := -0.07   # Mantiene la posizione: in difesa più basso
const PRESSING_R := 20.0       # Pressione sul portatore: portatore entro tanto da lui (m) ...
const PRESSING_GAP := 1.0      # ... gli va addosso a tanto (m)
const POSIZIONE_SEGUE := 0.3   # Mantiene la posizione: segue il gioco solo di questa frazione (resta vicino al suo posto)
const FASCIA_WANT := 0.5       # Cerca il fondo / Conduzione interna / Accentramento: senza pressione voglia di passare ×
const BOX_AREA := 8.0          # Box to box: nella scelta di chi attacca l'area conta come più vicino di tanto (m)
const TREQ_SU := 0.1           # Inserimento in area: più alto in attacco
const TREQ_GIU := -0.04        # Gioca tra le linee: un po' più basso in attacco
const AIUTA_GIU := -0.09       # Ripiega a centrocampo: in difesa più basso
const GUIDA_DENTRO := 0.0      # Conduzione interna / Accentramento / Punta la porta: verso questa frazione della sua x
const CROSS_LATO := 8.0        # sui cross: pallone oltre tanti metri sull'altra fascia ...
const CROSS_DA := 0.68         # ... e oltre questa frazione del campo
const CROSS_FUORI := 4.0       # Attende al limite: tanti metri fuori dall'area
const PALO_X := 1.5            # Attacca il secondo palo: tanto oltre il palo lontano ...
const PALO_FONDO := 6.0        # ... a tanti metri dalla linea di fondo
const INCONTRO_GIU := -0.07    # Viene incontro: più basso ...
const INCONTRO_DIETRO := 11.0  # ... almeno tanti metri sotto la linea del fuorigioco ...
const INCONTRO_DIETRO_RIF := 4.0 # ... con le rifiniture (Luis 2026-12-14, report "il Campione era in fuorigioco ed è
                               # tornato indietro troppo": falso 9 a 8 m oltre la linea, rientrava 19 m, in casa sua)
const INCONTRO_PALLA := 0.4    # ... verso il pallone di questa frazione
const PROF_TAGLI := 2.5        # Attacco della profondità: tagli oltre la linea così più spesso (CPU) ...
const PROF_GAP := 0.4          # ... e sempre a tanto dalla linea
const RESTA_SU := 0.1          # Resta alto in transizione: in difesa più alto
const PRESSA_DA := 0.0         # Pressione sui difensori: pallone dei loro da qui in avanti (m nel nostro verso d'attacco) ...
const PRESSA_R := 32.0         # ... e portatore entro tanto ...
const PRESSA_GAP := 2.0        # ... ci si mette davanti a tanto (m)
const COPRE_GIU := -0.06       # Copertura della profondità: più basso ...
const COPRE_SEGUE := 0.35      # ... e segue l'attaccante solo di questa frazione (resta vicino al suo posto, mai più su)
const STRETTA_R := 16.0        # Marcatura stretta: avversario entro tanto dal suo posto (m) ...
const STRETTA_GAP := 1.1       # ... attaccato a lui a tanto, tra lui e la porta, un po' verso il pallone ...
const STRETTA_PALLA := 0.35    # ... (quanto verso il pallone rispetto alla porta)
const STRETTA_CORSA := 3.0     # ... di corsa se è più lontano di tanto (m)
const TRA_LINEE := 10.0        # Gioca tra le linee: almeno tanti metri sotto la linea del fuorigioco
const INSERIMENTO := 14.0      # Inserimento: nella scelta di chi attacca l'area conta come più vicino di tanto (m) ...
const INSERIMENTO_DA := 0.68   # ... e col pallone oltre questa frazione del campo va da solo verso il dischetto ...
const INSERIMENTO_Y := 11.0    # ... a tanti metri dalla linea di fondo
const BOX_DENTRO := 2.0        # Box to box: arriva fino a tanto dentro l'area
const SEMPLICE_WANT := 0.9     # Gioco a due tocchi: con un passaggio sicuro la CPU passa almeno con questa probabilità
const PORTA_WANT := 0.3        # Conduzione palla: senza pressione la voglia di passare della CPU ×
const IMPOSTA_WANT := 0.1      # Conduzione in avanti: nella propria metà senza pressione ×
const SEMPLICE_SPD := 0.55     # Gioco a due tocchi: andatura della guida automatica al massimo questa
const PORTA_SPD := 1.0         # Conduzione palla: andatura della guida automatica almeno questa (se non pressato)
const USCITE_FUORI := [0.7, 1.4] # portiere in difesa, Resta sulla linea / Uscite alte: distanza dalla porta ×
const USCITE_PRESA := 0.08     # ... e presa dei cross (probabilità in meno / in più)
const CLASSICO_MAX := 4.0      # Portiere classico: quando attacchiamo al massimo tanti metri dalla porta
const LIBERO_K := 0.45         # Portiere libero: quando attacchiamo sta a questa frazione della strada verso l'ultimo difensore ...
const LIBERO_MAX := 30.0       # ... al massimo tanti metri dalla porta
const RINVIO_LIBERO := 5.0     # Costruzione dal basso: difensore libero = avversario più lontano di tanto (m) ...
const RINVIO_CORTO := 35.0     # ... ed entro tanto dal portiere
const RINVIO_SU := 8.0         # Rinvio lungo: sulla rimessa i giocatori di centrocampo e attacco salgono di tanto (m)
const COSTR_X := 3.0           # Costruzione dal basso: centrali tanto fuori dai lati dell'area ...
const COSTR_Y := 2.0           # ... e tanto dentro l'area dal suo limite
const COSTR_MED := 8.0         # ... mediano tanto oltre il limite dell'area, al centro
const COSTR_TERZ := 28.0       # ... terzini larghi a tanti metri dalla porta

# ruolo predefinito per gruppo (chi non ha il ruolo del posto)
const PREDEF := RuoliI.PREDEFINITO


# ------------------------------------------------------------ lettura delle istruzioni
func _ruolo(p: R.Player) -> String:
	return p.ruolo if p.ruolo != "" else String(PREDEF.get(p.pos, ""))


## -1 / 0 / +1 della chiave per il giocatore (0 se non ha istruzioni o la chiave non è del suo ruolo)
func _iv(p: R.Player, chiave: String) -> int:
	var d: Variant = p.src.get("istr")
	if not d is Dictionary or (d as Dictionary).is_empty() or not (d as Dictionary).has(chiave):
		return 0
	if not Istr.del_ruolo(_ruolo(p)).has(chiave):
		return 0
	return Istr.verso(d, chiave)


func _ha(p: R.Player) -> bool:
	var d: Variant = p.src.get("istr")
	return d is Dictionary and not (d as Dictionary).is_empty()


func _lato(p: R.Player) -> float:
	return C.sign_(p.bx) if p.bx != 0.0 else 1.0


## pallone sull'altra fascia nell'ultimo terzo (per le istruzioni sui cross dell'ala dal lato sgn)
func _crossAltroLato(sgn: float, bf: float) -> bool:
	return ball.x * sgn < -CROSS_LATO and bf > CROSS_DA


func dir_(tm: int) -> float:
	return -1.0 if tm else 1.0


# ------------------------------------------------------------ posti in campo
func anchor(p: R.Player) -> PackedFloat64Array:
	var r := super(p)
	if not _ha(p):
		return r
	var tm := p.team
	var dir: float = dir_(tm)
	var ayf: float = r[1] / (L * dir) + 0.5
	var ay0 := ayf
	var noi: bool = att == tm
	var sgn := _lato(p)
	var bf: float = C.clamp_((ball.y * dir + HL) / L, 0.0, 1.0)
	match _ruolo(p):
		"TD", "TS":
			var v := _iv(p, "spinta")
			if noi and v > 0:
				ayf += SPINTA_SU + (SPINTA_FONDO if ball.x * sgn > 2.0 and bf > SPINTA_FONDO_DA else 0.0)
			elif noi and v < 0:
				ayf += SPINTA_GIU
				r[0] *= SPINTA_DENTRO
			if not noi and _iv(p, "marcatura") < 0:
				ayf += COPRE_GIU
		"DC":
			var v := _iv(p, "salita")
			if noi and v < 0:
				ayf += SALITA_GIU
			elif noi and v > 0:
				ayf = maxf(ayf, minf(ayf + SALITA_SU, SALITA_MAX))
			if not noi and _iv(p, "marcatura") < 0:
				ayf += COPRE_GIU
		"CDC":
			var v := _iv(p, "mediano")
			if noi and v < 0:
				ayf = minf(ayf, ABBASSA_Y)
				r[0] *= ABBASSA_X
			elif noi and v > 0:
				ayf += MEDIANO_SU
			if not noi and _iv(p, "marcatura") < 0:
				ayf += COPRE_GIU
		"CC":
			if noi:
				ayf += MEZZALA_ATT * _iv(p, "mezzala")
			elif _iv(p, "pressing") < 0:
				ayf += POSIZIONE_GIU
		"ED", "ES":
			var v := _iv(p, "ampiezza")
			if noi and v < 0:
				r[0] = sgn * (HW - WIDE_GAP)
			elif noi and v > 0:
				r[0] = sgn * HW * MEZZO_X
			var rp := _iv(p, "ripiego")
			if not noi and rp < 0:
				ayf += RESTA_SU
			elif not noi and rp > 0:
				ayf += TORNA_DIF
				r[0] *= TORNA_DENTRO
		"COC":
			var v := _iv(p, "area")
			if noi and v > 0:
				ayf += TREQ_SU
			elif noi and v < 0:
				ayf += TREQ_GIU
			var rc := _iv(p, "ripiego_coc")
			if not noi and rc < 0:
				ayf += RESTA_SU
			elif not noi and rc > 0:
				ayf += AIUTA_GIU
		"AD", "AS":
			var cr := _iv(p, "cross")
			if noi and cr != 0 and _crossAltroLato(sgn, bf):
				if cr < 0: # al limite dell'area
					ayf = minf(ayf, (HL - BOX_D - CROSS_FUORI + HL) / L)
				else: # sul palo lontano (il suo lato)
					r[0] = sgn * (GW / 2.0 + PALO_X)
					ayf = (HL - PALO_FONDO + HL) / L
			if not noi and _iv(p, "pressione") < 0:
				ayf += RESTA_SU
		"ATT":
			if noi and _iv(p, "movimento") < 0:
				ayf += INCONTRO_GIU
			if not noi and _iv(p, "pressione") < 0:
				ayf += RESTA_SU
	if ayf != ay0:
		r[1] = (C.clamp_(ayf, 0.04, 0.96) - 0.5) * L * dir
	return r


# ------------------------------------------------------------ senza palla, col pallone nostro
func support(p: R.Player) -> void:
	super(p)
	if phase == "restart":
		_rimessaPortiere(p)
		return
	if not _ha(p) or phase != "play":
		return
	var b := ball
	var tm := p.team
	var c := b.owner
	# anche col pallone in viaggio (passaggio nostro): support() si chiama solo quando attacchiamo
	if (c != null and c.team != tm) or c == p:
		return
	var bf: float = C.clamp_((b.y * dir_(tm) + HL) / L, 0.0, 1.0)
	# chi attacca l'area segue la sua corsa (attacco.gd), tranne l'ala che attacca il secondo palo: va dentro l'area
	if boxRun[tm].has(p) and not _secondoPalo(p, bf):
		return
	var aiuta: bool = helpers[tm].has(p) # d'appoggio al portatore: cambia solo l'attaccante e il secondo palo
	var dir: float = dir_(tm)
	var line: float = maxf(offLine[tm], b.y * dir)
	var ruolo := _ruolo(p)
	if aiuta and ruolo != "ATT" and not _secondoPalo(p, bf):
		return
	match ruolo:
		"ATT":
			var v := _iv(p, "movimento")
			if v < 0: # viene incontro: sotto la linea, verso il pallone
				_sottoLinea(p, line - (INCONTRO_DIETRO_RIF if rifiniture else INCONTRO_DIETRO), INCONTRO_PALLA)
			elif v > 0: # profondità: sempre sulla linea del fuorigioco
				_sullaLinea(p, PROF_GAP)
		"ED", "ES":
			var v2 := _iv(p, "ampiezza")
			if v2 < 0: # ampiezza: anche senza palla resta sulla linea
				p.tx = _lato(p) * (HW - WIDE_GAP)
			elif v2 > 0: # mezzo spazio
				p.tx = _lato(p) * HW * MEZZO_X
		"AD", "AS":
			var sg2 := _lato(p)
			var cr := _iv(p, "cross")
			if cr != 0 and _crossAltroLato(sg2, bf):
				if cr > 0: # secondo palo: in area sul palo lontano
					p.tx = sg2 * (GW / 2.0 + PALO_X)
					_inArea(p, HL - PALO_FONDO)
				else: # attende al limite
					var lim: float = HL - BOX_D - CROSS_FUORI
					if p.ty * dir > lim:
						p.ty = lim * dir
		"COC":
			var ar := _iv(p, "area")
			if ar < 0: # tra le linee: dietro le punte
				var cap2: float = line - TRA_LINEE
				if p.ty * dir > cap2:
					p.ty = cap2 * dir
			elif ar > 0 and bf > INSERIMENTO_DA: # inserimento: col pallone nell'ultimo terzo entra verso il dischetto
				p.tx *= 0.4
				_inArea(p, HL - INSERIMENTO_Y)
		"CC":
			if _iv(p, "mezzala") > 0 and bf > INSERIMENTO_DA: # box to box: arriva al limite dell'area e dentro
				p.tx *= 0.6
				_inArea(p, HL - BOX_D - BOX_DENTRO)


## rimessa dal fondo nostra: posti secondo il rinvio scelto per il portiere
func _rimessaPortiere(p: R.Player) -> void:
	var r := restart
	if r == null or r.team != p.team or (r.type != "gk" and r.type != "goalkick"):
		return
	var v := _iv(gk(p.team), "rinvio")
	if v == 0:
		return
	var dir: float = dir_(p.team)
	var ruolo := _ruolo(p)
	if v > 0: # costruzione dal basso
		match ruolo:
			"DC":
				p.tx = _lato(p) * (BOX_W / 2.0 + COSTR_X)
				p.ty = (-HL + BOX_D - COSTR_Y) * dir
			"CDC":
				p.tx = 0.0
				p.ty = (-HL + BOX_D + COSTR_MED) * dir
			"TD", "TS":
				p.tx = _lato(p) * (HW - WIDE_GAP * 2.0)
				p.ty = (-HL + COSTR_TERZ) * dir
	elif p.pos == "C" or p.pos == "A": # rinvio lungo: centrocampo e attacco salgono per la seconda palla
		var su: float = p.ty * dir + RINVIO_SU
		var cap: float = maxf(offLine[p.team] - 1.0, p.ty * dir) # mai oltre la linea del fuorigioco
		p.ty = minf(su, cap) * dir


func _secondoPalo(p: R.Player, bf: float) -> bool:
	var r := _ruolo(p)
	return (r == "AD" or r == "AS") and _iv(p, "cross") > 0 and _crossAltroLato(_lato(p), bf)


# entra in area fino a `y` (m dalla metà campo nel verso d'attacco): sulla linea del fuorigioco finché il pallone è
# di un compagno (niente fischi), fino in fondo quando parte il nostro passaggio o cross
func _inArea(p: R.Player, y: float) -> void:
	var dir: float = dir_(p.team)
	var volo: bool = ball.owner == null and ball.kick != null and ball.kick.team == p.team
	var lv: float = y if volo else minf(y, maxf(offLine[p.team] - 0.4, ball.y * dir))
	if p.ty * dir < lv:
		p.ty = lv * dir
	p.sprint = C.hyp(p.tx - p.x, p.ty - p.y) > 3.0


# resta almeno fino a `cap` (m nel verso d'attacco) e si sposta verso il pallone di `k`
func _sottoLinea(p: R.Player, cap: float, k: float) -> void:
	var dir: float = dir_(p.team)
	if p.ty * dir > cap:
		p.ty = cap * dir
	p.tx += (ball.x - p.tx) * k


# sale fino alla linea del fuorigioco (meno `gap` metri)
func _sullaLinea(p: R.Player, gap: float) -> void:
	var dir: float = dir_(p.team)
	var lv: float = minf(offLine[p.team] - gap, HL - 6.0)
	if p.ty * dir < lv:
		p.ty = lv * dir
		p.sprint = C.hyp(p.tx - p.x, p.ty - p.y) > 4.0


func istrRunBias(q: R.Player) -> float:
	if not _ha(q):
		return 0.0
	match _ruolo(q):
		"COC":
			var v := _iv(q, "area")
			if v > 0:
				return -INSERIMENTO
			if v < 0:
				return 1000.0 # tra le linee: in area va solo se non c'è nessun altro
		"CC":
			if _iv(q, "mezzala") > 0:
				return -BOX_AREA
			if _iv(q, "mezzala") < 0:
				return 1000.0
		"AD", "AS":
			var cr := _iv(q, "cross")
			if cr != 0 and _crossAltroLato(_lato(q), C.clamp_((ball.y * dir_(q.team) + HL) / L, 0.0, 1.0)):
				return -INSERIMENTO if cr > 0 else 1000.0
		"ED", "ES":
			if _iv(q, "ampiezza") < 0:
				return 1000.0
		"ATT":
			if _iv(q, "movimento") < 0:
				return INSERIMENTO * 0.5 # viene incontro: in area ci va meno spesso
	return 0.0


func istrGambleK(p: R.Player) -> float:
	if not _ha(p) or _ruolo(p) != "ATT":
		return 1.0
	var v := _iv(p, "movimento")
	if v > 0:
		return PROF_TAGLI
	if v < 0:
		return 0.0
	return 1.0


# ------------------------------------------------------------ con la palla
## x verso cui portare palla (NAN = come sempre): Cerca il fondo = sulla fascia fino in fondo; Conduzione interna,
## Accentramento al tiro, Punta la porta = verso il centro
func _guidaX(p: R.Player) -> float:
	if not _ha(p):
		return NAN
	var v := 0
	match _ruolo(p):
		"TD", "TS", "ED", "ES":
			v = _iv(p, "palla_fascia")
		"AD", "AS":
			v = _iv(p, "palla_ala")
		"ATT":
			v = maxi(_iv(p, "palla_att"), 0)
	if v == 0:
		return NAN
	if v < 0:
		if p.y * dir_(p.team) >= HL - AUTO_CROSS_Y:
			return NAN # arrivato in fondo: come sempre (cross)
		return C.sign_(p.x if absf(p.x) > 1.0 else p.bx) * (HW - 4.0)
	return p.x * GUIDA_DENTRO


func istrAutoGx(p: R.Player, gx: float) -> float:
	var g := _guidaX(p)
	return gx if is_nan(g) else g


func istrCarryGx(p: R.Player) -> float:
	return _guidaX(p)


## -1 Gioco a due tocchi / 0 / +1 Conduzione palla (centrali: +1 solo nella propria metà; attaccante: sponda / punta)
func _conPalla(p: R.Player) -> int:
	if not _ha(p):
		return 0
	match _ruolo(p):
		"DC":
			var v := _iv(p, "imposta")
			return v if v < 0 or p.y * dir_(p.team) < 0.0 else 0
		"ATT":
			return _iv(p, "palla_att")
		"CDC", "CC", "COC":
			return _iv(p, "con_palla")
	return 0


func istrWant(p: R.Player, pass_: Variant, want: float, press: float) -> float:
	if press >= PRESS_NEAR and not is_nan(_guidaX(p)) and _conPalla(p) == 0:
		return want * FASCIA_WANT # cerca il fondo / conduzione interna / accentramento: porta palla invece di scaricarla
	var v := _conPalla(p)
	if v < 0 and pass_ != null and float(pass_.safe) > 0.15:
		return maxf(want, SEMPLICE_WANT)
	if v > 0 and press >= PRESS_NEAR:
		return want * (IMPOSTA_WANT if _ruolo(p) == "DC" else PORTA_WANT)
	return want


func istrAutoSpd(p: R.Player, spd: float, pressed: bool) -> float:
	var v := _conPalla(p)
	if v < 0:
		return minf(spd, SEMPLICE_SPD)
	if v > 0 and not pressed:
		return maxf(spd, PORTA_SPD)
	return spd


## rimessa dal fondo della CPU: Rinvio lungo = alto sulla punta più avanzata; Costruzione dal basso = corto al
## difensore libero più vicino (se non c'è, come sempre)
func istrRinvio(p: R.Player) -> bool:
	if p.pos != "P" or not _ha(p):
		return false
	var v := _iv(p, "rinvio")
	if v == 0:
		return false
	var tm := p.team
	var dir: float = dir_(tm)
	var best: R.Player = null
	var bd: float = 1e9
	for q: R.Player in players:
		if q.team != tm or q == p or q.off or q.pos == "P":
			continue
		if v < 0:
			var su: float = -q.y * dir # la punta più avanzata
			if (q.pos == "A" or q.pos == "C") and su < bd:
				bd = su
				best = q
		else:
			var d: float = C.hyp(q.x - p.x, q.y - p.y)
			if q.pos == "D" or _ruolo(q) == "CDC":
				if d < RINVIO_CORTO and d < bd and nearOpp(q.x, q.y, tm) > RINVIO_LIBERO:
					bd = d
					best = q
	if best == null:
		return false
	if v < 0:
		kick(p, {"type": "loft", "tx": best.x, "ty": best.y + dir * 3.0})
	else:
		kick(p, {"type": "ground", "tx": best.x, "ty": best.y})
	return true


# ------------------------------------------------------------ senza palla, col pallone loro
func defend(p: R.Player) -> void:
	super(p)
	if not _ha(p) or phase != "play":
		return
	var b := ball
	var tm := p.team
	var c := b.owner
	if c == null or c.team == tm or p == ctrl[tm] or p == presser[tm] or p == presser2[tm] or p == cover[tm]:
		return
	var dir: float = dir_(tm)
	var own: float = -dir * HL
	var ruolo := _ruolo(p)
	if (ruolo == "ATT" or ruolo == "AD" or ruolo == "AS") and _iv(p, "pressione") > 0:
		if b.y * dir > PRESSA_DA and C.hyp(c.x - p.x, c.y - p.y) < PRESSA_R:
			_pressa(p, c, own, "pressione")
	elif ruolo == "CC" and _iv(p, "pressing") > 0:
		if C.hyp(c.x - p.x, c.y - p.y) < PRESSING_R:
			_pressa(p, c, own, "pressing", PRESSING_GAP)
	elif ruolo == "CC" and _iv(p, "pressing") < 0:
		var an3 := defAnchor(p) # mantiene la posizione: resta vicino al suo posto
		p.tx = an3[0] + (p.tx - an3[0]) * POSIZIONE_SEGUE
		p.ty = an3[1] + (p.ty - an3[1]) * POSIZIONE_SEGUE
	elif ruolo == "DC" or ruolo == "CDC" or ruolo == "TD" or ruolo == "TS":
		var mv := _iv(p, "marcatura")
		if mv > 0:
			_marcaStretto(p, c, own)
		elif mv < 0:
			var an2 := defAnchor(p) # copre: resta vicino al suo posto, mai più su
			p.tx = an2[0] + (p.tx - an2[0]) * COPRE_SEGUE
			var ty_f: float = minf(p.ty * dir, an2[1] * dir)
			p.ty = (an2[1] * dir + (ty_f - an2[1] * dir) * COPRE_SEGUE) * dir if ty_f < an2[1] * dir else ty_f * dir


# davanti al portatore (tra lui e la nostra porta); se un compagno con la stessa istruzione è già più vicino, sull'avversario più vicino
func _pressa(p: R.Player, c: R.Player, own: float, chiave: String, gap: float = PRESSA_GAP) -> void:
	var tm := p.team
	var bersaglio: R.Player = c
	for q: R.Player in players:
		if q != p and q.team == tm and not q.off and _ha(q) and _iv(q, chiave) > 0 and C.hyp(c.x - q.x, c.y - q.y) < C.hyp(c.x - p.x, c.y - p.y):
			bersaglio = _avversarioVicino(p, c)
			break
	if bersaglio == null:
		return
	var ux: float = -bersaglio.x
	var uy: float = own - bersaglio.y
	var n: float = C.orf(C.hyp(ux, uy), 1.0)
	p.tx = bersaglio.x + ux / n * gap
	p.ty = bersaglio.y + uy / n * gap
	p.sprint = true


# l'avversario che stava già seguendo (il più vicino al posto scelto dal motore: anche l'uomo assegnato dello stile A
# uomo), purché entro STRETTA_R dal suo posto: tra lui e la porta, un po' verso il pallone (anticipo)
func _marcaStretto(p: R.Player, c: R.Player, own: float) -> void:
	var b := ball
	var an := defAnchor(p)
	var mo: R.Player = null
	var md: float = 1e9
	for o: R.Player in players:
		if o.team != p.team and not o.off and o.pos != "P" and o != c and C.hyp(o.x - an[0], o.y - an[1]) < STRETTA_R:
			var d: float = C.hyp(o.x - p.tx, o.y - p.ty)
			if d < md:
				md = d
				mo = o
	if mo == null:
		return
	var gx: float = -mo.x
	var gy: float = own - mo.y
	var gn: float = C.orf(C.hyp(gx, gy), 1.0)
	var bx: float = b.x - mo.x
	var by: float = b.y - mo.y
	var bn: float = C.orf(C.hyp(bx, by), 1.0)
	var ux: float = gx / gn * (1.0 - STRETTA_PALLA) + bx / bn * STRETTA_PALLA
	var uy: float = gy / gn * (1.0 - STRETTA_PALLA) + by / bn * STRETTA_PALLA
	var un: float = C.orf(C.hyp(ux, uy), 1.0)
	p.tx = mo.x + ux / un * STRETTA_GAP
	p.ty = mo.y + uy / un * STRETTA_GAP
	p.sprint = C.hyp(p.tx - p.x, p.ty - p.y) > STRETTA_CORSA


# avversario (non portiere, non il portatore) più vicino a p
func _avversarioVicino(p: R.Player, c: R.Player) -> R.Player:
	var best: R.Player = null
	var bd: float = 1e9
	for o: R.Player in players:
		if o.team != p.team and not o.off and o.pos != "P" and o != c:
			var d: float = C.hyp(o.x - p.x, o.y - p.y)
			if d < bd:
				bd = d
				best = o
	return best


# ------------------------------------------------------------ portiere
func gkAI(p: R.Player) -> void:
	super(p)
	if not _ha(p) or phase != "play" or ball.shot != null:
		return
	var ch: R.Chase = chase[p.team]
	if ch != null and ch.p == p:
		return
	var dir: float = dir_(p.team)
	var own: float = -dir * HL
	var c := ball.owner
	if att == p.team and (c == null or c.team == p.team):
		var lv := _iv(p, "libero")
		if lv < 0: # classico: sulla linea
			p.ty = own + dir * minf((p.ty - own) * dir, CLASSICO_MAX)
		elif lv > 0: # libero: fuori area, dietro l'ultimo difensore
			var ultimo: float = 1e9
			for q: R.Player in players:
				if q.team == p.team and q != p and not q.off:
					ultimo = minf(ultimo, (q.y - own) * dir)
			var dist: float = minf(ultimo * LIBERO_K, LIBERO_MAX)
			if dist > (p.ty - own) * dir:
				p.ty = own + dir * dist
				p.tx *= 0.5
		return
	var v := _iv(p, "uscite")
	if v == 0:
		return
	var k: float = USCITE_FUORI[0] if v < 0 else USCITE_FUORI[1]
	p.tx *= k
	p.ty = own + (p.ty - own) * k


func gkClaimBonus(g: R.Player) -> float:
	var b := super(g)
	return b + USCITE_PRESA * _iv(g, "uscite") if _ha(g) else b
