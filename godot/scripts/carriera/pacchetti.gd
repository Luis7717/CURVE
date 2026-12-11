# Pacchetti di giocatori (Luis 2026-12-01: "metti il mercato da parte... coi crediti si aprono i pacchetti coi
# giocatori", "un po' stile fut", "i giocatori poi si possono solo scartare per crediti, in base al livello").
#
# Crediti = i soldi della carriera (s.money, Luis: "soldi = crediti"): partite, premi e obiettivi danno crediti
# come prima, più il bonus dell'accesso giornaliero (accesso()). Si compra un pacchetto, si apre subito
# (animazione in scripts/menu/apertura_pacchetto.gd) e per ogni giocatore uscito si sceglie Tieni (entra in rosa:
# senza limite, in panchina se c'è posto o in tribuna, Carriera.rosaInfinita), Potenzia (doppione di uno che ho già) o Scarta (crediti secondo la valutazione,
# scarto()). Anche quelli della rosa si possono solo scartare (Rosa → Scarta): stesse regole della vecchia vendita
# (mai il campione, almeno 14 in rosa e un portiere: Carriera.motivoNonVendibile).
#
# Catalogo: i giocatori dei pacchetti sono un elenco fisso per carriera (giocatore(): valutazione + indice → sempre
# lo stesso nome, ruolo e statistiche, dal seme semeB), così lo stesso giocatore si può ritrovare. Il doppione di
# uno che è già in rosa non entra una seconda volta: lo potenzia (Luis: "con un doppio diventa +1, poi servono 2
# doppi per andare a +3, poi 3 e arriva a +5. Poi non sale più e si scartano"), DOPPI_LIVELLI.
#
# Giocatore assicurato (Luis: "dopo il 10mo pack di ogni tipologia si trova un giocatore assicurato forte"): ogni
# 10° pacchetto dello stesso tipo il primo giocatore viene dalla fascia ASSICURATO del tipo. Pacchetto speciale
# del weekend (solo sabato e domenica, ora del telefono): assicurato da 90 in su.
#
# Stato nella carriera: s.pacchetti = {aperti: quanti pacchetti aperti in tutto, benvenuto: true se il pacchetto
# di benvenuto (gratis, uno solo) è già stato preso, conta: {tipo: quanti aperti di quel tipo}, accesso: {giorno:
# "AAAA-MM-GG" dell'ultimo bonus, serie: giorni di fila}, attesa: {tipo, giocatori: [...]} = pacchetto aperto con
# giocatori ancora da scegliere (resta anche chiudendo l'app), null se nessuno}. Prove: tests/test_pacchetti.gd.
extends RefCounted

const JS := preload("res://scripts/carriera/js.gd")
const Asp := preload("res://scripts/carriera/aspetto.gd")
const Sotto := preload("res://sim/sottostat.gd")
const Nazioni := preload("res://scripts/carriera/nazioni.gd")
const Ruoli := preload("res://sim/ruoli.gd")

## il mercato con le squadre resta nel codice ma non si vede (Luis 2026-12-01): niente casella nell'hub, niente
## offerte dopo le partite, nella Rosa "Scarta" al posto di "Cerca acquirenti"
const MERCATO_VISIBILE := false

## rarità della carta secondo la valutazione (come le carte di bronzo, argento e oro)
const BRONZO_MAX := 64
const ARGENTO_MAX := 74
const ORO_MAX := 84             # da 85 in su: fuoriclasse
## seconde scelte delle carte per rarità (Luis 2026-12-11: "i bronzo non hanno seconde scelte, gli argento una",
## oro 2, fuoriclasse 3; Ruoli.SECONDE_CARTE)
const SECONDE_RARITA := {"bronzo": 0, "argento": 1, "oro": 2, "fuoriclasse": 3}
const NOMI_RARITA := {"bronzo": "Bronzo", "argento": "Argento", "oro": "Oro", "fuoriclasse": "Fuoriclasse"}

## crediti dello scarto: SCARTO_BASE × SCARTO_CRESCITA^(valutazione − 50); 50 → 10, 60 → 31, 70 → 96, 80 → 300,
## 85 → 529. Molto meno di quanto costa in media dal pacchetto (non conviene comprare per scartare)
const SCARTO_BASE := 10.0
const SCARTO_CRESCITA := 1.12
const SCARTO_MIN := 5

