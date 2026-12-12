# Ruoli specifici (Luis 2026-11-26): al posto di D/C/A ogni giocatore ha un ruolo vero (campo `ruolo`) e, tranne
# il portiere, una seconda scelta (`ruolo2`). Il vecchio `pos` (P/D/C/A) resta: è il "gruppo" del ruolo e lo usano il
# motore (IA) e i confronti col JS. Chi non ha `ruolo` (squadre dei confronti col JS, prove) gioca e si valuta come prima.
#
# Qui c'è tutto quello che riguarda i ruoli, in un posto solo:
# - POSTI: per ogni modulo il ruolo di ognuno degli 11 posti (stesso ordine di C.FORMATIONS). SI CAMBIA QUI.
# - COMPATIBILI e fattore(): quanto rende un giocatore in un posto che non è il suo.
# - PESI e valuta(): valutazione complessiva per ruolo (dalle sotto-statistiche, sim/sottostat.gd).
# - PROFILO e modella(): statistiche coerenti col ruolo per i giocatori generati.
# - assegna_rosa() e seconda(): ruolo e seconda scelta per i giocatori dei salvataggi vecchi (statistiche intatte).
# Motore puro: niente grafica, numeri casuali solo dal generatore passato.
extends RefCounted

const Sotto := preload("sottostat.gd")

const TUTTI := ["P", "TD", "TS", "DC", "CDC", "CC", "ED", "ES", "COC", "ATT", "AD", "AS"]
const GRUPPO := {"P": "P", "TD": "D", "TS": "D", "DC": "D", "CDC": "C", "CC": "C", "ED": "C", "ES": "C", "COC": "C",
	"ATT": "A", "AD": "A", "AS": "A"}
## ruolo di chi ha solo il gruppo (giocatori senza `ruolo`)
const PREDEFINITO := {"P": "P", "D": "DC", "C": "CC", "A": "ATT"}
const NOMI := {"P": "Portiere", "TD": "Terzino destro", "TS": "Terzino sinistro", "DC": "Difensore centrale",
	"CDC": "Mediano", "CC": "Centrocampista", "ED": "Esterno destro", "ES": "Esterno sinistro", "COC": "Trequartista",
	"ATT": "Attaccante", "AD": "Ala destra", "AS": "Ala sinistra"}
## ruoli del gruppo, nell'ordine in cui si mostrano
const DEL_GRUPPO := {"P": ["P"], "D": ["TS", "DC", "TD"], "C": ["CDC", "CC", "ES", "ED", "COC"], "A": ["AS", "ATT", "AD"]}

## ruolo di ogni posto, modulo per modulo (ordine dei posti di C.FORMATIONS). Unico posto da cambiare.
const POSTI := {
	"4-4-2": ["P", "TS", "DC", "DC", "TD", "ES", "CC", "CC", "ED", "ATT", "ATT"],
	"4-3-3": ["P", "TS", "DC", "DC", "TD", "CC", "CC", "CC", "AS", "ATT", "AD"],
	"3-5-2": ["P", "DC", "DC", "DC", "ES", "CDC", "COC", "CDC", "ED", "ATT", "ATT"],
	"4-2-3-1": ["P", "TS", "DC", "DC", "TD", "CDC", "CDC", "ES", "COC", "ED", "ATT"],
	"4-5-1": ["P", "TS", "DC", "DC", "TD", "ES", "CC", "CDC", "CC", "ED", "ATT"],
	"3-4-3": ["P", "DC", "DC", "DC", "ES", "CC", "CC", "ED", "AS", "ATT", "AD"],
	"3-4-2-1": ["P", "DC", "DC", "DC", "ES", "CC", "CC", "ED", "ATT", "ATT", "ATT"],
	"3-4-1-2": ["P", "DC", "DC", "DC", "ES", "CC", "CC", "ED", "COC", "ATT", "ATT"],
	"4-1-4-1": ["P", "TS", "DC", "DC", "TD", "CDC", "ES", "CC", "CC", "ED", "ATT"],
	"4-2-4": ["P", "TS", "DC", "DC", "TD", "CC", "CC", "AS", "ATT", "ATT", "AD"],
	"4-3-2-1": ["P", "TS", "DC", "DC", "TD", "CC", "CC", "CC", "ATT", "ATT", "ATT"],
	"4-2-2-2": ["P", "TS", "DC", "DC", "TD", "CDC", "CDC", "COC", "COC", "ATT", "ATT"],
	"4-3-3 offensivo": ["P", "TS", "DC", "DC", "TD", "CC", "CC", "COC", "AS", "ATT", "AD"],
	"4-3-3 difensivo": ["P", "TS", "DC", "DC", "TD", "CDC", "CC", "CC", "AS", "ATT", "AD"],
	"4-1-2-1-2 largo": ["P", "TS", "DC", "DC", "TD", "CDC", "ES", "ED", "COC", "ATT", "ATT"],
}

