# Istruzioni ai giocatori (Luis 2026-11-28): per ogni ruolo tre "istruzioni", una per momento (Con la palla, Fase
# offensiva, Fase difensiva), ognuna con tre scelte (quella in mezzo = Equilibrato = come sempre) dai nomi tecnici
# (Sovrapposizione, Regista basso, Box to box, Attacco della profondità, Marcatura stretta, Costruzione dal basso, ...).
#
# Solo dati e funzioni pure (niente grafica, niente numeri casuali del motore). Dove valgono:
# - carriera: `s.istruzioni` = {"<id>": {chiave: scelta}} (campo nuovo, assente = tutto equilibrato);
#   Carriera.squadraPartita mette nella copia di ogni giocatore `istr` = {chiave: scelta};
# - squadre della CPU: per_squadra(stili, ruoli dei posti, seme) secondo i loro stili (Carriera.avversarioPartita);
# - motore: sim/istruzioni_gioco.gd legge p.src.istr col ruolo del posto (p.ruolo). Senza `istr`, o con le scelte di
#   mezzo, il motore è identico a prima (nessun ramo nuovo).
extends RefCounted

## compiti del ruolo (Luis 2026-12-06, i ruoli di FC): chiave "compito" nelle stesse istruzioni del posto
const Compiti := preload("compiti.gd")