## fasce di valutazione: [minimo, massimo, peso]
const F_BRONZO := [[46, 58, 75], [59, 64, 21], [65, 68, 4]]
const F_ARGENTO := [[60, 66, 58], [67, 72, 34], [73, 77, 8]]
const F_ORO := [[68, 73, 52], [74, 78, 37], [79, 84, 10], [85, 88, 1]]
const F_TOP := [[80, 84, 82], [85, 90, 18]]
const F_SPECIALE := [[82, 86, 70], [87, 90, 25], [91, 94, 5]]

## pacchetti: id → {nome, prezzo, giocatori: [fasce di ogni giocatore], testo, assicurato: fascia ogni 10°}
const TIPI := {
	"benvenuto": {"nome": "Benvenuto", "prezzo": 0, "giocatori": [F_ARGENTO, F_BRONZO, F_BRONZO, F_BRONZO, F_BRONZO],
		"testo": "Gratis, uno solo: 5 giocatori per partire", "assicurato": []},
	"bronzo": {"nome": "Bronzo", "prezzo": 120, "giocatori": [F_BRONZO, F_BRONZO, F_BRONZO],
		"testo": "3 giocatori, quasi tutti di bronzo", "assicurato": [[70, 74, 1]]},
	"argento": {"nome": "Argento", "prezzo": 450, "giocatori": [F_ARGENTO, F_ARGENTO, F_ARGENTO],
		"testo": "3 giocatori d'argento, a volte un oro", "assicurato": [[75, 79, 1]]},
	"oro": {"nome": "Oro", "prezzo": 1500, "giocatori": [F_ORO, F_ORO, F_ORO],
		"testo": "3 giocatori d'oro, raramente un fuoriclasse", "assicurato": [[80, 84, 1]]},
	"campioni": {"nome": "Campioni", "prezzo": 4500, "giocatori": [F_TOP, F_ORO, F_ORO, F_ORO],
		"testo": "4 ori, uno sicuro da 80 in su", "assicurato": [[85, 89, 1]]},
	"speciale": {"nome": "Weekend", "prezzo": 8000, "giocatori": [F_SPECIALE, F_TOP, F_TOP, F_ORO],
		"testo": "Solo sabato e domenica: 4 giocatori dall'80 in su", "assicurato": [[90, 94, 1]]},
}
const ORDINE := ["bronzo", "argento", "oro", "campioni"]
const OGNI := 10                # ogni 10° pacchetto di un tipo: giocatore assicurato
## doppioni che servono (in tutto) per ogni potenziamento: [doppioni, punti di valutazione in più]
const DOPPI_LIVELLI := [[1, 1], [3, 3], [6, 5]]
## bonus dell'accesso giornaliero: BASE + PER_GIORNO × (giorni di fila − 1), al massimo MAX (dal 7° giorno di fila)
const ACCESSO_BASE := 60
const ACCESSO_PER_GIORNO := 15
const ACCESSO_MAX := 150
## gruppo (P/D/C/A) di ogni giocatore, coi pesi: un portiere ogni tanto, più centrocampisti
const GRUPPI := [["P", 1], ["D", 3], ["C", 4], ["A", 3]]
## ruoli per gruppo: stessi pesi della rosa nuova (Carriera.ROSA_NUOVA)
const RUOLI := {"P": ["P"], "D": ["DC", "DC", "TS", "TD"], "C": ["CC", "CC", "ES", "ED", "CDC", "COC"], "A": ["ATT", "ATT", "AS", "AD"]}


# ---------------------------------------------------------------- stato
## s.pacchetti con le chiavi mancanti (salvataggi vecchi): chiamata da Carriera.novita()
static func prepara(s: Dictionary) -> void:
	var pk: Variant = s.get("pacchetti")
	if not pk is Dictionary:
		pk = {}
	if not JS.is_integer(pk.get("aperti")):
		pk["aperti"] = 0
	if not pk.get("benvenuto") is bool:
		pk["benvenuto"] = false
	if not pk.get("conta") is Dictionary:
		pk["conta"] = {}
	if not pk.get("accesso") is Dictionary:
		pk["accesso"] = {"giorno": "", "serie": 0}
	var at: Variant = pk.get("attesa")
	if not (at is Dictionary and at.get("giocatori") is Array and not (at.giocatori as Array).is_empty()):
		pk["attesa"] = null
	s["pacchetti"] = pk