## ruolo del giocatore → posti dove gioca quasi senza malus (Luis: terzini ⇄ esterni e esterni ⇄ ali dello stesso lato,
## ATT ⇄ COC, DC ⇄ CDC; il CC può fare il COC ma il COC non fa il CC)
const COMPATIBILI := {
	"TS": ["ES"], "TD": ["ED"], "ES": ["TS", "AS"], "ED": ["TD", "AD"], "AS": ["ES"], "AD": ["ED"],
	"ATT": ["COC"], "COC": ["ATT"], "DC": ["CDC"], "CDC": ["DC"], "CC": ["COC"],
}
## tra cosa si sceglie la seconda scelta (le prime sono le più probabili)
const SECONDE := {
	"TS": ["ES", "TD", "DC"], "TD": ["ED", "TS", "DC"], "DC": ["CDC", "TD", "TS"], "CDC": ["DC", "CC"],
	"CC": ["COC", "CDC", "ES", "ED"], "COC": ["ATT", "AS", "AD"], "ES": ["TS", "AS", "ED", "CC"],
	"ED": ["TD", "AD", "ES", "CC"], "AS": ["ES", "AD", "ATT"], "AD": ["ED", "AS", "ATT"], "ATT": ["COC", "AS", "AD"],
}
## terzini e ali non si scambiano mai (Luis 2026-11-27: "i terzini non possono mai fare le ali, al massimo gli
## esterni"): nessuna seconda scelta tra loro, malus pieno da linea lontana e autoLineup/fixLineup non li mettono lì
const VIETATI := {"TS": ["AS", "AD"], "TD": ["AS", "AD"], "AS": ["TS", "TD"], "AD": ["TS", "TD"]}
const SPECCHIO := {"TS": "TD", "TD": "TS", "ES": "ED", "ED": "ES", "AS": "AD", "AD": "AS"}
## fascia del ruolo: -1 sinistra, 1 destra, 0 centro
const LATO := {"TS": -1, "ES": -1, "AS": -1, "TD": 1, "ED": 1, "AD": 1}

# quanto rende fuori dal suo ruolo (moltiplica tiro, passaggi, dribbling, difesa, testa; come il vecchio POSPEN)
# (Luis 2026-12-01: "abbassalo ad 80 il compatibile, la seconda scelta invece gioca al 95%", e tutti gli altri più
# giù di conseguenza; prima 0,98 / 0,97 / 0,94 / 0,90 / 0,86 / 0,72). Luis 2026-12-02: "secondo ruolo 98% e
# compatibile 92% (li ho rivalutati)"; gli altri restano. Luis 2026-12-06: "il secondo ruolo deve essere al posto
# del 98% al 100%"
const F_SECONDA := 1.0         # nella seconda scelta niente percentuale: malus fisso MALUS_SECONDA ...
## ... seconda scelta e compatibili: malus fisso su ogni statistica (Luis 2026-12-08: "rendilo un malus fisso -2 su
## ogni statistica al posto del 95%", "e -5 sui compatibili"); gli altri posti restano a percentuale
const MALUS_SECONDA := 2.0
const MALUS_COMPATIBILE := 5.0
const F_COMPATIBILE := 1.0     # in un ruolo compatibile: niente percentuale, malus fisso MALUS_COMPATIBILE
const F_SPECCHIO := 0.75       # stesso ruolo sull'altra fascia
const F_GRUPPO := 0.7          # altro ruolo della stessa linea (DC terzino, COC centrocampista, punta ala)
const F_VICINO := 0.65         # linea accanto (difesa ⇄ centrocampo, centrocampo ⇄ attacco)
const F_LONTANO := 0.55        # difesa ⇄ attacco (ala in difesa centrale, terzino ala: VIETATI)
const F_PORTIERE := 0.6        # portiere fuori dalla porta, o un altro in porta (come prima; in porta conta `por` al massimo 25)
## sotto questo fattore la Rosa segna "fuori ruolo": tutto tranne il suo ruolo e la seconda scelta
const F_FUORI := 0.9 # sotto = fuori ruolo (badge); i compatibili lo sono per il malus fisso (fuori_ruolo)