## chiave → [nome dell'istruzione, [scelta, nome, spiegazione] × 3]; la seconda scelta è quella di sempre.
## Riordinate il 2026-11-28 (Luis: "per ogni giocatore comportamento con la palla, senza palla in azione offensiva e
## difensivo", "nomi più tecnici"): ogni ruolo ha tre istruzioni, una per momento, e il nome dell'istruzione è il
## momento (Con la palla / Fase offensiva / Fase difensiva); le due scelte ai lati sono opposte.
const CON_PALLA := "Con la palla"
const OFFENSIVA := "Fase offensiva"
const DIFENSIVA := "Fase difensiva"
const ISTRUZIONI := {
	# ---- con la palla
	"rinvio": [CON_PALLA, [
		["lungo", "Rinvio lungo", "Rinvia lontano verso le punte; la squadra sale per la seconda palla."],
		["equilibrato", "Equilibrato", "Corto o lungo secondo chi è libero."],
		["corto", "Costruzione dal basso", "Gioca corto: i centrali si aprono ai lati dell'area e il mediano viene a prendere palla."]]],
	"palla_fascia": [CON_PALLA, [
		["fondo", "Cerca il fondo", "Col pallone corre lungo la fascia fino in fondo per il cross."],
		["equilibrato", "Equilibrato", "Avanza dove c'è spazio."],
		["accentra", "Conduzione interna", "Col pallone stringe verso il centro e cerca il passaggio dentro."]]],
	"palla_ala": [CON_PALLA, [
		["fondo", "Cerca il fondo", "Col pallone va sul fondo per il cross."],
		["equilibrato", "Equilibrato", "Fondo o dentro secondo lo spazio."],
		["rientra", "Accentramento al tiro", "Col pallone rientra verso il centro e cerca la porta."]]],
	"palla_att": [CON_PALLA, [
		["sponda", "Gioco di sponda", "Protegge palla spalle alla porta e scarica sui compagni."],
		["equilibrato", "Equilibrato", "Passa o avanza secondo lo spazio."],
		["punta", "Punta la porta", "Col pallone va dritto verso la porta."]]],
	"imposta": [CON_PALLA, [
		["semplice", "Appoggio corto", "Passa subito al compagno più vicino."],
		["equilibrato", "Equilibrato", "Passa o avanza secondo lo spazio."],
		["imposta", "Conduzione in avanti", "Se ha spazio sale col pallone fino a centrocampo."]]],
	"con_palla": [CON_PALLA, [
		["semplice", "Gioco a due tocchi", "Stop e passaggio: cerca subito il compagno libero."],
		["equilibrato", "Equilibrato", "Passa o avanza secondo lo spazio."],
		["porta", "Conduzione palla", "Punta l'uomo e avanza col pallone."]]],
	# ---- fase offensiva (la palla ce l'ha un compagno)
	"libero": [OFFENSIVA, [
		["classico", "Portiere classico", "Resta in porta anche quando attacchiamo."],
		["equilibrato", "Equilibrato", "Esce un po' quando la squadra sale."],
		["libero", "Portiere libero", "Quando attacchiamo sale fuori area e copre lo spazio dietro la difesa."]]],
	"spinta": [OFFENSIVA, [
		["bloccato", "Terzino bloccato", "Resta dietro coi centrali anche quando attacchiamo."],
		["equilibrato", "Equilibrato", "Sale e torna secondo l'azione."],
		["sovrapposizione", "Sovrapposizione", "Corre sulla fascia oltre il compagno e arriva fino al fondo."]]],
	"salita": [OFFENSIVA, [
		["linea", "Resta in linea", "Quando attacchiamo resta basso, vicino alla sua porta."],
		["equilibrato", "Equilibrato", "Sale un po' con la squadra."],
		["sale", "Difesa alta", "Quando attacchiamo si alza fino a metà campo."]]],
	"mediano": [OFFENSIVA, [
		["abbassa", "Regista basso", "Quando abbiamo palla scende tra i due centrali e fa partire l'azione."],
		["equilibrato", "Equilibrato", "Resta davanti alla difesa e sale un po' con la manovra."],
		["accompagna", "Accompagna la manovra", "Sale con la squadra fino a centrocampo e oltre."]]],
	"mezzala": [OFFENSIVA, [
		["copertura", "Mezzala di copertura", "Resta dietro la palla a proteggere la difesa."],
		["equilibrato", "Equilibrato", "Tiene il suo posto a centrocampo."],
		["box", "Box to box", "Corre da un'area all'altra e si inserisce in area quando attacchiamo."]]],
	"ampiezza": [OFFENSIVA, [
		["linea", "Ampiezza", "Resta sulla linea laterale e allarga il gioco."],
		["equilibrato", "Equilibrato", "Un po' largo e un po' dentro, secondo l'azione."],
		["dentro", "Attacca il mezzo spazio", "Stringe tra il terzino e il centrale avversario."]]],
	"area": [OFFENSIVA, [
		["tra_linee", "Gioca tra le linee", "Resta dietro le punte ad aspettare il pallone, non entra in area."],
		["equilibrato", "Equilibrato", "Entra in area quando serve."],
		["inserimento", "Inserimento in area", "Sale vicino alle punte ed entra in area sui cross e sui tiri."]]],
	"cross": [OFFENSIVA, [
		["fuori", "Attende al limite", "Col pallone sull'altra fascia resta fuori area per la respinta."],
		["equilibrato", "Equilibrato", "Entra in area quando serve."],
		["secondo_palo", "Attacca il secondo palo", "Col pallone sull'altra fascia entra in area sul palo lontano."]]],
	"movimento": [OFFENSIVA, [
		["incontro", "Viene incontro", "Si abbassa verso il pallone e fa da appoggio, niente tagli alle spalle."],
		["equilibrato", "Equilibrato", "Un po' in profondità e un po' incontro."],
		["profondita", "Attacco della profondità", "Sempre sul filo del fuorigioco, scatta alle spalle dei difensori."]]],
	# ---- fase difensiva (la palla ce l'hanno loro)
	"uscite": [DIFENSIVA, [
		["pali", "Resta sulla linea", "Esce solo sui palloni sicuri."],
		["equilibrato", "Equilibrato", "Esce quando arriva prima degli attaccanti."],
		["esce", "Uscite alte", "Anticipa cross e lanci, anche rischiando."]]],
	"marcatura": [DIFENSIVA, [
		["copre", "Copertura della profondità", "Resta dietro a coprire lo spazio alle spalle, non esce mai."],
		["equilibrato", "Equilibrato", "Difende la sua zona."],
		["stretta", "Marcatura stretta", "Sta attaccato all'avversario vicino e prova ad anticiparlo."]]],
	"pressing": [DIFENSIVA, [
		["posizione", "Mantiene la posizione", "Resta nella sua zona e chiude le linee di passaggio."],
		["equilibrato", "Equilibrato", "Pressa quando il pallone è vicino."],
		["pressa", "Pressione sul portatore", "Esce forte su chi ha il pallone nella sua zona."]]],
	"ripiego": [DIFENSIVA, [
		["alto", "Resta alto in transizione", "Quando perdiamo palla resta su, pronto al contropiede."],
		["equilibrato", "Equilibrato", "Torna secondo l'azione."],
		["torna", "Ripiegamento difensivo", "Quando perdiamo palla rincorre e aiuta il terzino del suo lato."]]],
	"ripiego_coc": [DIFENSIVA, [
		["alto", "Resta alto in transizione", "Quando la palla è loro resta su, pronto a ripartire."],
		["equilibrato", "Equilibrato", "Tiene il suo posto dietro le punte."],
		["aiuta", "Ripiega a centrocampo", "Quando la palla è loro torna ad aiutare i centrocampisti."]]],
	"pressione": [DIFENSIVA, [
		["resta", "Resta alto in transizione", "Quando la palla è loro resta su, pronto al contropiede."],
		["equilibrato", "Equilibrato", "Pressa solo quando il pallone è vicino."],
		["pressa", "Pressione sui difensori", "Va addosso ai difensori quando impostano."]]],
}