static func stato(s: Dictionary) -> Dictionary:
	if not s.get("pacchetti") is Dictionary or not s.pacchetti.has("conta"):
		prepara(s)
	return s.pacchetti


## sabato o domenica (giorno della settimana del telefono, 0 = domenica)
static func weekend(giorno_settimana: int = -1) -> bool:
	var g := giorno_settimana if giorno_settimana >= 0 else int(Time.get_datetime_dict_from_system().weekday)
	return g == 0 or g == 6


## pacchetti mostrati nel negozio: il benvenuto finché non è stato preso, gli altri, lo speciale nel weekend
static func in_vendita(s: Dictionary, giorno_settimana: int = -1) -> Array:
	var out: Array = []
	if not bool(stato(s).benvenuto):
		out.append("benvenuto")
	if weekend(giorno_settimana):
		out.append("speciale")
	out.append_array(ORDINE)
	return out


## quanti pacchetti di questo tipo mancano al prossimo giocatore assicurato (1 = il prossimo)
static func mancano(s: Dictionary, tipo: String) -> int:
	var n := int(stato(s).conta.get(tipo, 0))
	return OGNI - (n % OGNI)


# ---------------------------------------------------------------- rarità e scarto
static func rarita(ovr: int) -> String:
	if ovr <= BRONZO_MAX:
		return "bronzo"
	if ovr <= ARGENTO_MAX:
		return "argento"
	if ovr <= ORO_MAX:
		return "oro"
	return "fuoriclasse"


static func scarto_ovr(ovr: int) -> int:
	return maxi(SCARTO_MIN, JS.jround(SCARTO_BASE * pow(SCARTO_CRESCITA, ovr - 50)))


## crediti dello scarto di un giocatore (secondo la sua valutazione)
static func scarto(c: RefCounted, p: Dictionary) -> int:
	return scarto_ovr(int(c.overall(p)))


# ---------------------------------------------------------------- probabilità
## probabilità di ogni rarità per una carta che esce da queste fasce ([minimo, massimo, peso], valutazione uguale
## per tutti i numeri della fascia, come _pesca): {bronzo, argento, oro, fuoriclasse} da 0 a 1
static func probabilita_fasce(fasce: Array) -> Dictionary:
	var out := {"bronzo": 0.0, "argento": 0.0, "oro": 0.0, "fuoriclasse": 0.0}
	var tot := 0.0
	for f: Array in fasce:
		tot += float(f[2])
	if tot <= 0.0:
		return out
	for f: Array in fasce:
		var n := int(f[1]) - int(f[0]) + 1
		for ovr in range(int(f[0]), int(f[1]) + 1):
			out[rarita(ovr)] += float(f[2]) / tot / n
	return out


## probabilità del pacchetto (Luis 2026-12-03, "metti le probabilità dei pacchetti"): per ogni carta la rarità
## (carte: [{bronzo, argento, oro, fuoriclasse, min, max}]) e la probabilità di trovare almeno una carta di quella
## rarità o migliore (almeno: {argento, oro, fuoriclasse}); assicurato = fascia del giocatore assicurato ogni OGNI
## pacchetti ([] = nessuno). Il pacchetto assicurato non è contato nelle probabilità normali.
static func probabilita(tipo: String) -> Dictionary:
	var info: Dictionary = TIPI.get(tipo, {})
	var carte: Array = []
	var nessuno := {"argento": 1.0, "oro": 1.0, "fuoriclasse": 1.0}
	for fasce: Array in info.get("giocatori", []):
		var pr := probabilita_fasce(fasce)
		var lo := 99
		var hi := 0
		for f: Array in fasce:
			lo = mini(lo, int(f[0]))
			hi = maxi(hi, int(f[1]))
		pr["min"] = lo
		pr["max"] = hi
		carte.append(pr)
		nessuno.argento *= 1.0 - (pr.argento + pr.oro + pr.fuoriclasse)
		nessuno.oro *= 1.0 - (pr.oro + pr.fuoriclasse)
		nessuno.fuoriclasse *= 1.0 - pr.fuoriclasse
	var almeno := {}
	for k: String in nessuno:
		almeno[k] = 1.0 - float(nessuno[k])
	return {"carte": carte, "almeno": almeno, "assicurato": info.get("assicurato", [])}