## pesi della valutazione complessiva per ruolo: sotto-statistiche (e `tes`), somma 1
const PESI := {
	"TD": {"vmax": 0.12, "acc": 0.10, "cro": 0.12, "ctr": 0.18, "int": 0.16, "res": 0.12, "pco": 0.08, "drb": 0.06, "ctl": 0.06},
	"DC": {"int": 0.20, "ctr": 0.25, "tes": 0.15, "frz": 0.15, "ele": 0.10, "vmax": 0.08, "pco": 0.07},
	"CDC": {"int": 0.22, "ctr": 0.20, "pco": 0.16, "plu": 0.10, "res": 0.10, "frz": 0.10, "ctl": 0.07, "agg": 0.05},
	"CC": {"pco": 0.22, "plu": 0.14, "ctl": 0.14, "res": 0.12, "int": 0.08, "ctr": 0.06, "drb": 0.08, "lon": 0.08, "acc": 0.08},
	"COC": {"pco": 0.18, "drb": 0.16, "ctl": 0.16, "lon": 0.12, "fin": 0.10, "eff": 0.08, "agi": 0.10, "acc": 0.10},
	"ED": {"vmax": 0.14, "acc": 0.12, "cro": 0.18, "res": 0.12, "drb": 0.12, "ctl": 0.10, "pco": 0.12, "ctr": 0.05, "int": 0.05},
	"AD": {"vmax": 0.15, "acc": 0.15, "drb": 0.18, "agi": 0.08, "ctl": 0.10, "cro": 0.12, "fin": 0.12, "lon": 0.05, "pco": 0.05},
	"ATT": {"fin": 0.30, "tes": 0.12, "frz": 0.10, "pot": 0.10, "vol": 0.08, "acc": 0.10, "vmax": 0.08, "ctl": 0.07, "drb": 0.05},
}
## giocatori generati: quanto si spostano le sotto-statistiche da quelle "generiche" del gruppo (poi modella() rimette
## la valutazione dov'era)
const PROFILO := {
	"TD": {"acc": 5, "vmax": 5, "cro": 9, "res": 4, "drb": 3, "ctl": 3, "pco": 2, "frz": -4, "ele": -4, "tes": -6, "plu": -2},
	"DC": {"frz": 4, "ele": 3, "tes": 4, "ctr": 2, "int": 1, "acc": -4, "vmax": -3, "cro": -5, "drb": -3, "agi": -4},
	"CDC": {"int": 14, "ctr": 14, "frz": 5, "agg": 6, "res": 4, "pco": -2, "plu": -1, "ctl": -2, "fin": -7, "lon": -4, "drb": -6, "agi": -4, "acc": -2, "eff": -4, "cro": -4},
	"CC": {"pco": 2, "plu": 2, "res": 5, "ctl": 2, "lon": 1},
	"COC": {"drb": 5, "agi": 4, "ctl": 3, "lon": 6, "fin": 4, "eff": 4, "pco": 1, "int": -6, "ctr": -7, "frz": -3, "res": -2, "tes": -2},
	"ED": {"acc": 7, "vmax": 8, "cro": 10, "res": 5, "drb": 2, "plu": -4, "lon": -4, "fin": -3, "frz": -3, "int": 1, "ctr": 1, "tes": -3},
	"AD": {"acc": 6, "vmax": 6, "drb": 7, "agi": 6, "cro": 10, "eff": 4, "ctl": 2, "frz": -6, "ele": -5, "tes": -8, "pot": -4, "fin": -5, "lon": -4, "vol": -3},
	"ATT": {"fin": 3, "tes": 6, "frz": 5, "ele": 4, "pot": 2, "vol": 2, "cro": -5, "agi": -2, "plu": -3, "drb": -1},
}
## tipi di giocatore (Luis 2026-12-11, "statistiche più credibili: profili per tipo di giocatore"): ogni giocatore
## generato prende un tipo del suo ruolo (seme), che si somma a PROFILO con punti forti e deboli netti; poi modella()
## rimette la valutazione dov'era, quindi forza, valore e prezzi non cambiano. Fasce sinistre = come le destre (SPECCHIO).
## Il portiere e il campione non hanno tipo. Campo `tipo` del giocatore (nome qui sotto); chi non ce l'ha = nessun tipo.
const TIPI := {
	"TD": {
		"Terzino di spinta": {"cro": 8, "res": 5, "acc": 4, "vmax": 4, "ctr": -6, "int": -5, "tes": -3},
		"Terzino difensivo": {"ctr": 8, "int": 7, "frz": 4, "cro": -7, "drb": -6, "eff": -4},
		"Terzino di costruzione": {"pco": 8, "plu": 5, "ctl": 5, "vmax": -5, "cro": -5, "res": -3},
	},
	"DC": {
		"Marcatore": {"ctr": 7, "frz": 6, "agg": 5, "pco": -6, "plu": -4, "ctl": -4},
		"Centrale di regia": {"pco": 7, "plu": 7, "ctl": 5, "frz": -5, "agg": -4, "ele": -3},
		"Centrale veloce": {"vmax": 8, "acc": 7, "int": 4, "ele": -5, "tes": -5, "frz": -4},
		"Torre difensiva": {"tes": 8, "ele": 8, "frz": 5, "vmax": -6, "acc": -6, "agi": -4},
	},
	"CDC": {
		"Incontrista": {"ctr": 6, "agg": 7, "frz": 5, "pco": -5, "plu": -5, "ctl": -4},
		"Regista basso": {"pco": 8, "plu": 8, "eff": 3, "ctr": -6, "frz": -5, "agg": -4},
		"Mediano di copertura": {"int": 7, "res": 5, "vmax": 3, "agg": -4, "drb": -5, "lon": -3},
	},
	"CC": {
		"Box to box": {"res": 8, "ctr": 4, "acc": 3, "fin": 3, "eff": -4, "pun": -5, "agi": -3},
		"Regista": {"pco": 7, "plu": 7, "eff": 5, "pun": 4, "res": -5, "frz": -5, "ctr": -4},
		"Mezzala d'inserimento": {"fin": 6, "lon": 5, "drb": 4, "int": -5, "ctr": -5, "plu": -4},
	},
	"ED": {
		"Esterno di corsa": {"res": 7, "vmax": 5, "acc": 4, "eff": -4, "lon": -4, "fin": -4},
		"Crossatore": {"cro": 9, "eff": 6, "pun": 3, "drb": -5, "vmax": -4, "acc": -3},
		"Esterno di qualità": {"drb": 6, "agi": 5, "ctl": 4, "res": -6, "ctr": -5, "int": -4},
	},
	"COC": {
		"Rifinitore": {"pco": 7, "eff": 6, "plu": 4, "fin": -5, "frz": -4, "pot": -4},
		"Trequartista goleador": {"fin": 7, "lon": 6, "pot": 4, "pco": -5, "plu": -5, "res": -3},
		"Fantasista": {"drb": 8, "agi": 6, "ctl": 5, "frz": -6, "res": -5, "ele": -4},
	},
	"AD": {
		"Ala veloce": {"vmax": 9, "acc": 8, "cro": 3, "ctl": -4, "pco": -5, "eff": -4, "fin": -3},
		"Dribblatore": {"drb": 8, "agi": 7, "ctl": 5, "vmax": -4, "frz": -4, "res": -4},
		"Ala goleadora": {"fin": 7, "eff": 5, "lon": 5, "cro": -5, "res": -4, "pco": -3},
	},
	"ATT": {
		"Bomber d'area": {"fin": 8, "tes": 5, "vol": 4, "vmax": -6, "acc": -5, "drb": -5},
		"Punta veloce": {"vmax": 8, "acc": 8, "fin": 5, "tes": -7, "ele": -6, "frz": -6},
		"Prima punta": {"tes": 9, "ele": 8, "frz": 8, "vmax": -7, "acc": -6, "agi": -6, "drb": -4},
		"Seconda punta": {"drb": 7, "ctl": 6, "acc": 5, "vmax": 3, "pco": 3, "tes": -7, "frz": -6, "ele": -5},
	},
}
## scarti delle statistiche grandi di un giocatore generato (Carriera.genPlayer), per gruppo: servono alla taratura
const GENERICO := {
	"D": {"dif": 5, "fis": 3, "vel": -2, "pas": -6, "dri": -10, "tir": -18},
	"C": {"pas": 5, "dri": 1, "vel": -2, "dif": -6, "tir": -5, "fis": -2},
	"A": {"tir": 5, "vel": 2, "dri": 2, "pas": -6, "fis": -3, "dif": -22},
}
const TES_GRUPPO := {"D": 8, "C": -1, "A": 2}
## quanti per ruolo in una rosa (ogni 4 difensori, 6 centrocampisti, 4 attaccanti): per assegnare i ruoli a una rosa
const QUOTE := {"TS": 1.0, "DC": 2.0, "TD": 1.0, "CDC": 1.0, "CC": 2.0, "ES": 1.0, "ED": 1.0, "COC": 1.0, "AS": 1.0, "ATT": 2.0, "AD": 1.0}
const PESO_QUOTA := 4.0        # punti di valutazione tolti a un ruolo già pieno, quando si assegna la rosa
const PREMIO_SECONDA := [1.5, 0.5, 0.0, 0.0]