## ruolo del posto → istruzioni che si possono dare: con la palla, fase offensiva, fase difensiva
const DEL_RUOLO := {
	"P": ["rinvio", "libero", "uscite"],
	"TD": ["palla_fascia", "spinta", "marcatura"], "TS": ["palla_fascia", "spinta", "marcatura"],
	"DC": ["imposta", "salita", "marcatura"],
	"CDC": ["con_palla", "mediano", "marcatura"],
	"CC": ["con_palla", "mezzala", "pressing"],
	"ED": ["palla_fascia", "ampiezza", "ripiego"], "ES": ["palla_fascia", "ampiezza", "ripiego"],
	"COC": ["con_palla", "area", "ripiego_coc"],
	"AD": ["palla_ala", "cross", "pressione"], "AS": ["palla_ala", "cross", "pressione"],
	"ATT": ["palla_att", "movimento", "pressione"],
}


## istruzioni del ruolo (chiavi), [] se il ruolo non ne ha
static func del_ruolo(ruolo: String) -> Array:
	return DEL_RUOLO.get(ruolo, [])


## scelta di mezzo (= come sempre) dell'istruzione
static func base(chiave: String) -> String:
	return String(ISTRUZIONI[chiave][1][1][0]) if ISTRUZIONI.has(chiave) else ""


## scelte possibili [scelta, nome, spiegazione] dell'istruzione
static func scelte(chiave: String) -> Array:
	return ISTRUZIONI[chiave][1] if ISTRUZIONI.has(chiave) else []


## momento dell'istruzione (CON_PALLA, OFFENSIVA, DIFENSIVA); "" se non esiste
static func momento(chiave: String) -> String:
	return String(ISTRUZIONI[chiave][0]) if ISTRUZIONI.has(chiave) else ""


## Con la palla e Fase offensiva vengono dal compito (Luis 2026-12-12: "non la sceglie più il giocatore ma deriva
## dalle tipologie"), la Fase difensiva resta di chi gioca: istruzioni d con quelle due rimesse come le vuole il
## compito di d (Standard = Equilibrato). Se la fase difensiva è quella di mezzo prende quella del compito.
static func dal_compito(d: Variant, ruolo: String) -> Dictionary:
	var r := pulisci(d)
	var valore: Variant = r.get(Compiti.CHIAVE)
	var dal_c := Compiti.istruzioni(ruolo, valore)
	for k: String in r.keys():
		if k != Compiti.CHIAVE and momento(k) != DIFENSIVA:
			r.erase(k)
	for k: String in dal_c:
		if momento(k) != DIFENSIVA or not r.has(k):
			r[k] = dal_c[k]
	return pulisci(r)


## spiegazione di quello che il compito fa con la palla e in fase offensiva (righe "Con la palla: ...")
static func righe_compito(ruolo: String, valore: Variant) -> Array:
	var dal_c := Compiti.istruzioni(ruolo, valore)
	var out: Array = []
	for k: String in del_ruolo(ruolo):
		if momento(k) == DIFENSIVA:
			continue
		var v: String = String(dal_c.get(k, base(k)))
		for sc: Array in scelte(k):
			if sc[0] == v:
				out.append([nome(k), String(sc[1]), String(sc[2])])
	return out


static func nome(chiave: String) -> String:
	return String(ISTRUZIONI[chiave][0]) if ISTRUZIONI.has(chiave) else ""


## nome della scelta (es. "Offensivo"); "" se non esiste
static func nome_scelta(chiave: String, scelta: String) -> String:
	for s: Array in scelte(chiave):
		if s[0] == scelta:
			return String(s[1])
	return ""