# ---------------------------------------------------------------- accesso giornaliero
## bonus del primo accesso del giorno (oggi = "AAAA-MM-GG"; vuoto = data del telefono): ritorna {crediti, serie}
## o {} se oggi è già stato dato. Giorni di fila: se l'ultimo accesso era ieri la serie continua, sennò riparte
static func accesso(c: RefCounted, oggi: String = "") -> Dictionary:
	var s: Dictionary = c.s
	var a: Dictionary = stato(s).accesso
	var d := oggi if oggi != "" else Time.get_date_string_from_system()
	if str(a.get("giorno", "")) == d:
		return {}
	var ieri := Time.get_date_string_from_unix_time(Time.get_unix_time_from_datetime_string(d) - 86400)
	var serie := int(a.get("serie", 0)) + 1 if str(a.get("giorno", "")) == ieri else 1
	var cr := mini(ACCESSO_MAX, ACCESSO_BASE + ACCESSO_PER_GIORNO * (serie - 1))
	a["giorno"] = d
	a["serie"] = serie
	s.money = int(s.money) + cr
	c.save()
	return {"crediti": cr, "serie": serie}


# ---------------------------------------------------------------- aprire
## perché non si può aprire ("" = si può): crediti, un pacchetto già aperto da finire, benvenuto già preso,
## speciale fuori dal weekend
static func motivo(c: RefCounted, tipo: String, giorno_settimana: int = -1) -> String:
	var s: Dictionary = c.s
	if not TIPI.has(tipo):
		return "Pacchetto sconosciuto"
	if stato(s).attesa != null:
		return "Finisci prima il pacchetto aperto"
	if tipo == "benvenuto" and bool(stato(s).benvenuto):
		return "Il pacchetto di benvenuto si apre una volta sola"
	if tipo == "speciale" and not weekend(giorno_settimana):
		return "Il pacchetto Weekend c'è solo sabato e domenica"
	if int(s.money) < int(TIPI[tipo].prezzo):
		return "Crediti insufficienti"
	return ""


## compra e apre il pacchetto: toglie i crediti, pesca i giocatori dal catalogo e li mette in attesa
## (s.pacchetti.attesa). Ritorna i giocatori (dal più forte al più debole, come si rivelano) o [] se non si può
static func apri(c: RefCounted, tipo: String, giorno_settimana: int = -1) -> Array:
	if motivo(c, tipo, giorno_settimana) != "":
		return []
	var s: Dictionary = c.s
	var pk := stato(s)
	var n := int(pk.conta.get(tipo, 0)) + 1
	var r := JS.rng32(Asp.hash32("pacchetto", s.get("semeB", 0), int(pk.aperti), tipo))
	var giocatori: Array = []
	var fasce_tutte: Array = TIPI[tipo].giocatori
	for i in fasce_tutte.size():
		var fasce: Array = fasce_tutte[i]
		var assicurato := i == 0 and n % OGNI == 0 and not (TIPI[tipo].assicurato as Array).is_empty()
		if assicurato:
			fasce = TIPI[tipo].assicurato
		var p := _pesca(c, fasce, r)
		if assicurato:
			p["assicurato"] = true
		giocatori.append(p)
	giocatori.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(c.overall(a)) > int(c.overall(b)))
	s.money = int(s.money) - int(TIPI[tipo].prezzo)
	pk.aperti = int(pk.aperti) + 1
	pk.conta[tipo] = n
	if tipo == "benvenuto":
		pk.benvenuto = true
	pk.attesa = {"tipo": tipo, "giocatori": giocatori}
	c.save()
	return giocatori.duplicate() # copia: Tieni e Scarta tolgono dalla lista in attesa


## giocatori del pacchetto aperto ancora da scegliere ([] = nessuno)
static func in_attesa(s: Dictionary) -> Array:
	var at: Variant = stato(s).attesa
	return at.giocatori if at is Dictionary else []


static func tipo_in_attesa(s: Dictionary) -> String:
	var at: Variant = stato(s).attesa
	return str(at.tipo) if at is Dictionary else ""


# ---------------------------------------------------------------- doppioni
## il giocatore della mia rosa con lo stesso posto nel catalogo (null = nessuno: non è un doppione)
static func gemello(c: RefCounted, p: Dictionary) -> Variant:
	var cid: Variant = p.get("cid")
	if cid == null:
		return null
	for q: Dictionary in c.s.squad:
		if q.get("cid") == cid:
			return q
	return null