static var _tara := {}


static func valido(r: Variant) -> bool:
	return r is String and GRUPPO.has(r)


static func gruppo(r: String) -> String:
	return GRUPPO.get(r, r if r.length() == 1 else "C")


static func nome(r: String) -> String:
	return NOMI.get(r, r)


## ruolo di ogni posto del modulo (per un modulo sconosciuto: quelli predefiniti del gruppo del posto)
static func posti(modulo: String, F: Array = []) -> Array:
	if POSTI.has(modulo):
		return POSTI[modulo]
	var out: Array = []
	for slot: Array in F:
		out.append(PREDEFINITO.get(str(slot[0]), "CC"))
	return out


## ruolo del giocatore sorgente: `ruolo` se c'è, sennò quello predefinito del suo gruppo
static func di(p: Dictionary) -> String:
	var r: Variant = p.get("ruolo")
	if valido(r):
		return r
	return PREDEFINITO.get(str(p.get("pos", "C")), "CC")


static func seconda_di(p: Dictionary) -> String:
	var r: Variant = p.get("ruolo2")
	return r if valido(r) else ""


## tutte le seconde scelte: `ruolo2` e le altre di `seconde` (carte oro e fuoriclasse, Luis 2026-12-11), senza
## doppioni, senza il suo ruolo e senza la porta
static func seconde_di(p: Dictionary) -> Array:
	var out: Array = []
	var mio := di(p)
	var tutte: Array = [p.get("ruolo2")]
	if p.get("seconde") is Array:
		tutte.append_array(p.seconde)
	for r: Variant in tutte:
		if valido(r) and r != mio and r != "P" and not out.has(r):
			out.append(r)
	return out