static func valida(chiave: String, scelta: Variant) -> bool:
	if chiave == Compiti.CHIAVE:
		return Compiti.valido(scelta)
	return scelta is String and nome_scelta(chiave, scelta) != ""


## scelta del giocatore per l'istruzione (dal suo `istr`, quello che il motore riceve): quella di mezzo se manca
static func di(istr: Variant, chiave: String) -> String:
	if istr is Dictionary and valida(chiave, istr.get(chiave)):
		return String(istr[chiave])
	return base(chiave)


## la scelta del giocatore spinge verso la prima (-1), la terza (+1) o è quella di mezzo (0)
static func verso(istr: Variant, chiave: String) -> int:
	var sc := scelte(chiave)
	var v := di(istr, chiave)
	if sc.is_empty() or v == String(sc[1][0]):
		return 0
	return -1 if v == String(sc[0][0]) else 1


## solo le istruzioni valide e diverse da quella di mezzo (quelle che si salvano e vanno nel motore)
static func pulisci(istr: Variant) -> Dictionary:
	var r := {}
	if istr is Dictionary:
		for k: Variant in istr:
			if k is String and valida(k, istr[k]) and istr[k] != base(k):
				r[k] = istr[k]
	return r


## riga breve per il pannello del giocatore: "Spinta: Offensivo · ..." (solo le istruzioni del ruolo); "" se tutte di mezzo
static func testo(istr: Variant, ruolo: String) -> String:
	var pezzi: Array = []
	var nc := Compiti.nomi(ruolo, istr.get(Compiti.CHIAVE) if istr is Dictionary else null)
	if not nc.is_empty():
		pezzi.append("%s · %s" % nc)
	for k: String in del_ruolo(ruolo):
		var v := di(istr, k)
		if v != base(k):
			pezzi.append("%s: %s" % [nome(k), nome_scelta(k, v)])
	return " · ".join(pezzi)


# ---------------------------------------------------------------- squadre della CPU
## istruzioni dei giocatori della CPU, posto per posto, secondo gli stili della squadra (un po' a caso col seme, così le
## squadre non sono tutte uguali): [{chiave: scelta}] × posti. stile_att/stile_dif come in sim/stili.gd
static func per_squadra(stile_att: String, stile_dif: String, ruoli: Array, seme: int) -> Array:
	var spinge := {} # chiave → -1 / +1 preferito dallo stile
	match stile_att:
		"fasce":
			spinge.merge({"spinta": 1, "ampiezza": -1, "palla_ala": -1, "palla_fascia": -1, "cross": 1})
		"contropiede":
			spinge.merge({"movimento": 1, "pressione": -1, "con_palla": 1, "mezzala": 1, "palla_att": 1, "rinvio": -1,
				"ripiego": -1})
		"possesso":
			spinge.merge({"area": -1, "movimento": -1, "palla_fascia": 1, "mediano": -1, "con_palla": -1, "imposta": 1,
				"rinvio": 1, "libero": 1})
		"lanci":
			spinge.merge({"movimento": -1, "area": 1, "imposta": -1, "rinvio": -1, "palla_att": -1})
	match stile_dif:
		"pressing":
			spinge.merge({"pressione": 1, "marcatura": 1, "uscite": 1, "pressing": 1, "libero": 1})
		"catenaccio":
			spinge.merge({"spinta": -1, "marcatura": -1, "ripiego": 1, "ripiego_coc": 1, "mezzala": -1, "uscite": -1,
				"salita": -1})
		"uomo":
			spinge.merge({"marcatura": 1})
		"fuorigioco":
			spinge.merge({"uscite": 1, "salita": 1, "libero": 1})
	var out: Array = []
	for i in ruoli.size():
		var d := {}
		for k: String in del_ruolo(String(ruoli[i])):
			var h := _hash(seme, i * 16 + k.length() * 7 + k.unicode_at(0)) % 100
			var v := 0
			if spinge.has(k):
				v = int(spinge[k]) if h < 70 else 0 # lo stile si vede nel 70% dei giocatori
			elif h < 15:
				v = -1
			elif h >= 85:
				v = 1
			if v != 0:
				d[k] = String(scelte(k)[1 + v][0])
		out.append(d)
	return out


static func _hash(a: int, b: int) -> int:
	var h := (a * 374761393 + b * 668265263) & 0x7fffffff
	h = ((h ^ (h >> 13)) * 1274126177) & 0x7fffffff
	return h ^ (h >> 16)