## punti di valutazione in più con d doppioni (DOPPI_LIVELLI)
static func bonus_doppi(d: int) -> int:
	var b := 0
	for lv: Array in DOPPI_LIVELLI:
		if d >= int(lv[0]):
			b = int(lv[1])
	return b


## doppioni che mancano al prossimo potenziamento (0 = al massimo)
static func doppi_al_prossimo(d: int) -> int:
	for lv: Array in DOPPI_LIVELLI:
		if d < int(lv[0]):
			return int(lv[0]) - d
	return 0


## il doppione può ancora potenziare il gemello in rosa
static func potenziabile(c: RefCounted, p: Dictionary) -> bool:
	var g: Variant = gemello(c, p)
	return g != null and doppi_al_prossimo(int(g.get("doppi", 0))) > 0


## stato del giocatore k del pacchetto: "nuovo" (Tieni), "potenzia" (doppione che sale), "massimo" (doppione già
## al massimo: solo Scarta)
static func stato_carta(c: RefCounted, p: Dictionary) -> String:
	if gemello(c, p) == null:
		return "nuovo"
	return "potenzia" if potenziabile(c, p) else "massimo"


## Potenzia: il doppione k va sul gemello in rosa (+1 doppione; al livello giusto sale la valutazione). "" se
## fatto, altrimenti il motivo
static func potenzia(c: RefCounted, k: int) -> String:
	var l := in_attesa(c.s)
	if k < 0 or k >= l.size():
		return "Giocatore non trovato"
	var g: Variant = gemello(c, l[k])
	if g == null:
		return "Non è un doppione"
	var d := int(g.get("doppi", 0))
	if doppi_al_prossimo(d) == 0:
		return "Già al massimo: si può solo scartare"
	g["doppi"] = d + 1
	var base := int(g.get("ovrBase", c.overall(g)))
	g["ovrBase"] = base
	_porta_a(c, g, base + bonus_doppi(d + 1))
	_togli(c.s, k)
	c.s.teams.me.rating = c.myRating()
	c.save()
	return ""


## Tieni: il giocatore k del pacchetto entra in rosa. "" se fatto, altrimenti il motivo (rosa piena, doppione)
static func tieni(c: RefCounted, k: int) -> String:
	var l := in_attesa(c.s)
	if k < 0 or k >= l.size():
		return "Giocatore non trovato"
	if gemello(c, l[k]) != null:
		return "Ce l'hai già: il doppione lo potenzia"
	if c.rosaPiena(): # solo come il web: nel gioco la rosa non ha limite (Carriera.rosaInfinita)
		return Lingua.t("Rosa piena (massimo %d): scarta qualcuno") % c.SQUAD_MAX
	var p: Dictionary = l[k]
	p.erase("assicurato")
	p.id = int(c.s.nextId)
	c.s.nextId = int(c.s.nextId) + 1
	c.s.squad.append(p)
	c.nuovoInRosa(p.id) # in panchina se c'è posto, sennò in tribuna
	_togli(c.s, k)
	c.ensureNums()
	c.fixLineup()
	c.s.teams.me.rating = c.myRating()
	c.save()
	return ""


## Scarta un giocatore appena uscito: crediti dello scarto. Ritorna i crediti avuti (0 = non trovato)
static func scarta_nuovo(c: RefCounted, k: int) -> int:
	var l := in_attesa(c.s)
	if k < 0 or k >= l.size():
		return 0
	var cr := scarto(c, l[k])
	c.s.money = int(c.s.money) + cr
	_togli(c.s, k)
	c.save()
	return cr


## Scarta un giocatore della rosa: "" se fatto, altrimenti il motivo (regole di Carriera.motivoNonVendibile)
static func scarta(c: RefCounted, id: int) -> String:
	var err: String = c.motivoNonVendibile(id)
	if err != "":
		return err
	var p: Dictionary = c.player(id)
	c.s.money = int(c.s.money) + scarto(c, p)
	c.s.squad = c.s.squad.filter(func(q: Dictionary) -> bool: return q.id != id)
	c.fixLineup()
	c.s.teams.me.rating = c.myRating()
	c.save()
	return ""


static func _togli(s: Dictionary, k: int) -> void:
	var l: Array = s.pacchetti.attesa.giocatori
	l.remove_at(k)
	if l.is_empty():
		s.pacchetti.attesa = null