static func e_seconda(p: Dictionary, posto: String) -> bool:
	return seconde_di(p).has(posto)


## carte oro: ruolo + 2 seconde scelte, fuoriclasse: ruolo + 3 (Luis 2026-12-11: "agli oro dai 3 ruoli (uno
## principale 2 seconda posizione)", "ai campioni dai 4 ruoli, in modo sensato... ci sta che un td faccia ed, ad,
## ts"). Le prime n della lista del ruolo; una voce lista = un lato a caso tra quelli non ancora presi.
const SECONDE_CARTE := {
	"TD": ["ED", "TS", "AD"], "TS": ["ES", "TD", "AS"], "DC": ["CDC", ["TD", "TS"], ["TD", "TS"]],
	"CDC": ["DC", "CC", ["TD", "TS"]], "CC": ["COC", "CDC", ["ED", "ES"]], "COC": ["ATT", "CC", ["AD", "AS"]],
	"ED": ["TD", "AD", "CC"], "ES": ["TS", "AS", "CC"], "AD": ["ED", "ATT", "AS"], "AS": ["ES", "ATT", "AD"],
	"ATT": ["COC", ["AD", "AS"], ["AD", "AS"]],
}


## dà al giocatore n seconde scelte da SECONDE_CARTE (ruolo2 = la prima, `seconde` = le altre). r = numeri con seme
## n = 0: nessuna seconda scelta (carte bronzo), segnato con `nSeconde` 0 perché sistema_seconda non ne rimetta una
static func dai_seconde(p: Dictionary, n: int, r: Callable) -> void:
	var lista: Array = SECONDE_CARTE.get(di(p), [])
	if lista.is_empty():
		return
	if n < 1:
		p.erase("ruolo2")
		p.erase("seconde")
		p["nSeconde"] = 0
		return
	p.erase("nSeconde")
	var scelte: Array = []
	for v: Variant in lista.slice(0, n):
		var opz: Array = (v if v is Array else [v]).filter(func(x: String) -> bool: return not scelte.has(x))
		if not opz.is_empty():
			scelte.append(opz[mini(int(floor(float(r.call()) * opz.size())), opz.size() - 1)])
	p["ruolo2"] = scelte[0]
	if scelte.size() > 1:
		p["seconde"] = scelte.slice(1)
	else:
		p.erase("seconde")


static func _pesi(r: String) -> Dictionary:
	return PESI.get(r, PESI.get(SPECCHIO.get(r, ""), {}))


static func _profilo(r: String) -> Dictionary:
	return PROFILO.get(r, PROFILO.get(SPECCHIO.get(r, ""), {}))


## tipi del ruolo (nome → spostamenti); le fasce sinistre usano quelli della destra
static func tipi(r: String) -> Dictionary:
	return TIPI.get(r, TIPI.get(SPECCHIO.get(r, ""), {}))


## punti forti e deboli del tipo (chiavi delle sotto-statistiche e `tes`), i più grandi prima: [forti, deboli]
static func punti_tipo(r: String, nome: String, quanti: int = 3) -> Array:
	var sp: Dictionary = tipi(r).get(nome, {})
	var k: Array = sp.keys()
	k.sort_custom(func(a: String, b: String) -> bool: return absi(int(sp[a])) > absi(int(sp[b])))
	var forti: Array = k.filter(func(x: String) -> bool: return int(sp[x]) > 0).slice(0, quanti)
	var deboli: Array = k.filter(func(x: String) -> bool: return int(sp[x]) < 0).slice(0, quanti)
	return [forti, deboli]


## tipo del ruolo che somiglia di più alle statistiche che il giocatore ha già (giocatori dei salvataggi di prima,
## Luis 2026-12-12): per ogni tipo, somma degli spostamenti × quanto la statistica sta sopra/sotto la sua media
static func tipo_adatto(p: Dictionary) -> String:
	var tt := tipi(di(p))
	var meglio := ""
	var punti := -INF
	for nome: String in tt:
		var sp: Dictionary = tt[nome]
		var media := 0.0
		for k: String in sp:
			media += _stat(p, k)
		media /= maxf(1.0, float(sp.size()))
		var v := 0.0
		for k: String in sp:
			v += float(sp[k]) * (_stat(p, k) - media)
		if v > punti:
			punti = v
			meglio = nome
	return meglio


## tipo del giocatore se vale per il suo ruolo, sennò "" (cambiato ruolo, salvataggi vecchi)
static func tipo_di(p: Dictionary) -> String:
	var t: Variant = p.get("tipo")
	return t if t is String and tipi(di(p)).has(t) else ""


static func _stat(p: Dictionary, k: String) -> float:
	if k == "tes":
		return float(p.get("tes", (float(p.get("fis", 50)) + float(p.get("tir", 50))) / 2.0))
	return Sotto.valore(p, k)


## valutazione del vecchio gioco per gruppo (P/D/C/A), senza malus: stessa formula e stesso ordine di career.js
static func base_gruppo(p: Dictionary, g: String) -> float:
	if g == "P":
		return p.por * 0.72 + p.fis * 0.14 + p.pas * 0.14
	if g == "D":
		return p.dif * 0.45 + p.fis * 0.2 + p.vel * 0.15 + p.pas * 0.1 + p.dri * 0.1
	if g == "C":
		return p.pas * 0.35 + p.dri * 0.25 + p.dif * 0.12 + p.vel * 0.12 + p.tir * 0.16
	return p.tir * 0.4 + p.vel * 0.22 + p.dri * 0.23 + p.pas * 0.1 + p.fis * 0.05


static func _pesata(p: Dictionary, r: String) -> float:
	var w := _pesi(r)
	var o := 0.0
	for k: String in w:
		o += _stat(p, k) * float(w[k])
	return o


## taratura del ruolo: un giocatore "generico" del gruppo (come quelli dei salvataggi vecchi) vale in media quanto
## valeva con la formula vecchia, in qualunque ruolo del suo gruppo. Calcolata una volta dalle tabelle.
static func tara(r: String) -> float:
	if _tara.has(r):
		return _tara[r]
	var g := gruppo(r)
	var t := 0.0
	if GENERICO.has(g):
		var p := {"vel": 60.0, "tir": 60.0, "pas": 60.0, "dri": 60.0, "dif": 60.0, "fis": 60.0, "por": 12.0}
		for k: String in GENERICO[g]:
			p[k] = 60.0 + float(GENERICO[g][k])
		p["tes"] = (p.fis + p.tir) / 2.0 + float(TES_GRUPPO[g])
		t = base_gruppo(p, g) - _pesata(p, r)
	_tara[r] = t
	return t


## valutazione del giocatore come se il ruolo r fosse il suo (senza malus), coi decimali
static func valuta(p: Dictionary, r: String) -> float:
	if r == "P" or not GRUPPO.has(r):
		return base_gruppo(p, "P" if r == "P" else gruppo(r))
	return _pesata(p, r) + tara(r)


## quanto rende il giocatore nel posto `posto` (1 = è il suo ruolo). portiere = fattore di chi è fuori dalla porta
static func fattore(p: Dictionary, posto: String, portiere: float = F_PORTIERE) -> float:
	var r := di(p)
	if r == posto:
		return 1.0
	if (r == "P") != (posto == "P"):
		return portiere
	if vietato(p, posto):
		return F_LONTANO
	if e_seconda(p, posto):
		return F_SECONDA
	if (COMPATIBILI.get(r, []) as Array).has(posto):
		return F_COMPATIBILE
	var a := gruppo(r)
	var b := gruppo(posto)
	if a == b:
		return F_SPECCHIO if SPECCHIO.get(r, "") == posto else F_GRUPPO
	if a != "C" and b != "C":
		return F_LONTANO
	return F_VICINO


## terzino in un posto da ala o ala in un posto da terzino (VIETATI): la formazione automatica non ce li mette mai.
## Se però è la sua seconda scelta non è vietato (Luis 2026-12-01: "mi rimangio" il divieto sulla seconda scelta)
static func vietato(p: Dictionary, posto: String) -> bool:
	return (VIETATI.get(di(p), []) as Array).has(posto) and not e_seconda(p, posto)


## valutazione mostrata nel suo ruolo
static func overall(p: Dictionary) -> int:
	return int(floor(valuta(p, di(p)) + 0.5))


## valutazione mostrata nel posto `posto` (col malus se non è il suo ruolo; portiere fuori porta 0,55 come prima).
## Seconda scelta e compatibili: valutazione del suo ruolo meno il malus fisso (Luis 2026-12-08: "un TD con secondo
## ruolo ED che ha 93 diventa 87": i pesi dell'ED premiano cross e dribbling invece di contrasto e intercetti; poi
## malus fisso -2 / -5 su ogni statistica: 93 → 91 e 88)
static func overall_come(p: Dictionary, posto: String) -> int:
	var m := meno(p, posto)
	if m > 0.0:
		return int(floor(valuta(p, di(p)) - m + 0.5))
	return int(floor(valuta(p, posto) * fattore(p, posto, 0.55) + 0.5))