# ---------------------------------------------------------------- catalogo
## indice scelto a caso in una tabella di righe che finiscono col peso
static func _scegli(r: Callable, tabella: Array) -> int:
	var tot := 0.0
	for e: Array in tabella:
		tot += float(e[e.size() - 1])
	var x := (r.call() as float) * tot
	for i in tabella.size():
		x -= float(tabella[i][tabella[i].size() - 1])
		if x < 0.0:
			return i
	return tabella.size() - 1


## quanti giocatori diversi ha il catalogo per ogni valutazione: tanti scarsi, pochi fortissimi (i doppioni dei
## forti sono più facili da ritrovare)
static func quanti(ovr: int) -> int:
	return maxi(3, 16 - int(floor((ovr - 46) * 0.3)))


## pesca dal catalogo un giocatore di una delle fasce
static func _pesca(c: RefCounted, fasce: Array, r: Callable) -> Dictionary:
	var f: Array = fasce[_scegli(r, fasce)]
	var ovr := int(f[0]) + int(floor((r.call() as float) * (int(f[1]) - int(f[0]) + 1)))
	var k := int(floor((r.call() as float) * quanti(ovr)))
	return giocatore(c, ovr, k)


## giocatore del catalogo (valutazione ovr, indice k): sempre lo stesso per la stessa carriera (seme semeB).
## Gruppo e ruolo a caso, statistiche spostate finché la valutazione è ovr; cid = "ovr:k" (per i doppioni);
## id provvisorio negativo (quello vero arriva con Tieni)
static func giocatore(c: RefCounted, ovr: int, k: int) -> Dictionary:
	var r := JS.rng32(Asp.hash32("catalogo", c.s.get("semeB", 0), ovr, k))
	var g: String = GRUPPI[_scegli(r, GRUPPI)][0]
	var ruoli: Array = RUOLI[g]
	var ruolo: String = ruoli[int(floor((r.call() as float) * ruoli.size())) % ruoli.size()]
	var giovane := (r.call() as float) < 0.3
	var id := -1 - (ovr * 100 + k)
	var p: Dictionary = c.genPlayer(r, g, float(ovr), id, giovane)
	_porta_a(c, p, ovr)
	c._nasce(p, ruolo)
	_porta_a(c, p, ovr) # il ruolo sposta le statistiche: si rimette la valutazione voluta
	p["pot"] = maxi(int(p.get("pot", 0)), int(c.overall(p)))
	var piu: int = SECONDE_RARITA.get(rarita(ovr), 1) # bronzo 0, argento 1, oro 2, fuoriclasse 3 (Luis 2026-12-11)
	Ruoli.dai_seconde(p, piu, JS.rng32(Asp.hash32("seconde", c.s.get("semeB", 0), ovr, k)))
	p["cid"] = "%d:%d" % [ovr, k]
	p["ovrBase"] = int(c.overall(p))
	p["doppi"] = 0
	return p


## sposta le statistiche (le sotto-statistiche, se ci sono) finché la valutazione è ovr
static func _porta_a(c: RefCounted, p: Dictionary, ovr: int) -> void:
	var grandi: Array = ["por", "pas", "fis", "vel", "tir", "dri", "dif"] if p.pos == "P" else ["vel", "fis", "dri", "tir", "dif", "pas"]
	for giro in 16:
		var d := ovr - int(c.overall(p))
		if d == 0:
			return
		var passo := clampi(d, -6, 6)
		if Sotto.ha(p):
			for g: String in grandi:
				for k: String in Sotto.GRUPPI[g]:
					p.sub[k] = clampi(int(p.sub[k]) + passo, Sotto.MIN, Sotto.MAX)
			Sotto.ricalcola(p)
		else:
			for g: String in grandi:
				p[g] = clampi(int(p[g]) + passo, 18, 99)
		if p.has("tes") and p.pos != "P":
			p.tes = clampi(int(p.tes) + passo, Sotto.MIN, Sotto.MAX)


# ---------------------------------------------------------------- per l'animazione
## nazionalità per il primo indizio dell'animazione (Luis 2026-12-04: "invece che dire Europa dell'est dagli una
## nazionalità", scripts/carriera/nazioni.gd)
static func nazione(p: Dictionary) -> String:
	return Nazioni.di(p)