## malus fisso su ogni statistica nel posto: MALUS_SECONDA nella seconda scelta, MALUS_COMPATIBILE nei compatibili,
## 0 altrove (nel suo ruolo, o dove vale la percentuale di fattore)
static func meno(p: Dictionary, posto: String) -> float:
	var r := di(p)
	if r == posto or r == "" or (r == "P") != (posto == "P") or vietato(p, posto):
		return 0.0
	if e_seconda(p, posto):
		return MALUS_SECONDA
	if (COMPATIBILI.get(r, []) as Array).has(posto):
		return MALUS_COMPATIBILE
	return 0.0


## fuori ruolo (badge arancio): tutto tranne il suo ruolo e la seconda scelta
static func fuori_ruolo(p: Dictionary, posto: String) -> bool:
	return fattore(p, posto) < F_FUORI or meno(p, posto) >= MALUS_COMPATIBILE


## seconda scelta per un giocatore che ha già il ruolo: tra le SECONDE del ruolo, quella dove vale di più (le prime
## della lista, le compatibili, partono avvantaggiate). Niente numeri casuali: stesso giocatore = stessa scelta.
static func seconda(p: Dictionary) -> String:
	var cand: Array = SECONDE.get(di(p), [])
	var best := ""
	var bo := -INF
	for i in cand.size():
		var o: float = valuta(p, cand[i]) + float(PREMIO_SECONDA[mini(i, PREMIO_SECONDA.size() - 1)])
		if o > bo:
			bo = o
			best = cand[i]
	return best


## salvataggi vecchi e nuovi arrivati: dà `ruolo` e `ruolo2` a chi nella rosa non li ha, senza toccare le
## statistiche. Chi è titolare in un posto del suo gruppo prende il ruolo di quel posto (l'ha messo lì la persona);
## gli altri il ruolo del gruppo dove valgono di più, tenendo la rosa assortita (QUOTE). posti_modulo = ruoli dei
## posti della formazione, nell'ordine di lineup. Ritorna quanti ne ha assegnati.
static func assegna_rosa(squad: Array, lineup: Array, posti_modulo: Array) -> int:
	var conta := {}
	for p: Dictionary in squad:
		if valido(p.get("ruolo")) and gruppo(p.ruolo) == str(p.get("pos", "")):
			conta[p.ruolo] = int(conta.get(p.ruolo, 0)) + 1
	var fatti := 0
	for giro in 2: # prima i titolari nel loro gruppo, poi tutti gli altri
		for p: Dictionary in squad:
			var g := str(p.get("pos", "C"))
			if valido(p.get("ruolo")) and gruppo(p.ruolo) == g:
				continue
			var r := ""
			if g == "P":
				r = "P"
			elif giro == 0:
				var i := lineup.find(p.get("id"))
				if i >= 0 and i < posti_modulo.size() and gruppo(posti_modulo[i]) == g:
					r = posti_modulo[i]
			else:
				var bo := -INF
				for cand: String in DEL_GRUPPO.get(g, ["CC"]):
					var o: float = valuta(p, cand) - PESO_QUOTA * float(conta.get(cand, 0)) / float(QUOTE.get(cand, 1.0))
					if o > bo:
						bo = o
						r = cand
			if r == "":
				continue
			p["ruolo"] = r
			conta[r] = int(conta.get(r, 0)) + 1
			fatti += 1
	for p: Dictionary in squad:
		sistema_seconda(p)
	return fatti


## `ruolo2` giusto: niente per il portiere, mai uguale al ruolo; se manca o è sbagliato lo sceglie seconda().
## Terzino con un'ala come seconda scelta (o ala con un terzino): dal 2026-12-01 resta (Luis: "mi rimangio" il divieto)
static func sistema_seconda(p: Dictionary) -> void:
	var r := di(p)
	if r == "P":
		p.erase("ruolo2")
		return
	if int(p.get("nSeconde", -1)) == 0: # carta bronzo dei pacchetti: niente seconda scelta
		p.erase("ruolo2")
		return
	var s: Variant = p.get("ruolo2")
	if not valido(s) or s == r or s == "P":
		p["ruolo2"] = seconda(p)


## giocatore appena generato (statistiche "generiche" del gruppo, con le sotto-statistiche): gli dà il ruolo r e
## statistiche che hanno senso per quel ruolo (PROFILO), poi alza o abbassa insieme quelle che contano per il ruolo
## finché la valutazione nuova è uguale a quella vecchia del gruppo: forza delle squadre, valore e prezzi restano.
## Seconda scelta con r2 (numeri casuali con seme; null = la sceglie seconda()). Con `tipo` (generatore con seme a
## parte, così le altre sequenze restano uguali) sceglie anche il tipo di giocatore del ruolo (TIPI); `tipo` testo =
## quel tipo (il campione lo sceglie nell'editor).
static func modella(p: Dictionary, r: String, r2: Variant = null, tipo: Variant = null) -> void:
	if not GRUPPO.has(r):
		return
	p["ruolo"] = r
	p["pos"] = GRUPPO[r]
	if r == "P":
		p.erase("ruolo2")
		return
	var meta := int(floor(base_gruppo(p, GRUPPO[r]) + 0.5))
	if Sotto.ha(p):
		var prof := _profilo(r)
		for k: String in prof:
			_sposta(p, k, int(prof[k]))
		var tt := tipi(r)
		var nome_t := ""
		if tipo is String and tt.has(tipo):
			nome_t = tipo
		elif tipo is Callable and not tt.is_empty():
			var nomi: Array = tt.keys()
			nome_t = nomi[mini(int(floor(float(tipo.call()) * nomi.size())), nomi.size() - 1)]
		if nome_t != "":
			p["tipo"] = nome_t
			for k: String in tt[nome_t]:
				_sposta(p, k, int(tt[nome_t][k]))
		var w := _pesi(r)
		for _giro in 6:
			var d := meta - overall(p)
			if d == 0:
				break
			for k: String in w:
				_sposta(p, k, d)
		for giro in 40: # rifinitura: un punto alla volta, a turno sulle statistiche del ruolo (arrotondamenti e limiti)
			var d := meta - overall(p)
			if d == 0:
				break
			_sposta(p, String(w.keys()[giro % w.size()]), signi(d))
		Sotto.ricalcola(p)
	if r2 is Callable:
		var cand: Array = SECONDE.get(r, [])
		var x := float(r2.call())
		p["ruolo2"] = cand[0] if x < 0.55 else (cand[1] if x < 0.85 else cand[mini(2, cand.size() - 1)])
	else:
		sistema_seconda(p)


## cambio di ruolo e tipo del campione dal menu Aspetto (Luis 2026-12-11, "si aggiungilo"): toglie gli spostamenti
## del ruolo e del tipo vecchi (PROFILO, TIPI e, se cambia la linea, GENERICO / TES_GRUPPO), mette quelli nuovi e
## rimette la valutazione nel ruolo nuovo uguale a quella che aveva nel suo. Mai da o verso la porta. Seconda scelta
## rifatta (seconda()). Ritorna false se non si può.
static func cambia_ruolo(p: Dictionary, nuovo: String, tipo: String = "") -> bool:
	var vecchio := di(p)
	if not GRUPPO.has(nuovo) or nuovo == "P" or vecchio == "P" or not Sotto.ha(p):
		return false
	var meta := overall(p)
	var t_vecchio := tipo_di(p)
	var sp := {}
	var somma := func(tab: Dictionary, segno: int) -> void:
		for k: String in tab:
			sp[k] = int(sp.get(k, 0)) + segno * int(tab[k])
	somma.call(_profilo(vecchio), -1)
	if t_vecchio != "":
		somma.call(tipi(vecchio)[t_vecchio], -1)
	somma.call(_profilo(nuovo), 1)
	var tt := tipi(nuovo)
	var t_nuovo := tipo if tt.has(tipo) else ""
	if t_nuovo != "":
		somma.call(tt[t_nuovo], 1)
	var ga := gruppo(vecchio)
	var gb := gruppo(nuovo)
	if ga != gb and GENERICO.has(ga) and GENERICO.has(gb):
		for g: String in Sotto.GRUPPI:
			var dg := int(GENERICO[gb].get(g, 0)) - int(GENERICO[ga].get(g, 0))
			if dg != 0 and g != "por":
				for k: String in Sotto.GRUPPI[g]:
					sp[k] = int(sp.get(k, 0)) + dg
		sp["tes"] = int(sp.get("tes", 0)) + int(TES_GRUPPO[gb]) - int(TES_GRUPPO[ga])
	for k: String in sp:
		_sposta(p, k, int(sp[k]))
	p["ruolo"] = nuovo
	p["pos"] = gb
	if t_nuovo != "":
		p["tipo"] = t_nuovo
	else:
		p.erase("tipo")
	var w := _pesi(nuovo)
	for _giro in 6:
		var d := meta - overall(p)
		if d == 0:
			break
		for k: String in w:
			_sposta(p, k, d)
	for giro in 40:
		var d := meta - overall(p)
		if d == 0:
			break
		_sposta(p, String(w.keys()[giro % w.size()]), signi(d))
	Sotto.ricalcola(p)
	p.erase("ruolo2")
	p.erase("seconde")
	sistema_seconda(p)
	return true


static func _sposta(p: Dictionary, k: String, d: int) -> void:
	if k == "tes":
		p["tes"] = clampi(int(p.get("tes", 50)) + d, Sotto.MIN, Sotto.MAX)
	elif (p.sub as Dictionary).has(k):
		p.sub[k] = clampi(int(p.sub[k]) + d, Sotto.MIN, Sotto.MAX)
