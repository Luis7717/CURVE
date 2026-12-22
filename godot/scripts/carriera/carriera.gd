# Carriera: squadre, giocatori, campionato a tre divisioni, mercato, soldi, salvataggio.
# Porting 1:1 di src/career.js: stessi nomi di metodi e campi, stato in `c.s` (Dictionary con le stesse chiavi del
# JS), stessi numeri casuali (a parità di seme la carriera è identica al web: tests/test_carriera.gd la confronta con
# tests/fixtures/carriera.json scritto da `node test/export-carriera.mjs`). Chi scrive i menu può leggere career.js.
#
# Differenze dal JS:
# - `create(name, kit, seme)`: il seme si può passare (prove); senza, viene dall'orologio come nel web.
# - `load()`/`save()`/`reset()` usano il file `user://salvataggio.json` (salvataggio.gd), non localStorage;
#   `load()` sopporta file rotti (ripiega sul temporaneo o sulla copia .bak) e riempie i campi mancanti (completa).
# - Dove il JS ritorna `null` per "tutto bene" (buy, sell) qui si ritorna "" (stringa vuota = falsa in un `if`).
# - Impostazioni in `s.settings` come nel web, più `music` e `vibra` (nuove, predefinite true) e `momenti` (false).
# - Numeri: gli interi restano int anche dopo il caricamento (JSON di Godot li legge come float: js.gd → int_numbers).
# - Le funzioni libere di career.js (overall, value, fmtMoney, genPlayer, ...) sono funzioni statiche:
#   `Carriera.overall(p)`, `Carriera.fmtMoney(k)`; le costanti `Carriera.DIV_NAMES`, `Carriera.KITS`, ...
#
# Novità solo Godot (fase B, in fondo al file; il web non le ha): campione che cresce giocando (crescita.gd),
# obiettivi della dirigenza e rivale/derby (dirigenza.gd), forma e infortuni tra le partite (forma.gd).
# Stanno in chiavi nuove dello stato (CHIAVI_GODOT) e passano da dopoPartita()/squadraPartita(), chiamate da
# scripts/app.gd: le funzioni portate dal JS (finishMatch, endSeason, ...) restano identiche al web.
class_name Carriera
extends RefCounted

const JS := preload("res://scripts/carriera/js.gd")
const NomiCalciatori := preload("res://scripts/carriera/nomi_calciatori.gd")
const Istr := preload("res://sim/istruzioni.gd")
const Asp := preload("res://scripts/carriera/aspetto.gd")
const Stemma := preload("res://scripts/carriera/stemma_dati.gd")
const Salv := preload("res://scripts/carriera/salvataggio.gd")
const C := preload("res://sim/core.gd")
const Crescita := preload("res://scripts/carriera/crescita.gd")
const CrescitaOb := preload("res://scripts/carriera/crescita_obiettivi.gd")
const CrescitaVoti := preload("res://scripts/carriera/crescita_voti.gd")
const Voti := preload("res://scripts/partita/voti.gd")
const Sotto := preload("res://sim/sottostat.gd")
const Forma := preload("res://scripts/carriera/forma.gd")
const Dirigenza := preload("res://scripts/carriera/dirigenza.gd")
const Esultanze := preload("res://scripts/partita/esultanze.gd")
const Nazioni := preload("res://scripts/carriera/nazioni.gd")
const Fisico := preload("res://scripts/carriera/fisico.gd")
const Stili := preload("res://sim/stili.gd")
const Mercato := preload("res://scripts/carriera/mercato_squadre.gd")
const Ruoli := preload("res://sim/ruoli.gd")
const Pacchetti := preload("res://scripts/carriera/pacchetti.gd")
const Obiettivi := preload("res://scripts/carriera/obiettivi.gd")
const Champions := preload("res://scripts/carriera/champions.gd")

const FORMATIONS := C.FORMATIONS
const DIV_NAMES := ["Prima Divisione", "Seconda Divisione", "Terza Divisione"]
const DIV_LVL := [[70, 82], [60, 70], [50, 60]]     # forza delle squadre del computer come il web (confronti col JS)
## forza nel gioco (Luis 2026-12-09: "nella seconda divisione aumenta il livello delle squadre verso una media di
## 70-75, per la prima 80-85"); la Terza resta com'era. Scelta con livelliGodot (divLvl)
const DIV_LVL_GODOT := [[80, 85], [70, 75], [50, 60]]
const DIV_INCOME := [300, 140, 70]
## senza stipendi (Luis 2026-12-05: "togli il costo di stipendio dei giocatori, ribilancia i crediti delle partite"):
## incasso di una partita × questo per divisione (Prima, Seconda, Terza), così il netto a stagione resta quello di
## prima (tools/bilancio_crediti.gd: stipendi ~5%, ~10%, ~22% degli incassi)
const INCASSO_SENZA_STIPENDI := [0.945, 0.9, 0.78]
## abilità in più della squadra del computer per divisione (oltre a quella che viene dalla forza dei giocatori)
const DIV_SKILL := [0.08, 0.04, 0.0]
const POS_NAME := {"P": "POR", "D": "DIF", "C": "CEN", "A": "ATT"}
## [nome, colore principale, colore secondario] (0xRRGGBB)
const KITS := [
	["Rosso", 0xc8102e, 0xffffff], ["Blu", 0x1746a2, 0xffffff], ["Verde", 0x0b7a3e, 0xffffff], ["Giallo", 0xf2c200, 0x1b1b1b], ["Nero", 0x1c1c22, 0xe8e8e8],
	["Bianco", 0xf2f2f2, 0x1b2a5c], ["Arancio", 0xe8650a, 0x1b1b1b], ["Viola", 0x5b2a86, 0xffffff], ["Celeste", 0x4aa3df, 0xffffff], ["Granata", 0x7a1230, 0xf0d9a0],
]
const NOMI := ["Luca", "Marco", "Matteo", "Andrea", "Davide", "Simone", "Paolo", "Stefano", "Fabio", "Giorgio", "Nicola", "Pietro", "Tommaso", "Elia", "Samuele", "Enrico", "Dario", "Michele", "Riccardo", "Daniele", "Emanuele", "Cristian", "Alessio", "Filippo", "Gabriele", "Lorenzo", "Mattia", "Edoardo", "Jacopo", "Vittorio", "Omar", "Karim", "Diego", "Rui", "Milan", "Yann", "Kofi", "Ivan", "Jonas", "Mateo", "Thiago", "Emre", "Luka", "Sven", "Nuno", "Abdou"]
const COGNOMI := ["Ferrante", "Morandi", "Castoldi", "Bellucci", "Rinaldi", "Sartori", "Galvani", "Pedretti", "Zanella", "Corradi", "Mazzoleni", "Tessari", "Bonfanti", "Carrara", "Negri", "Valsecchi", "Lodi", "Fumagalli", "Brambilla", "Ronchi", "Pagani", "Stella", "Orlandi", "Vitali", "Marchetti", "Donati", "Ferri", "Gatti", "Monti", "Pellegrini", "Barone", "Serra", "Fontana", "Basile", "Caruso", "Rizzi", "Santoro", "Diallo", "Novak", "Petrov", "Silva", "Moreau", "Jansen", "Kovac", "Mensah", "Okoye", "Yilmaz", "Lindqvist", "Duarte", "Benali"]
const PRE := ["Atletico", "Sporting", "Real", "Virtus", "Olimpia", "Dinamo", "Unione", "Pro", "Fortitudo", "Aurora", "Audace", "Robur", "Libertas", "Polisportiva", "Città di"]
const TOWN := ["Borgoalto", "Roccamarina", "Valdoro", "Monteluce", "Pietrafina", "Castelvento", "Fontechiara", "Portosole", "Collebruno", "Torrelunga", "Rivabianca", "Selvascura", "Pontenero", "Campofiore", "Acquadolce", "Vignarossa", "Poggiosereno", "Lagoverde", "Serralta", "Montefalco Nuovo", "Pratolungo", "Casalbruna", "Villastella", "Costadoro", "Fiumechiaro", "Roveredo Alto", "Sassoforte", "Terranova Ligure", "Marebello", "Querciagrande", "Boscofermo", "Pianoro Sole"]
## altre città per i campionati a 20 squadre (Luis 2026-12-01: "ogni categoria deve avere 20 squadre non 10")
const TOWN2 := ["Rocca d'Elmo", "Valfredda", "Montebuio", "Castelrame", "Pietrasanta Alta", "Lidobello", "Borgomarino",
	"Fossalunga", "Colleverde", "Pozzoscuro", "Rivachiara", "Malgrate Sole", "Ventolina", "Sorgente", "Granaiolo",
	"Torrebianca", "Castagneto Basso", "Campolargo", "Vallecupa", "Ponteferro", "Mulinello", "Dorsale", "Cervasca",
	"Ripalta", "Belpasso Nuovo", "Calanchi", "Olmeta", "Saline Rosse", "Faroalto", "Brezzana", "Montargento",
	"Pescorotto", "Querceto", "Castelmare", "Acquaviva Alta", "Fornace", "Rocchetta Sole", "Valbruna", "Lucerna",
	"Gorgonero"]
## campione creato nell'editor: un buon giovane della Terza Divisione (le squadre lì stanno tra 50 e 60)
const CHAMP_LEVEL := 62
# momenti: false = partita intera, true = momenti chiave (~10 azioni, il resto simulato: scripts/partita/momenti.gd)
# nomi (Luis 2026-11-26): nomi sopra i giocatori in partita, "tutti" (rallenty: i miei; in gioco: il portatore) / "pallone" (sempre portatore e controllato) / "nessuno"
# gkManuale (Luis 2026-11-23): parata col dito, fermatempo e bersaglio, da provare; predefinito no = portiere automatico,
# anche per i salvataggi vecchi (la vecchia chiave autoGk resta nel salvataggio ma non conta più: portiere_auto)
const TEMPO_UN_MINUTO := 60      # s di un tempo (tempo1min)
const SETTINGS_DEFAULT := {"half": 150, "diff": 1, "sound": true, "autoGk": false, "music": true, "vibra": true, "momenti": false, "gkManuale": false, "nomi": "tutti"}
const ROUNDS := 18           # giornate di una stagione del web (10 squadre, andata e ritorno): giornate() = quelle vere
const SQUAD_MAX := 24        # rosa massima del web (solo con rosaInfinita falso, confronti col JS)
## convocati in panchina (Luis 2026-12-04, carte infinite): come in Serie A e in Champions, 12 riserve
const PANCHINA_MAX := 12
const SQUAD_MIN := 14
const MARKET_SIZE := 20
const STAT_KEYS := ["vel", "fis", "dri", "tir", "dif", "pas", "por"]
## chiavi dello stato che ha solo la versione Godot (fase B): semeB = seme dei numeri casuali delle novità,
## forma/infortuni/progressi = per id del giocatore (testo), obiettivo = {stagione, div, tipo, posto}, rivale = id
const CHIAVI_GODOT := ["semeB", "forma", "infortuni", "progressi", "obiettivo", "rivale", "stileAtt", "stileDif",
	"voti", "progVoti", "metaStagione", "metaCpu", "ceduti", "trattative", "offerte", "inVendita", "piazzati", "pacchetti", "champions", "coppe", "tempo1min", "obiettivi", "panchina", "crescitaCampione"]
## calci piazzati che la persona può affidare a un giocatore (s.piazzati: {chiave: id o null = automatico}):
## rigorista, punizioni lontane e vicine, angolo destro e sinistro (stesse chiavi del motore, SimMatch.PIAZZATI)
const PIAZZATI := ["rig", "punL", "punV", "angD", "angS"]

## stato della carriera (null = nessuna carriera): stesse chiavi di `career.s` nel web
var s: Variant = null
## file del salvataggio (le prove ne usano un altro)
var percorso := Salv.PERCORSO
## true = come il web: a fine partita crescono a caso i giovani della rosa e a fine stagione tutti invecchiano
## (solo i confronti col JS). Nel gioco (false) la rosa cresce e cala coi voti in pagella e invecchia a metà
## stagione, il campione cresce giocando e non invecchia (crescita_voti.gd, Luis 2026-11-25); i numeri casuali
## di _crescita si usano lo stesso
var crescitaRosa := false
## squadre per divisione (Luis 2026-12-01: 20; Luis 2026-12-11: "riduci il numero di squadre a campionato a 10",
## come il web). I salvataggi con un altro numero si adattano a fine stagione (_adatta_divisioni)
var nSquadre := 10
## Champions per chi chiude la Prima tra le prime 3 (champions.gd); false solo nei confronti col JS (test_carriera.gd)
var champions := true
## solo il campione sale di livello (Luis 2026-12-01, "solo il protagonista da adesso in poi sale di livello dopo le
## partite"): a metà stagione la mia rosa non invecchia e non cambia (gli altri migliorano coi doppioni dei
## pacchetti, pacchetti.gd); gli avversari cambiano come prima
var soloCampione := true
## ruoli specifici (sim/ruoli.gd, Luis 2026-11-26): ogni giocatore ha `ruolo` e `ruolo2`, la formazione chiede un
## ruolo per posto, le statistiche dei giocatori generati seguono il ruolo. false solo nei confronti col JS
## (giocatori senza `ruolo`: tutto come il web)
var ruoli := true
## durata di un tempo fissa a 1:00 (Luis 2026-12-02: "mettimelo fisso a 1 minuto"): le carriere nuove partono da 60 s
## e quelle vecchie passano a 60 s una volta sola (s.tempo1min); poi la scelta nelle Impostazioni resta libera.
## false solo nei confronti col JS (test_carriera.gd), dove resta il 2:30 del web
var tempo1min := true
## carte infinite (Luis 2026-12-04: "aumenta gli spazi delle carte, rendili infiniti"): la rosa non ha più un
## massimo, la panchina sono i PANCHINA_MAX convocati (s.panchina, chiave nuova: lista di id) e tutti gli altri
## stanno in tribuna (non entrano in partita). false solo nei confronti col JS (test_carriera.gd): rosa di
## SQUAD_MAX al massimo e panchina = tutti i non titolari, come il web
var rosaInfinita := true
## stipendi a ogni partita (1,4% del valore della rosa) come il web: true solo nei confronti col JS (test_carriera.gd).
## Nel gioco niente stipendi e incassi più bassi (INCASSO_SENZA_STIPENDI)
var stipendi := false
## forza delle squadre del computer per divisione: DIV_LVL_GODOT (Luis 2026-12-09); false solo nei confronti col JS
## (DIV_LVL del web). I salvataggi vecchi si rialzano una volta (s.livelliDiv, _rialza_livelli)
var livelliGodot := true
static var nomi_web := false   # true solo nei confronti col JS (test_carriera.gd): nomi delle liste corte del web
## ruoli della rosa nuova, nell'ordine in cui create() genera i giocatori di ogni gruppo (i primi due sono i più forti)
## punti tolti a un terzino su un'ala (o un'ala da terzino) nella formazione automatica: mai, se c'è un altro
const PENALE_VIETATO := 1000.0
const ROSA_NUOVA := {"D": ["DC", "DC", "TS", "TD", "DC", "TD"], "C": ["CC", "CC", "ES", "ED", "CDC", "COC"], "A": ["ATT", "ATT", "AS", "AD"]}
## obiettivo della stagione appena chiusa da endSeason (per il giudizio in dopoPartita; non si salva)
var _obiettivo_finito := {}
## da dove è venuto l'ultimo caricamento: "principale", "temporaneo", "copia" o "" (nessuno)
var fonte := ""


# ---------------------------------------------------------------- funzioni libere di career.js
static func clamp_(v: float, a: float, b: float) -> float:
	return a if v < a else (b if v > b else v)


static func pick(r: Callable, a: Array) -> Variant:
	return a[int(floor(r.call() * a.size()))]


## nome a caso "L. Ferrante": dal 2026-11-28 circa 800 cognomi di vari paesi (scripts/carriera/nomi_calciatori.gd,
## Luis: "uno diverso per giocatore"); `nomi_web` = le liste corte del web (solo i confronti col JS). Sempre due
## numeri casuali, quindi la sequenza del seme resta la stessa.
static func randomName(r: Callable) -> String:
	if nomi_web:
		var nome: String = pick(r, NOMI)
		return nome.left(1) + ". " + String(pick(r, COGNOMI))
	var a: float = r.call()
	return NomiCalciatori.nome(a, r.call())


## valutazione di p nel posto `pos`: un gruppo (P/D/C/A, come il web) o un ruolo specifico (sim/ruoli.gd).
## Chi ha il suo `ruolo` è valutato coi pesi del ruolo e col malus di Ruoli.fattore; chi non ce l'ha come nel web.
static func overallAs(p: Dictionary, pos: String) -> int:
	if Ruoli.valido(p.get("ruolo")):
		if pos.length() == 1 and pos != "P":
			pos = p.ruolo if Ruoli.gruppo(p.ruolo) == pos else String(Ruoli.PREDEFINITO.get(pos, "CC"))
		return Ruoli.overall_come(p, pos)
	pos = Ruoli.gruppo(pos)
	var pp: String = p.pos
	var pen := 1.0
	if pp != pos:
		if (pp == "P") != (pos == "P"):
			pen = 0.55
		elif pp + pos == "DA" or pp + pos == "AD":
			pen = 0.82
		else:
			pen = 0.92
	var o: float = Ruoli.base_gruppo(p, pos)
	return JS.jround(o * pen)


static func overall(p: Dictionary) -> int:
	if Ruoli.valido(p.get("ruolo")):
		return Ruoli.overall(p)
	return overallAs(p, p.pos)


static func value(p: Dictionary) -> int:
	var o := overall(p)
	var a: int = p.age
	var af := 1.35 if a <= 21 else (1.2 if a <= 25 else (1.0 if a <= 29 else (0.75 if a <= 31 else (0.5 if a <= 33 else 0.3))))
	return maxi(5, JS.jround(30.0 * pow(1.115, o - 50) * af))


static func fmtMoney(k: float) -> String:
	if absf(k) >= 1000.0:
		return JS.thousands_fixed2(k).replace(".", ",") + " M€"
	return str(JS.jround(k)) + " k€"


static func genPlayer(r: Callable, pos: String, level: float, id: int, young: bool = false) -> Dictionary:
	var g: float = (r.call() + r.call() + r.call() - 1.5) * 2.0
	var b: float = level + g * 3.5
	var v := func(d: float) -> int: return JS.jround(clamp_(b + d + (r.call() - 0.5) * 8.0, 18.0, 99.0))
	var p := {"id": id}
	p["name"] = randomName(r)
	p["pos"] = pos
	p["age"] = (17 + int(floor(r.call() * 5))) if young else (18 + int(floor(r.call() * 16)))
	p["goals"] = 0
	p["assists"] = 0
	p["apps"] = 0
	var keys: Array
	var deltas: Array
	if pos == "P":
		keys = ["por", "pas", "fis", "vel", "tir", "dri", "dif"]
		deltas = [5, -12, -2, -12, -30, -22, -22]
	elif pos == "D":
		keys = ["dif", "fis", "vel", "pas", "dri", "tir"]
		deltas = [5, 3, -2, -6, -10, -18]
	elif pos == "C":
		keys = ["pas", "dri", "vel", "dif", "tir", "fis"]
		deltas = [5, 1, -2, -6, -5, -2]
	else:
		keys = ["tir", "vel", "dri", "pas", "fis", "dif"]
		deltas = [5, 2, 2, -6, -3, -22]
	for i in keys.size(): # nello stesso ordine del JS: conta l'ordine delle chiamate a r()
		p[keys[i]] = v.call(float(deltas[i]))
	if pos != "P":
		p["por"] = 12
	p["tes"] = int(C.headingOf(p)) # colpi di testa: stessa formula dei giocatori senza `tes` (nessun numero casuale)
	var extra := 0
	if p.age < 22:
		extra = 4 + int(floor(r.call() * 12))
	elif p.age < 26:
		extra = int(floor(r.call() * 6))
	p["pot"] = overall(p) + extra
	return p


static func roundRobin(ids: Array) -> Array:
	var n := ids.size()
	var a := ids.duplicate()
	var rounds: Array = []
	for r in n - 1:
		var m: Array = []
		for i in n / 2:
			m.append([a[n - 1 - i], a[i]] if r % 2 else [a[i], a[n - 1 - i]])
		rounds.append(m)
		a.insert(1, a.pop_back())
	var ritorno: Array = []
	for m: Array in rounds:
		var mm: Array = []
		for hw: Array in m:
			mm.append([hw[1], hw[0]])
		ritorno.append(mm)
	return rounds + ritorno


static func colorDist(a: int, b: int) -> int:
	return absi((a >> 16) - (b >> 16)) + absi(((a >> 8) & 255) - ((b >> 8) & 255)) + absi((a & 255) - (b & 255))


static func canSwap(lineup: Array, a: Variant, b: Variant) -> bool:
	return a != b and (lineup.has(a) or lineup.has(b))


static func swapLineup(lineup: Array, a: Variant, b: Variant) -> Array:
	var out: Array = []
	for id: Variant in lineup:
		out.append(b if id == a else (a if id == b else id))
	return out


## il portiere della persona para da solo? Sì, a meno che nelle Impostazioni non si scelga "Manuale (prova)"
## (gkManuale); nelle lezioni guidate sempre manuale (c'è la lezione del portiere)
static func portiere_auto(settings: Dictionary, tipo: String) -> bool:
	return tipo != "allenamento" and not bool(settings.get("gkManuale", false))


# ---------------------------------------------------------------- salvataggio
## legge il salvataggio; true se c'è una carriera (anche ripescata dalla copia), false = nessuna (menu "nuova")
func load() -> bool:
	var letto := Salv.leggi(percorso)
	fonte = letto.fonte
	if letto.stato == null:
		for p: String in letto.rotti:
			Salv.metti_da_parte(p)
		return false
	if fonte != "principale" and FileAccess.file_exists(percorso):
		Salv.metti_da_parte(percorso) # il principale è rotto: lo si tiene da parte, non diventa la copia .bak
	s = completa(letto.stato)
	upgrade()
	if fonte != "principale":
		save()
	return true


## campi mancanti o sbagliati → valori predefiniti (salvataggi vecchi o scritti a metà). Ritorna lo stato corretto.
func completa(st: Dictionary) -> Dictionary:
	s = st
	var def := {"v": 1, "club": "FC Tiro a Giro", "kit": 0, "money": 250, "season": 1, "day": 0, "market": [],
		"tut": 0, "history": [], "last": null, "formation": "4-4-2", "lineup": []}
	for k: String in def:
		if not st.has(k) or typeof(st[k]) != typeof(def[k]) and def[k] != null:
			st[k] = def[k] if not (def[k] is Array) else []
	if not JS.is_integer(st.get("seed")):
		st["seed"] = Asp.hash32("club", st.club)
	st.kit = clampi(st.kit, 0, KITS.size() - 1)
	var modulo_tolto := C.MODULI_TOLTI.has(st.formation)   # 5-3-2 tolto (Luis 2026-12-04) → 3-5-2, titolari da rifare
	st.formation = C.MODULI_TOLTI.get(st.formation, st.formation)
	if not FORMATIONS.has(st.formation):
		st.formation = "4-4-2"
	var sett: Dictionary = st.get("settings") if st.get("settings") is Dictionary else {}
	for k: String in SETTINGS_DEFAULT:
		if not sett.has(k) or typeof(sett[k]) != typeof(SETTINGS_DEFAULT[k]):
			sett[k] = SETTINGS_DEFAULT[k]
	st["settings"] = sett
	var me: Dictionary = st.teams.me
	me.merge({"id": "me", "name": st.club, "short": "MIA", "kit": st.kit, "rating": 0})
	for id: Variant in st.teams.keys():
		if not st.teams[id] is Dictionary:
			st.teams.erase(id)
			continue
		var t: Dictionary = st.teams[id]
		t.merge({"id": id, "name": "Squadra " + str(id), "short": str(id).left(3).to_upper(), "kit": 0, "rating": 55})
		if id != "me" and not JS.is_integer(t.get("seed")):
			t["seed"] = Asp.hash32(id, t.name)
		if not JS.is_integer(t.kit) or t.kit < 0 or t.kit >= KITS.size():
			t.kit = 0
		if not JS.is_integer(t.rating):
			t.rating = 55
	st.market = st.market.filter(func(p: Variant) -> bool: return p is Dictionary and JS.is_integer(p.get("id")) and JS.is_integer(p.get("price")))
	var max_id := 0
	for p: Dictionary in st.squad + st.market:
		_completa_giocatore(p)
		max_id = maxi(max_id, int(p.id))
	if not JS.is_integer(st.get("nextId")) or st.nextId <= max_id:
		st["nextId"] = max_id + 1
	for d: Array in st.divs:
		for id: String in d:
			if not st.teams.has(id):
				st.teams[id] = {"id": id, "name": "Squadra " + id, "short": id.left(3).to_upper(), "kit": 0, "rating": 55, "seed": Asp.hash32(id)}
	st.day = clampi(st.day, 0, giornate_di(st))
	sett.half = clampi(int(sett.half), 30, 99999)
	sett.diff = clampi(int(sett.diff), 0, 2)
	if not _calendario_valido(st):
		newSeason(true)
	if st.lineup.size() != FORMATIONS[st.formation].size() or modulo_tolto:
		st.lineup = []
		autoLineup()
	else:
		fixLineup()
	if st.day >= giornate_di(st): # stagione finita ma non chiusa (salvataggio a metà): la si chiude adesso
		endSeason()
	novita()
	panchinaIds() # salvataggi vecchi senza s.panchina: i migliori non titolari (_panchina_predefinita)
	return st


func _completa_giocatore(p: Dictionary) -> void:
	p.merge({"name": "Giocatore", "pos": "C", "age": 25, "goals": 0, "assists": 0, "apps": 0})
	if not p.pos is String or not "PDCA".contains(p.pos) or p.pos.length() != 1:
		p.pos = "C"
	for k: String in ["age", "goals", "assists", "apps"]:
		if not JS.is_integer(p[k]):
			p[k] = 25 if k == "age" else 0
	if not p.name is String:
		p.name = JS.js_str(p.name)
	for k: String in STAT_KEYS:
		if not JS.is_integer(p.get(k)):
			p[k] = 12 if k == "por" and p.pos != "P" else 40
	# ruoli specifici: un ruolo sbagliato o di un altro gruppo si toglie (novita() ne dà uno nuovo)
	if p.has("ruolo") and (not Ruoli.valido(p.ruolo) or Ruoli.gruppo(p.ruolo) != p.pos):
		p.erase("ruolo")
		p.erase("ruolo2")
	if not JS.is_integer(p.get("pot")):
		p["pot"] = overall(p)


func _calendario_valido(st: Dictionary) -> bool:
	if not st.get("fix") is Array or st.fix.size() != 3 or not st.get("tab") is Dictionary:
		return false
	for d in 3:
		if not st.fix[d] is Array or st.fix[d].size() != giornate_di(st):
			return false
		for giornata: Variant in st.fix[d]: # ogni giornata: metà delle squadre partite [casa, ospiti] della divisione
			if not giornata is Array or giornata.size() != (st.divs[d] as Array).size() / 2:
				return false
			for hw: Variant in giornata:
				if not hw is Array or hw.size() != 2 or not st.divs[d].has(hw[0]) or not st.divs[d].has(hw[1]):
					return false
		for id: String in st.divs[d]:
			if not st.tab.get(id) is Dictionary:
				return false
			for k: String in ["p", "w", "d", "l", "gf", "ga", "pts"]:
				if not JS.is_integer(st.tab[id].get(k)):
					return false
	if not st.get("res") is Array:
		st["res"] = []
	return true


## salvataggi vecchi: numeri di maglia mancanti assegnati (senza doppioni). Stile della divisa, stemma e aspetto
## dei giocatori non si scrivono: se mancano si calcolano sempre uguali (kitStyle(), crest(), lookOf()).
func upgrade() -> void:
	if s is Dictionary and s.get("squad") is Array:
		ensureNums()
		if s.get("lineup") is Array and s.lineup.size() > 0:
			var prima: Array = s.lineup.duplicate()
			tieniCampione() # salvataggi vecchi col campione in panchina
			_panchina_dopo(prima)


func ensureNums() -> void:
	var nums := Asp.squadNumbers(s.squad)
	for p: Dictionary in s.squad:
		p["num"] = nums[p.id]


func save() -> bool:
	if not s is Dictionary:
		return false
	return Salv.scrivi(percorso, s)


func reset() -> void:
	Salv.cancella(percorso)
	s = null


func rnd() -> float:
	s.seed = (int(s.seed) * 1664525 + 1013904223) & JS.M32
	return s.seed / 4294967296.0


# ---------------------------------------------------------------- nuova carriera
func create(name: String, kit: int, seme: int = -1) -> void:
	var seed_value: int = seme if seme >= 0 else (int(Time.get_unix_time_from_system() * 1000.0) ^ randi()) & JS.M32
	var r := JS.rng32(seed_value)
	s = {"v": 1, "seed": seed_value, "club": name, "kit": kit, "crest": Stemma.crestFromSeed(seed_value),
		"kitStyle": Asp.normalizeKitStyle(null), "money": 250, "season": 1, "day": 0, "nextId": 1, "teams": {},
		"divs": [[], [], []], "squad": [], "market": [], "settings": SETTINGS_DEFAULT.duplicate(), "tut": 0,
		"history": [], "last": null}
	var towns: Array = JS.v8_sort((TOWN + TOWN2 if nSquadre > 10 else TOWN).duplicate(), func(_a: Variant, _b: Variant) -> float: return r.call() - 0.5)
	var k := 0
	for d in 3:
		for i in nSquadre:
			if d == 2 and i == 0:
				s.teams.me = {"id": "me", "name": name, "short": _sigla(name, "[^A-Za-zÀ-ú]", "MIA"), "kit": kit, "rating": 0}
				s.divs[d].append("me")
				continue
			var id := "t%d" % k
			var town: String = towns[k]
			k += 1
			var lo: int = divLvl(d)[0]
			var hi: int = divLvl(d)[1]
			var kk := int(floor(r.call() * KITS.size()))
			var t := {"id": id}
			t["name"] = String(pick(r, PRE)) + " " + town
			t["short"] = _sigla(town, "[^A-Za-z]", "")
			t["kit"] = kk
			t["rating"] = JS.jround(lo + r.call() * (hi - lo))
			t["seed"] = int(floor(r.call() * 1e9))
			s.teams[id] = t
			s.divs[d].append(id)
	for pn: Array in [["P", 2], ["D", 6], ["C", 6], ["A", 4]]:
		var n: int = pn[1]
		for i in n:
			var id: int = s.nextId
			s.nextId += 1
			s.squad.append(genPlayer(r, pn[0], 54 + (2 if i < 2 else -1), id, i >= n - 1))
	ensureNums()
	s["formation"] = "4-4-2"
	s["lineup"] = []
	autoLineup()
	s.teams.me.rating = myRating()
	newSeason(true)
	refreshMarket(MARKET_SIZE)
	if ruoli:
		_rosa_nuova()
	novita()
	panchinaIds()
	save()


## rosa appena creata: ruoli assortiti (ROSA_NUOVA) e statistiche coerenti col ruolo (Ruoli.modella: la valutazione
## di ognuno resta quella di prima). Non tocca i numeri casuali della carriera (s.seed).
func _rosa_nuova() -> void:
	s["semeB"] = Asp.hash32("novita", s.club, s.get("seed", 0))
	var quanti := {}
	for p: Dictionary in s.squad:
		var g: String = p.pos
		var k := int(quanti.get(g, 0))
		quanti[g] = k + 1
		var lista: Array = ROSA_NUOVA.get(g, [])
		_nasce(p, lista[k % lista.size()] if not lista.is_empty() else "P")
		_seconde_rarita(p)
	s["tipiRosa"] = true # tipi e seconde già giusti: _tipi_rosa non la ritocca
	autoLineup()
	s.teams.me.rating = myRating()


## giocatore appena generato della mia rosa: sotto-statistiche, ruolo r, statistiche del ruolo, seconda scelta
## (tipo di giocatore del ruolo: true = a caso col seme, testo = quello, il campione lo sceglie nell'editor;
## false / "" = nessuno)
func _nasce(p: Dictionary, r: String, r2: Variant = null, tipo: Variant = true) -> void:
	Sotto.crea(p, JS.rng32(Asp.hash32("sub", s.get("semeB", 0), p.id)))
	var t: Variant = null
	if tipo is bool and tipo:
		t = JS.rng32(Asp.hash32("tipo", s.get("semeB", 0), p.id))
	elif tipo is String and tipo != "":
		t = tipo
	Ruoli.modella(p, r, JS.rng32(Asp.hash32("ruolo", s.get("semeB", 0), p.id)), t)
	if Ruoli.valido(r2) and r2 != r and r2 != "P" and r != "P":
		p["ruolo2"] = r2
		Ruoli.sistema_seconda(p)


## ruolo chiesto da ogni posto della formazione: specifico (sim/ruoli.gd) o, nei confronti col JS, il gruppo
func ruoliPosti(formazione: String = "") -> Array:
	var f: String = formazione if formazione != "" else String(s.formation)
	var F: Array = FORMATIONS.get(f, FORMATIONS["4-4-2"])
	if ruoli:
		return Ruoli.posti(f, F)
	return F.map(func(slot: Array) -> String: return slot[0])


## sigla di 3 lettere: testo senza i caratteri di `togli`, in maiuscolo (o `riserva` se resta vuoto)
static func _sigla(testo: String, togli: String, riserva: String) -> String:
	var re := RegEx.create_from_string(togli)
	var t := re.sub(testo, "", true).left(3).to_upper()
	return t if t != "" else riserva


# ---------------------------------------------------------------- stile della divisa, stemma, aspetto, campione
func kitStyle() -> Dictionary:
	return Asp.normalizeKitStyle(s.get("kitStyle"))


func setKitStyle(st: Variant) -> void:
	s.kitStyle = Asp.normalizeKitStyle(st)
	save()


func crest() -> Dictionary:
	return Stemma.normalizeCrest(s.get("crest"), Stemma.crestFromSeed(Asp.hash32("club", s.club)))


func setCrest(c: Variant) -> void:
	s.crest = Stemma.normalizeCrest(c)
	save()


## stemma di qualunque squadra: la mia, oppure deterministico dal seme (stessa squadra = stesso stemma)
func teamCrest(t: Variant) -> Dictionary:
	if not t is Dictionary or t.get("id") == "me":
		return crest()
	var seme: Variant = t.seed if t.has("seed") else Asp.hash32(t.get("id", "undefined"), t.get("name", "undefined"))
	return Stemma.normalizeCrest(t.get("crest"), Stemma.crestFromSeed(seme))


func setLook(id: int, look: Variant) -> bool:
	var p: Variant = player(id)
	if p == null:
		return false
	p.look = Asp.normalizeLook(look)
	save()
	return true


## campione dell'editor: entra in rosa con ruolo, aspetto e numero scelti; se il numero era di un altro,
## l'altro ne riceve uno libero. opz = {name, pos, look, num}
## ricomincia da capo (Luis 2026-12-01: "restartare da capo senza dover rifare personaggio e squadra"): carriera nuova
## (Terza Divisione, rosa nuova, 250 crediti, pacchetti da zero) con lo stesso nome, divisa, stemma e impostazioni
## della squadra e lo stesso campione (nome, ruoli, aspetto, numero, esultanza, fisico), di nuovo al livello iniziale
## Ricomincia da capo (Luis 2026-12-01; 2026-12-02: "deve cancellare tutto quello che si è giocato ma deve tenere il
## campione (come è fatto, non le statistiche) e lo stemma... come fare nuova carriera"): carriera nuova come
## dall'editor (create + campione) con nome, maglie, stemma, stile della divisa, impostazioni e aspetto/ruolo/numero/
## esultanza/fisico del campione; statistiche del campione, rosa, soldi, pacchetti, obiettivi e record da zero.
## Il tutorial si salta ("in pratica salto il tutorial"): tutDone resta vero, il menu va all'hub (impostazioni.gd).
func ricomincia() -> void:
	var prima: Dictionary = s
	var ch: Variant = campione()
	create(str(prima.club), int(prima.kit))
	s.crest = prima.get("crest", s.crest)
	s.kitStyle = prima.get("kitStyle", s.kitStyle)
	s["tutDone"] = true # il tutorial non si rifà
	if prima.get("guida") is Dictionary:
		s["guida"] = (prima.guida as Dictionary).duplicate(true) # neanche la guida dei menu (scripts/menu/guida.gd)
	if prima.get("settings") is Dictionary:
		s.settings = (prima.settings as Dictionary).duplicate(true)
	if ch is Dictionary:
		var p := addChampion({"name": ch.name, "pos": ch.pos, "ruolo": ch.get("ruolo"), "ruolo2": ch.get("ruolo2"),
			"look": ch.get("look"), "num": ch.get("num"), "tipo": ch.get("tipo")})
		for k: String in ["esultanza", "altezza", "corporatura", "naz"]:
			if ch.has(k):
				p[k] = ch[k]
	save()


func addChampion(opz: Dictionary) -> Dictionary:
	var id: int = s.nextId
	s.nextId += 1
	var pos_ch := String(opz.get("pos", "A"))
	var ruolo_ch: Variant = opz.get("ruolo")
	if Ruoli.valido(ruolo_ch): # editor: si sceglie il ruolo specifico, il gruppo viene da lì
		pos_ch = Ruoli.gruppo(ruolo_ch)
	var p := genPlayer(func() -> float: return rnd(), pos_ch, CHAMP_LEVEL, id, true)
	if ruoli:
		_nasce(p, ruolo_ch if Ruoli.valido(ruolo_ch) else String(Ruoli.PREDEFINITO.get(pos_ch, "ATT")), opz.get("ruolo2"),
			str(opz.get("tipo", "")) if opz.get("tipo") is String else false) # tipo scelto nell'editor (Luis 2026-12-11)
	var nome: Variant = opz.get("name")
	var testo := (JS.js_str(nome) if nome != null and nome != "" else "").strip_edges().left(20)
	if testo != "":
		p.name = testo
	p["look"] = Asp.normalizeLook(opz.get("look"))
	p["champ"] = true
	var num: Variant = opz.get("num")
	if JS.is_integer(num) and num >= 1 and num <= 99:
		for q: Dictionary in s.squad:
			if q.get("num") == int(num):
				q.erase("num")
		p["num"] = int(num)
	s.squad.insert(0, p)
	ensureNums()
	autoLineup()
	s.teams.me.rating = myRating()
	save()
	return p


## giornate della stagione: andata e ritorno tra le squadre della divisione (18 con 10 squadre, 38 con 20)
static func giornate_di(st: Dictionary) -> int:
	var n := 10
	if st.get("divs") is Array and not (st.divs as Array).is_empty() and st.divs[0] is Array:
		n = maxi(2, (st.divs[0] as Array).size())
	return (n - 1) * 2


func giornate() -> int:
	return giornate_di(s)


func div() -> int:
	for d in s.divs.size():
		if s.divs[d].has("me"):
			return d
	return -1


func team(id: String) -> Variant:
	if not s.teams.has(id) and id.begins_with("ch"):
		return Champions.squadra(self, id) # squadre inedite della Champions
	return s.teams.get(id)


func player(id: Variant) -> Variant:
	for p: Dictionary in s.squad:
		if p.id == id:
			return p
	return null


# ---------------------------------------------------------------- stagione
func newSeason(first: bool = false) -> void:
	s["day"] = 0
	s["fix"] = []
	s["tab"] = {}
	s["res"] = []
	for d in 3:
		var ids: Array = JS.v8_sort(s.divs[d].duplicate(), func(_a: Variant, _b: Variant) -> float: return rnd() - 0.5)
		s.fix.append(roundRobin(ids))
		for id: String in ids:
			s.tab[id] = {"p": 0, "w": 0, "d": 0, "l": 0, "gf": 0, "ga": 0, "pts": 0}
	if not first:
		for p: Dictionary in s.squad:
			p.goals = 0
			p.assists = 0
			p.apps = 0


## classifica della divisione d: [{id, p, w, d, l, gf, ga, pts}] dal primo all'ultimo
func table(d: int) -> Array:
	var rows: Array = []
	for id: String in s.divs[d]:
		var row := {"id": id}
		row.merge(s.tab[id])
		rows.append(row)
	return JS.v8_sort(rows, func(a: Dictionary, b: Dictionary) -> float:
		var x: int = b.pts - a.pts
		if x == 0:
			x = (b.gf - b.ga) - (a.gf - a.ga)
		if x == 0:
			x = b.gf - a.gf
		if x == 0:
			x = -1 if String(a.id) < String(b.id) else 1
		return float(x))


func myRating() -> int:
	var FR := ruoliPosti()
	var t := 0
	for i in s.lineup.size():
		var p: Variant = player(s.lineup[i])
		t += overallAs(p, FR[i]) if p != null else 30
	return JS.jround(t / 11.0)


## prossima partita: {home, opp (squadra), day (1..18), div}; null a stagione finita
func nextMatch() -> Variant:
	var d := div()
	if champions: # turno di Champions se è il suo momento (Luis 2026-12-01, champions.gd)
		var ch: Variant = Champions.prossima(self)
		if ch != null:
			return ch
	if s.day >= giornate():
		return null
	var m: Array = []
	for x: Array in s.fix[d][s.day]:
		if x[0] == "me" or x[1] == "me":
			m = x
			break
	if m.is_empty():
		return null
	var home: bool = m[0] == "me"
	return {"home": home, "opp": team(m[1] if home else m[0]), "day": s.day + 1, "div": d}


func autoLineup() -> void:
	var prima: Array = (s.lineup as Array).duplicate() if s.get("lineup") is Array else []
	var F: Array = FORMATIONS[s.formation]
	var FR := ruoliPosti()
	var used := {}
	var l: Array = []
	l.resize(F.size())
	var order: Array = range(F.size())
	JS.v8_sort(order, func(a: int, b: int) -> float: return float("PADC".find(F[a][0]) - "PADC".find(F[b][0])))
	for i: int in order:
		var best: Variant = null
		var bo := -INF
		for p: Dictionary in s.squad:
			if not used.has(p.id):
				var o := _punti_posto(p, FR[i])
				if o > bo:
					bo = o
					best = p
		l[i] = best.id
		used[best.id] = true
	s.lineup = _sistema_posti(l, FR) if ruoli else l
	schieraSani()
	tieniCampione()
	_panchina_dopo(prima)


## ruoli specifici: la scelta "il migliore posto per posto" lascia errori (l'esterno finito terzino e un mediano al
## suo posto): finché la somma delle valutazioni cresce si scambiano due titolari, entra uno dalla panchina, o entra
## uno dalla panchina spostando un titolare in un altro posto (il terzo esce). Niente numeri casuali.
func _sistema_posti(l: Array, FR: Array) -> Array:
	var out := l.duplicate()
	var n := out.size()
	var val := {} # id → valutazione in ogni posto
	for p: Dictionary in s.squad:
		var riga: Array = []
		for i in n:
			riga.append(_punti_posto(p, FR[i]))
		val[p.id] = riga
	for id: Variant in out:
		if not val.has(id):
			return out
	for _giro in 12:
		var mosso := false
		for a in n:
			for b in range(a + 1, n):
				if val[out[a]][b] + val[out[b]][a] > val[out[a]][a] + val[out[b]][b]:
					var x: Variant = out[a]
					out[a] = out[b]
					out[b] = x
					mosso = true
		for p: Dictionary in s.squad:
			if out.has(p.id):
				continue
			var fatto := false
			for a in n:
				if val[p.id][a] > val[out[a]][a]:
					out[a] = p.id
					fatto = true
					break
				for b in n:
					if b != a and val[p.id][a] + val[out[a]][b] > val[out[a]][a] + val[out[b]][b]:
						out[b] = out[a]
						out[a] = p.id
						fatto = true
						break
				if fatto:
					break
			mosso = mosso or fatto
		if not mosso:
			break
	return out


## punti del giocatore nel posto per la formazione automatica: la valutazione nel posto, ma un terzino su un'ala (o
## un'ala da terzino, Ruoli.VIETATI) solo se non c'è proprio nessun altro
const PREMIO_SUO_RUOLO := 0.5 # punti in più nel proprio ruolo, solo per spareggiare (formazione automatica)


func _punti_posto(p: Dictionary, posto: String) -> float:
	var o := float(overallAs(p, posto))
	# la formazione automatica guarda quanto rende davvero nel posto (pesi del ruolo del posto), anche se in seconda
	# scelta la valutazione mostrata è quella del suo ruolo (Ruoli.overall_come, Luis 2026-12-08)
	if ruoli and Ruoli.valido(p.get("ruolo")) and posto.length() > 1 and posto != str(p.ruolo):
		o = Ruoli.valuta(p, posto) * Ruoli.fattore(p, posto, 0.55) - Ruoli.meno(p, posto)
	if ruoli and Ruoli.vietato(p, posto):
		o -= PENALE_VIETATO
	# a pari valutazione prima chi ha quel ruolo
	if ruoli and str(p.get("ruolo", "")) == posto:
		o += PREMIO_SUO_RUOLO
	return o


## dopo vendite e acquisti: riempie i buchi della formazione
func fixLineup() -> void:
	var prima: Array = (s.lineup as Array).duplicate()
	var ids := {}
	for p: Dictionary in s.squad:
		ids[p.id] = true
	var used := {}
	var nuova: Array = []
	for id: Variant in s.lineup:
		if id != null and ids.has(id) and not used.has(id):
			used[id] = true
			nuova.append(id)
		else:
			nuova.append(null)
	s.lineup = nuova
	var FR := ruoliPosti()
	for i in s.lineup.size():
		if s.lineup[i] != null:
			continue
		var best: Variant = null
		var bo := -INF
		for p: Dictionary in s.squad:
			if not used.has(p.id):
				var o := _punti_posto(p, FR[i])
				if o > bo:
					bo = o
					best = p
		if best != null:
			s.lineup[i] = best.id
			used[best.id] = true
	schieraSani()
	tieniCampione()
	_panchina_dopo(prima)


## la panchina: i giocatori che possono entrare in partita (con rosaInfinita i convocati, al massimo PANCHINA_MAX;
## come il web tutti i non titolari)
func bench() -> Array:
	if rosaInfinita:
		return panchinaIds().map(func(id: Variant) -> Variant: return player(id))
	var out: Array = []
	for p: Dictionary in s.squad:
		if not s.lineup.has(p.id):
			out.append(p)
	return out


## scambia due giocatori (titolare/titolare o titolare/panchina). Il campione non va in panchina (Luis 2026-11-24),
## tranne in partita (in_partita: sostituzione dalla pausa; alla partita dopo torna titolare, tieniCampione).
## Con rosaInfinita chi è in tribuna non entra in campo: prima va convocato in panchina (convoca)
func swap(a: int, b: int, in_partita := false) -> void:
	if not canSwap(s.lineup, a, b) or entraInfortunato(a, b):
		return
	if not in_partita and campioneInPanchina(a, b):
		return
	if inTribuna(a) or inTribuna(b):
		return
	var prima: Array = s.lineup.duplicate()
	s.lineup = swapLineup(s.lineup, a, b)
	_panchina_dopo(prima) # chi esce dal campo prende il posto in panchina di chi è entrato
	save()


# ---------------------------------------------------------------- panchina e tribuna (Luis 2026-12-04)
# "Aumenta gli spazi delle carte, rendili infiniti... in rosa un pulsante che fa lo switch tra rosa, panchina e
# inventario": la rosa non ha limite (rosaInfinita), in partita vanno gli 11 titolari e i PANCHINA_MAX convocati
# della panchina (s.panchina, lista di id), tutti gli altri sono in tribuna (il termine del calcio per chi non è
# convocato). Si cambia nella Rosa: vista Panchina o Tribuna, trascinando o col tasto del pannello del giocatore.

## id dei convocati in panchina, nell'ordine scelto: in rosa, non titolari, senza doppioni, al massimo
## PANCHINA_MAX (chi è di troppo passa in tribuna). Salvataggio senza s.panchina: i migliori non titolari.
## Come il web (rosaInfinita falso): tutti i non titolari
func panchinaIds() -> Array:
	if not s is Dictionary or not s.get("squad") is Array or not s.get("lineup") is Array:
		return []
	if not rosaInfinita:
		return bench().map(func(p: Dictionary) -> Variant: return p.id)
	if not s.get("panchina") is Array:
		s["panchina"] = _panchina_predefinita()
	var in_rosa := {}
	for p: Dictionary in s.squad:
		in_rosa[p.id] = true
	var out: Array = []
	for id: Variant in s.panchina:
		if out.size() >= PANCHINA_MAX:
			break
		if JS.is_integer(id) and in_rosa.has(int(id)) and not s.lineup.has(int(id)) and not out.has(int(id)):
			out.append(int(id))
	s.panchina = out
	return out


## chi è in tribuna: in rosa, non titolare e non in panchina (come il web nessuno)
func tribuna() -> Array:
	if not rosaInfinita:
		return []
	var pan := panchinaIds()
	return s.squad.filter(func(p: Dictionary) -> bool: return not s.lineup.has(p.id) and not pan.has(p.id))


func inPanchina(id: Variant) -> bool:
	return JS.is_integer(id) and panchinaIds().has(int(id))


func inTribuna(id: Variant) -> bool:
	return rosaInfinita and player(id) != null and not s.lineup.has(id) and not inPanchina(id)


## panchina dei salvataggi vecchi (e della carriera nuova): un portiere di riserva e poi i non titolari migliori
func _panchina_predefinita() -> Array:
	var resto: Array = []
	for i in s.squad.size():
		var p: Dictionary = s.squad[i]
		if not s.lineup.has(p.id):
			resto.append([overall(p), i, p])
	resto.sort_custom(func(x: Array, y: Array) -> bool: return x[0] > y[0] if x[0] != y[0] else x[1] < y[1])
	var out: Array = []
	for r: Array in resto:
		if r[2].pos == "P":
			out.append(r[2].id)
			break
	for r: Array in resto:
		if out.size() >= PANCHINA_MAX:
			break
		if not out.has(r[2].id):
			out.append(r[2].id)
	return out


## dopo un cambio dei titolari (prima = titolari di prima): chi è entrato in campo dalla panchina lascia il suo
## posto a chi è uscito dal campo; chi esce ancora va in fondo alla panchina se c'è posto, sennò in tribuna
func _panchina_dopo(prima: Array) -> void:
	if not rosaInfinita or not s.get("panchina") is Array:
		return
	var uscite: Array = []
	for id: Variant in prima:
		if id != null and not s.lineup.has(id) and player(id) != null:
			uscite.append(id)
	var pan: Array = []
	for id: Variant in s.panchina:
		if s.lineup.has(id):
			if not uscite.is_empty():
				pan.append(uscite.pop_front())
		else:
			pan.append(id)
	pan.append_array(uscite)
	s.panchina = pan
	panchinaIds()


## un giocatore nuovo in rosa (pacchetto, mercato) va in panchina se c'è posto, sennò in tribuna
func nuovoInRosa(id: Variant) -> void:
	if not rosaInfinita or player(id) == null or s.lineup.has(id):
		return
	var pan := panchinaIds()
	if pan.size() < PANCHINA_MAX and not pan.has(id):
		pan.append(id)
		s.panchina = pan


## la rosa non ha più posto? (con rosaInfinita mai)
func rosaPiena() -> bool:
	return not rosaInfinita and s.squad.size() >= SQUAD_MAX


## dalla tribuna alla panchina: "" se fatto, altrimenti il motivo (panchina piena)
func convoca(id: Variant) -> String:
	if player(id) == null:
		return "Giocatore non trovato"
	if not inTribuna(id): # già in campo o in panchina
		return ""
	var pan := panchinaIds()
	if pan.size() >= PANCHINA_MAX:
		return Lingua.t("Panchina piena (massimo %d): trascinalo su uno della panchina") % PANCHINA_MAX
	pan.append(id)
	s.panchina = pan
	save()
	return ""


## dalla panchina alla tribuna; false se non era in panchina
func mandaInTribuna(id: Variant) -> bool:
	if not rosaInfinita or not inPanchina(id):
		return false
	var pan := panchinaIds()
	pan.erase(int(id))
	s.panchina = pan
	save()
	return true


## scambia uno della panchina con uno della tribuna (quello della tribuna prende il posto in panchina); false se
## non sono uno in panchina e uno in tribuna
func scambiaRiserve(a: Variant, b: Variant) -> bool:
	var pa := inPanchina(a)
	if pa == inPanchina(b) or not (inTribuna(a) or inTribuna(b)):
		return false
	var dentro: Variant = a if pa else b
	var fuori: Variant = b if pa else a
	var pan := panchinaIds()
	pan[pan.find(int(dentro))] = int(fuori)
	s.panchina = pan
	save()
	return true


## Rosa → Riserve → "Aggiungi alla rosa" → Sostituisci (Luis 2026-12-09): la riserva r prende il posto di chi (titolare
## nel suo posto, o uno della panchina nel suo posto in panchina) e chi esce va tra le riserve. "" se fatto, altrimenti
## il motivo: il campione resta in campo, un infortunato non entra tra i titolari
func sostituisciConRiserva(r: Variant, chi: Variant) -> String:
	if player(r) == null or player(chi) == null or not inTribuna(r):
		return "Giocatore non trovato"
	if inPanchina(chi):
		scambiaRiserve(r, chi)
		return ""
	var i: int = s.lineup.find(chi)
	if i < 0:
		return "Giocatore non trovato"
	var ch: Variant = campione()
	if ch != null and ch.id == chi:
		return Lingua.t("%s è il tuo campione: resta sempre in campo") % str(ch.name)
	if infortunio(r) > 0:
		return Lingua.t("%s è infortunato: non può giocare (ancora %d)") % [str(player(r).name), infortunio(r)]
	s.lineup[i] = r
	save()
	return ""


# ---------------------------------------------------------------- posto vuoto (Luis 2026-12-11)
# "Dalla pagina della rosa... manda alle riserve. Poi rimane lo spazio vuoto... non si può uscire dalla rosa finché
# non ci sono tutti i giocatori... si apre il foglio delle riserve con tutti i giocatori che possono giocare in quel
# ruolo, da quelli col ruolo principale, poi col secondario, poi compatibile e infine gli ultimi, in ordine di rating
# che avrebbero in quella zona". Il posto vuoto è un null in s.lineup; se il gioco si chiude così, al caricamento
# fixLineup lo riempie col migliore.

## un titolare va tra le riserve e il suo posto resta vuoto: "" se fatto, altrimenti il motivo (il campione resta)
func mandaAlleRiserve(id: Variant) -> String:
	var i: int = s.lineup.find(id) if JS.is_integer(id) else -1
	if i < 0 or player(id) == null:
		return "Giocatore non trovato"
	var ch: Variant = campione()
	if ch != null and ch.id == id:
		return Lingua.t("%s è il tuo campione: resta sempre in campo") % str(ch.name)
	s.lineup[i] = null
	panchinaIds()
	save()
	return ""


## indici dei posti della formazione senza giocatore
func postiVuoti() -> Array:
	var out: Array = []
	for i in (s.lineup as Array).size():
		if player(s.lineup[i]) == null:
			out.append(i)
	return out


## chi può andare nel posto i: tutti i non titolari sani (panchina e riserve) come [{p, livello, voto}], livello
## 0 = suo ruolo, 1 = seconda scelta, 2 = compatibile, 3 = gli altri; in ogni livello dal voto più alto in quel posto
func candidatiPosto(i: int) -> Array:
	var FR := ruoliPosti()
	if i < 0 or i >= FR.size():
		return []
	var r: String = FR[i]
	var out: Array = []
	for p: Dictionary in s.squad:
		if s.lineup.has(p.id) or infortunio(p.id) > 0:
			continue
		out.append({"p": p, "livello": livelloPosto(p, r), "voto": overallAs(p, r)})
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if a.livello != b.livello:
			return a.livello < b.livello
		return a.voto > b.voto if a.voto != b.voto else str(a.p.name) < str(b.p.name))
	return out


## quanto il posto r è suo: 0 suo ruolo, 1 seconda scelta, 2 compatibile, 3 no
func livelloPosto(p: Dictionary, r: String) -> int:
	if not ruoli or not Ruoli.valido(p.get("ruolo")) or r.length() < 2:
		return 0 if str(p.get("pos", "")) == (Ruoli.gruppo(r) if Ruoli.valido(r) else r) else 3
	if str(p.ruolo) == r:
		return 0
	if Ruoli.e_seconda(p, r):
		return 1
	if r in Ruoli.COMPATIBILI.get(str(p.ruolo), []) and not Ruoli.vietato(p, r):
		return 2
	return 3


## mette id (panchina o riserve) nel posto vuoto i: "" se fatto, altrimenti il motivo
func riempiPosto(i: int, id: Variant) -> String:
	if i < 0 or i >= (s.lineup as Array).size() or player(s.lineup[i]) != null:
		return "Posto già occupato"
	if player(id) == null or s.lineup.has(id):
		return "Giocatore non trovato"
	if infortunio(id) > 0:
		return Lingua.t("%s è infortunato: non può giocare (ancora %d)") % [str(player(id).name), infortunio(id)]
	s.lineup[i] = int(id)
	panchinaIds() # se era in panchina, lascia il suo posto libero
	save()
	return ""


## forza [minima, massima] delle squadre del computer della divisione d
func divLvl(d: int) -> Array:
	return DIV_LVL_GODOT[d] if livelliGodot else DIV_LVL[d]


## salvataggi di prima dei livelli nuovi (Luis 2026-12-09), una volta sola: le squadre di Prima e Seconda passano
## dalla fascia del web a quella nuova tenendo il loro posto nella fascia (la più forte resta la più forte); anche
## le squadre inedite della Champions in corso salgono alla forza nuova
func _rialza_livelli() -> void:
	if not livelliGodot or s.get("livelliDiv") == true or not s.get("divs") is Array or not s.get("teams") is Dictionary:
		return
	s["livelliDiv"] = true
	for d in mini(2, (s.divs as Array).size()):
		var v: Array = DIV_LVL[d]
		var n: Array = DIV_LVL_GODOT[d]
		for id: Variant in s.divs[d]:
			if id == "me" or not s.teams.get(id) is Dictionary:
				continue
			var t: Dictionary = s.teams[id]
			var f: float = clamp_((float(t.get("rating", v[0])) - v[0]) / float(v[1] - v[0]), 0.0, 1.0)
			t["rating"] = maxi(int(t.get("rating", 0)), JS.jround(n[0] + f * (n[1] - n[0])))
	var ch: Variant = s.get("champions")
	if ch is Dictionary and ch.get("ospiti") is Dictionary:
		for id: Variant in ch.ospiti:
			var t: Dictionary = ch.ospiti[id]
			var f: float = clamp_((float(t.get("rating", 84)) - 84.0) / 6.0, 0.0, 1.0)
			t["rating"] = maxi(int(t.get("rating", 0)), JS.jround(90.0 + f * 5.0))


# ---------------------------------------------------------------- mercato
func refreshMarket(n: int) -> void:
	var d := div()
	var lvl: float = (divLvl(d)[0] + divLvl(d)[1]) / 2.0
	var r := func() -> float: return rnd()
	s.market = s.market.slice(mini(n, s.market.size()))
	while s.market.size() < MARKET_SIZE:
		var pos: String = pick(r, ["P", "D", "D", "D", "C", "C", "C", "A", "A"])
		var level: float = lvl - 5 + r.call() * 16
		var id: int = s.nextId
		s.nextId += 1
		var young: bool = r.call() < 0.3
		var p := genPlayer(r, pos, level, id, young)
		p["price"] = JS.jround(value(p) * (1.1 + r.call() * 0.25))
		s.market.append(p)


## compra dal mercato: "" se fatto, altrimenti il motivo
func buy(id: int) -> String:
	var i := -1
	for k in s.market.size():
		if s.market[k].id == id:
			i = k
			break
	if i < 0:
		return "Giocatore non più disponibile"
	var p: Dictionary = s.market[i]
	if rosaPiena():
		return "Rosa al completo (massimo 24)"
	if s.money < p.price:
		return "Soldi insufficienti"
	s.money -= p.price
	s.market.remove_at(i)
	p.erase("price")
	s.squad.append(p)
	nuovoInRosa(p.id)
	ensureNums()
	save()
	return ""


func sellPrice(p: Dictionary) -> int:
	return JS.jround(value(p) * 0.8)


## vende un giocatore della rosa: "" se fatto, altrimenti il motivo
func sell(id: int) -> String:
	var err := motivoNonVendibile(id)
	if err != "":
		return err
	var p: Dictionary = player(id)
	s.money += sellPrice(p)
	s.squad = s.squad.filter(func(q: Dictionary) -> bool: return q.id != id)
	fixLineup()
	save()
	return ""


## perché questo giocatore non si può vendere ("" = si può): stesse regole per sell e per le offerte ricevute
func motivoNonVendibile(id: int) -> String:
	var p: Variant = player(id)
	if p == null:
		return "Giocatore non trovato"
	if p.get("champ", false): # il campione non si vende mai (Luis 2026-11-25)
		return "Il tuo campione non si vende"
	if s.squad.size() <= SQUAD_MIN:
		return "Servono almeno 14 giocatori in rosa"
	if p.pos == "P":
		var portieri := 0
		for q: Dictionary in s.squad:
			if q.pos == "P":
				portieri += 1
		if portieri <= 1:
			return "Serve almeno un portiere"
	return ""


# ---------------------------------------------------------------- squadre per la partita
func skillOf(rating: float, d: int = 2) -> float:
	var extra: float = DIV_SKILL[d] if d >= 0 and d < DIV_SKILL.size() else 0.0
	return clamp_((rating - 42) / 48.0 + (s.settings.diff - 1) * 0.15 + extra, 0.1, 0.95)


## divisione di una squadra; per chi non è in campionato (amichevoli) la mia
func divOf(t: Variant) -> int:
	var d := -1
	if t is Dictionary and t.get("id", "") != "":
		for x in s.divs.size():
			if s.divs[x].has(t.id):
				d = x
				break
	return d if d >= 0 else div()


## colori della divisa {shirt, shorts, socks, gk: {...}} (0xRRGGBB); alt = divisa di riserva
func kitOf(k: Variant, alt: bool = false) -> Dictionary:
	var c: Array = KITS[int(k)] if JS.is_integer(k) and int(k) >= 0 and int(k) < KITS.size() else KITS[0]
	if alt:
		return {"shirt": c[2], "shorts": c[1], "socks": c[2], "gk": {"shirt": 0x2ad17a, "shorts": 0x15803d, "socks": 0x15803d}}
	return {"shirt": c[1], "shorts": c[2], "socks": c[1], "gk": {"shirt": 0xffa41c, "shorts": 0x222222, "socks": 0xffa41c}}


## aggiunge alla divisa lo stile (maglia, maniche, colletto, motivo, calzettoni) e lo stemma coi colori della squadra
func dress(kit: Dictionary, k: Variant, style: Dictionary, crest_: Dictionary, gk: bool = false) -> Dictionary:
	var c: Array = KITS[int(k)] if JS.is_integer(k) and int(k) >= 0 and int(k) < KITS.size() else KITS[0]
	var st := style.duplicate()
	if gk:
		st.merge({"sleeves": 1, "pattern": 0, "collar": 0}, true)
	kit["style"] = st
	var cr := crest_.duplicate()
	cr["c1"] = c[1]
	cr["c2"] = c[2]
	kit["crest"] = cr
	if gk:
		kit["gloves"] = true
	return kit


## la mia squadra per SimMatch: {name, short, formation, players, bench, skill, kit}
func myMatchTeam() -> Dictionary:
	var kit := dress(kitOf(s.kit), s.kit, kitStyle(), crest())
	kit["gk"] = dress({"shirt": 0x27e0c0, "shorts": 0x0c5c52, "socks": 0x27e0c0}, s.kit, kitStyle(), crest(), true)
	var players: Array = []
	for id: Variant in s.lineup:
		players.append(player(id))
	return {"name": s.club, "short": s.teams.me.short, "formation": s.formation, "players": players, "bench": bench(), "skill": 0.6, "kit": kit}


## squadra del computer per SimMatch (giocatori generati dal seme della squadra e dalla stagione).
## Senza `formazione` è quella del web (sorteggio tra le 4 di C.FORMATIONS_WEB, confronti col JS); con
## `formazione` (avversarioPartita: formazioneDi, anche le formazioni solo Godot) gli stessi numeri casuali
## generano i giocatori per i ruoli di quella formazione.
func aiMatchTeam(t: Dictionary, formazione: String = "") -> Dictionary:
	var r := JS.rng32(int(t.seed) + int(s.season) * 977)
	var fs: Array = C.FORMATIONS_WEB
	var formation: String = fs[int(floor(r.call() * fs.size()))]
	if FORMATIONS.has(formazione):
		formation = formazione
	var F: Array = FORMATIONS[formation]
	var players: Array = []
	for i in F.size():
		players.append(genPlayer(r, F[i][0], float(t.rating), -i - 1))
	# aspetto e numero degli avversari: dal seme della squadra, senza consumare i numeri casuali di r
	for i in players.size():
		players[i]["look"] = Asp.lookCasuale(Asp.hash32(t.seed, i))
		players[i]["num"] = i + 1
	var same: bool = t.kit == s.kit or absi(colorDist(KITS[t.kit][1], KITS[s.kit][1])) < 110
	var kit := kitOf(t.kit, same)
	var st := Asp.kitStyleFromSeed(t.seed)
	var cr := teamCrest(t)
	dress(kit, t.kit, st, cr)
	dress(kit.gk, t.kit, st, cr, true)
	return {"name": t.name, "short": t.short, "formation": formation, "players": players, "skill": skillOf(t.rating, divOf(t)), "kit": kit}


# ---------------------------------------------------------------- risultati
func record(h: String, a: String, gh: int, ga: int) -> void:
	var H: Dictionary = s.tab[h]
	var A: Dictionary = s.tab[a]
	H.p += 1
	A.p += 1
	H.gf += gh
	H.ga += ga
	A.gf += ga
	A.ga += gh
	if gh > ga:
		H.w += 1
		A.l += 1
		H.pts += 3
	elif gh < ga:
		A.w += 1
		H.l += 1
		A.pts += 3
	else:
		H.d += 1
		A.d += 1
		H.pts += 1
		A.pts += 1


## gol a caso (Poisson) tra due squadre di forza rh e ra: [gol casa, gol ospiti]
func simScore(rh: float, ra: float) -> Array:
	var d: float = (rh + 2 - ra) / 13.0
	var gh := _poisson(1.35 * exp(d * 0.5))
	var ga := _poisson(1.2 * exp(-d * 0.5))
	return [gh, ga]


func _poisson(l: float) -> int:
	var k := 0
	var p := exp(-l)
	var s2 := p
	var u := rnd()
	while u > s2 and k < 8:
		k += 1
		p *= l / k
		s2 += p
	return k


## applica il risultato della partita giocata e simula il resto della giornata.
## log = marcatori della partita ([{team, scorer: {id}, assist: {id}}], come m.goalsLog del motore).
## Ritorna {income, wages, others: [[sigla, gol, gol, sigla]], grown: [nomi], season: (fine stagione, se c'è)};
## {} se non c'è una partita da registrare (nel JS sarebbe un errore)
func finishMatch(my: int, opp: int, log: Array = []) -> Dictionary:
	var d := div()
	if nextMatch() == null:
		return {} # stagione già finita: niente da registrare
	var nm: Dictionary = nextMatch()
	if nm.get("coppa", false):
		return _finisci_coppa(nm, my, opp, log)
	var res := {"income": 0, "wages": 0, "others": [], "grown": []}
	s.teams.me.rating = myRating()
	for dd in 3:
		for hw: Array in s.fix[dd][s.day]:
			var h: String = hw[0]
			var a: String = hw[1]
			if h == "me" or a == "me":
				record(h, a, my if h == "me" else opp, opp if h == "me" else my)
				continue
			var sc := simScore(s.teams[h].rating, s.teams[a].rating)
			record(h, a, sc[0], sc[1])
			if dd == d:
				res.others.append([s.teams[h].short, sc[0], sc[1], s.teams[a].short])
	var base: int = DIV_INCOME[d]
	var vinto := base * 0.5 if my > opp else (base * 0.2 if my == opp else 0.0)
	res.income = JS.jround((base * (1.0 if nm.home else 0.6) + vinto + my * base * 0.05) * _incasso_k(d))
	res.wages = _stipendi()
	s.money += res.income - res.wages
	for id: Variant in s.lineup:
		var p: Variant = player(id)
		if p != null:
			p.apps += 1
	for g: Variant in log:
		if not g is Dictionary or g.get("team") != 0:
			continue
		var p: Variant = player(g.scorer.id) if g.get("scorer") is Dictionary else null
		if p != null:
			p.goals += 1
		var q: Variant = player(g.assist.id) if g.get("assist") is Dictionary else null
		if q != null:
			q.assists += 1
	_crescita(res)
	if s.res.size() < s.day:
		s.res.resize(s.day)
	if s.res.size() == s.day:
		s.res.append([my, opp])
	else:
		s.res[s.day] = [my, opp]
	s.last = {"opp": nm.opp.name, "my": my, "op": opp, "day": s.day + 1}
	s.day += 1
	refreshMarket(5)
	if s.day >= giornate():
		res["season"] = endSeason()
	save()
	return res


## partita di Champions (champions.gd): incasso più alto, stipendi come sempre, presenze e gol; il campionato non
## avanza. res.coppa = {turno, finale, altri, vinta, persa, eliminato, premio}
func _finisci_coppa(nm: Dictionary, my: int, opp: int, log: Array) -> Dictionary:
	var res := {"income": 0, "wages": 0, "others": [], "grown": []}
	var base: int = DIV_INCOME[0]
	var vinto := base * 0.5 if my > opp else (base * 0.2 if my == opp else 0.0)
	res.income = JS.jround((base * (1.0 if nm.home else 0.6) + vinto + my * base * 0.05) * Champions.INCASSO_K * _incasso_k(0))
	res.wages = _stipendi()
	s.money += res.income - res.wages
	for id: Variant in s.lineup:
		var p: Variant = player(id)
		if p != null:
			p.apps += 1
	for g: Variant in log:
		if g is Dictionary and g.get("team") == 0 and g.get("scorer") is Dictionary:
			var p: Variant = player(g.scorer.id)
			if p != null:
				p.goals += 1
	_crescita(res)
	res["coppa"] = Champions.registra(self, my, opp)
	res.others = res.coppa.altri
	s.last = {"opp": nm.opp.name, "my": my, "op": opp, "day": s.day, "coppa": true}
	save()
	return res


## stipendi di una partita: 0 nel gioco, 1,4% del valore della rosa come il web (stipendi vero)
func _stipendi() -> int:
	if not stipendi:
		return 0
	var tot := 0
	for p: Dictionary in s.squad:
		tot += value(p)
	return JS.jround(tot * 0.014)


func _incasso_k(d: int) -> float:
	return 1.0 if stipendi else INCASSO_SENZA_STIPENDI[clampi(d, 0, 2)]


# crescita dei giovani che giocano (nel gioco solo il campione: crescitaRosa)
func _crescita(res: Dictionary) -> void:
	var r := func() -> float: return rnd()
	for p: Dictionary in s.squad:
		var played: bool = s.lineup.has(p.id)
		if overall(p) < p.pot and rnd() < (0.3 if played else 0.08):
			var keys: Array
			if p.pos == "P":
				keys = ["por", "fis", "pas"]
			elif p.pos == "D":
				keys = ["dif", "fis", "vel", "pas"]
			elif p.pos == "C":
				keys = ["pas", "dri", "tir", "vel", "dif"]
			else:
				keys = ["tir", "vel", "dri", "pas"]
			var k1: String = pick(r, keys)
			var k2: String = pick(r, keys)
			if not crescitaRosa and not p.get("champ", false):
				continue # solo il campione migliora (estratti lo stesso: stessi numeri casuali dopo)
			p[k1] = mini(99, p[k1] + 1)
			p[k2] = mini(99, p[k2] + 1)
			res.grown.append(p.name)


## promossi e retrocessi per divisione: 2 con 10 squadre (web), 3 con 20
static func promossi(n: int) -> int:
	return 2 if n <= 10 else 3


## a fine stagione ogni divisione torna a nSquadre: si stringe (salvataggi a 20, Luis 2026-12-11) o si allarga
func _adatta_divisioni() -> void:
	_stringi_divisioni()
	_allarga_divisioni()


## salvataggi a 20 squadre (Luis 2026-12-11: 10 per categoria): escono dalla divisione le squadre più lontane dal
## livello della divisione (a pari distanza le ultime della lista), mai la mia né quelle della mia Champions. Restano
## in s.teams (storia, Champions e calendari vecchi le trovano ancora). Niente numeri casuali.
func _stringi_divisioni() -> void:
	var tieni := {"me": true}
	var ch: Variant = s.get("champions")
	if ch is Dictionary:
		for id: Variant in ch.get("squadre", []):
			tieni[str(id)] = true
	for d in 3:
		var lista: Array = s.divs[d]
		if lista.size() <= nSquadre:
			continue
		var mezzo := (float(divLvl(d)[0]) + float(divLvl(d)[1])) / 2.0
		var cand: Array = []
		for i in lista.size():
			var id: String = lista[i]
			if not tieni.has(id):
				cand.append([absf(float(s.teams[id].get("rating", mezzo)) - mezzo), i, id])
		cand.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0] or (a[0] == b[0] and a[1] > b[1]))
		var via := {}
		for k in mini(lista.size() - nSquadre, cand.size()):
			via[cand[k][2]] = true
		s.divs[d] = lista.filter(func(id: String) -> bool: return not via.has(id))


## salvataggi vecchi a 10 squadre (quando erano 20 per categoria): a fine stagione ogni divisione si riempie
## di squadre nuove fino a nSquadre (numeri casuali propri, non quelli della carriera)
func _allarga_divisioni() -> void:
	var r := JS.rng32(Asp.hash32("allarga", s.get("semeB", 0), int(s.season)))
	var nomi: Array = s.teams.values().map(func(t: Dictionary) -> String: return str(t.get("name", "")))
	var citta: Array = (TOWN + TOWN2).filter(func(c: String) -> bool: return not nomi.any(func(n: String) -> bool: return n.ends_with(" " + c)))
	var k := 0
	while s.teams.has("t%d" % k):
		k += 1
	for d in 3:
		while (s.divs[d] as Array).size() < nSquadre:
			var id := "t%d" % k
			k += 1
			var town: String = citta.pop_front() if not citta.is_empty() else "Nuova %d" % k
			var t := {"id": id, "name": String(pick(r, PRE)) + " " + town, "short": _sigla(town, "[^A-Za-z]", ""),
				"kit": int(floor(r.call() * KITS.size())), "rating": JS.jround(divLvl(d)[0] + r.call() * (divLvl(d)[1] - divLvl(d)[0])),
				"seed": int(floor(r.call() * 1e9))}
			s.teams[id] = t
			s.divs[d].append(id)


## fine stagione: premi, promozioni e retrocessioni, età e calo dei vecchi, nuovo calendario e mercato.
## Ritorna {pos, prize, bonus, outcome: "up"|"down"|"stay"|"champ", div, newDiv, retired}
func endSeason() -> Dictionary:
	var d := div()
	var tabs: Array = [table(0), table(1), table(2)]
	var pos := 0
	for i in tabs[d].size():
		if tabs[d][i].id == "me":
			pos = i + 1
	var n: int = tabs[d].size()
	var prize := JS.jround(DIV_INCOME[d] * (11 - pos) * 0.6) if n == 10 else JS.jround(DIV_INCOME[d] * (n + 1 - pos) * 0.6 * 10.0 / n)
	var sale := promossi(n)
	var outcome := "stay"
	var nd: Array = [[], [], []]
	for x in 3:
		for i in tabs[x].size():
			var t: Dictionary = tabs[x][i]
			var to := x
			if i < sale and x > 0:
				to = x - 1
			elif i >= tabs[x].size() - sale and x < 2:
				to = x + 1
			nd[to].append(t.id)
			if t.id == "me":
				outcome = "up" if to < x else ("down" if to > x else ("champ" if x == 0 and i == 0 else "stay"))
			else:
				var tm: Dictionary = s.teams[t.id]
				var lo: int = divLvl(to)[0]
				var hi: int = divLvl(to)[1]
				var spinta := 4 if to < x else (-4 if to > x else 0)
				tm.rating = JS.jround(clamp_(tm.rating + (rnd() - 0.5) * 6 + spinta, lo - 2, hi + 2))
	var bonus: int = DIV_INCOME[d] * 3 if outcome == "up" else (2000 if outcome == "champ" else 0)
	s.money += prize + bonus
	s.history.append({"season": s.season, "div": d, "pos": pos, "outcome": outcome})
	s.divs = nd
	if champions: # Champions la stagione dopo se ho chiuso la Prima tra le prime 3 (champions.gd)
		if d == 0:
			Champions.qualifica(self, tabs[0], int(s.season) + 1)
		else:
			s["champions"] = null
	_adatta_divisioni()
	s.season += 1
	for p: Dictionary in s.squad:
		if not crescitaRosa:
			break # nel gioco l'età e il calo arrivano a metà stagione (crescita_voti.gd), il campione non invecchia
		p.age += 1
		if p.age > 30:
			for k: String in STAT_KEYS:
				if rnd() < 0.5:
					p[k] = maxi(15, p[k] - 1 - (1 if p.age > 33 else 0))
	newSeason(false)
	s.market = []
	refreshMarket(MARKET_SIZE)
	_obiettivo_finito = obiettivo().duplicate() if s.get("obiettivo") is Dictionary else {}
	novita() # solo Godot: obiettivo e rivale della stagione nuova (niente numeri casuali)
	return {"pos": pos, "prize": prize, "bonus": bonus, "outcome": outcome, "div": d, "newDiv": div(), "retired": []}


# ---------------------------------------------------------------- novità solo Godot (fase B)
## chiavi nuove con valori predefiniti (carriere nuove e salvataggi vecchi); obiettivo e rivale della stagione
## corrente se mancano o sono di un'altra stagione / divisione. Niente numeri casuali di `s.seed`.
func novita() -> void:
	if not s is Dictionary or not s.get("squad") is Array:
		return
	if not JS.is_integer(s.get("semeB")):
		s["semeB"] = Asp.hash32("novita", s.club, s.get("seed", 0))
	for k: String in ["forma", "infortuni", "progressi", "voti", "progVoti"]:
		if not s.get(k) is Dictionary:
			s[k] = {}
	if not JS.is_integer(s.get("metaStagione")):
		s["metaStagione"] = 0
	if not s.get("metaCpu") is Dictionary or not s.metaCpu.get("medie") is Dictionary:
		s["metaCpu"] = {"stagione": 0, "medie": {}}
	# statistiche dettagliate (sim/sottostat.gd): chi non le ha (salvataggi vecchi, nuovi arrivati) le riceve,
	# ricavate dalle grandi con un seme fisso per giocatore (le grandi non cambiano)
	for p: Dictionary in s.squad:
		if not Sotto.ha(p):
			Sotto.crea(p, JS.rng32(Asp.hash32("sub", s.semeB, p.id)))
	_ruoli_rosa()
	if not s.has("champions"): # Champions (Luis 2026-12-01): null = non la gioco
		s["champions"] = null
	if not s.get("coppe") is Array:
		s["coppe"] = []
	Pacchetti.prepara(s) # pacchetti di giocatori (Luis 2026-12-01): s.pacchetti con i valori predefiniti
	_tipi_rosa()
	Obiettivi.prepara(s) # obiettivi giornalieri e traguardi (Luis 2026-12-02): s.obiettivi con i valori predefiniti
	CrescitaOb.stato(s) # obiettivi del campione (Luis 2026-12-22): s.crescitaCampione con i valori predefiniti
	_rialza_livelli()
	if tempo1min and s.get("tempo1min") != true and s.get("settings") is Dictionary:
		s.settings["half"] = TEMPO_UN_MINUTO
		s["tempo1min"] = true
	s["piazzati"] = piazzati() # calci piazzati: chiavi mancanti = automatico, chi non è più in rosa si toglie
	# stili di gioco della mia squadra (fase D): mancanti o sconosciuti = equilibrati, come prima
	s["stileAtt"] = Stili.valido_att(s.get("stileAtt"))
	s["stileDif"] = Stili.valido_dif(s.get("stileDif"))
	var ids := {}
	for p: Dictionary in s.squad:
		ids[str(p.id)] = true
	s.forma.clear() # l'energia non c'è più (Luis 2026-12-17): tutti sempre al massimo, anche nei salvataggi vecchi
	var ch: Variant = campione()
	for k: Variant in s.infortuni.keys(): # il campione non salta partite (Luis 2026-11-28): via dai salvataggi vecchi
		if not ids.has(k) or not JS.is_integer(s.infortuni[k]) or s.infortuni[k] <= 0 or (ch != null and k == str(ch.id)):
			s.infortuni.erase(k)
	for k: Variant in s.progressi.keys():
		if not ids.has(k) or not s.progressi[k] is Dictionary:
			s.progressi.erase(k)
	for k: Variant in s.voti.keys():
		if not ids.has(k) or not s.voti[k] is Array or s.voti[k].size() < 2:
			s.voti.erase(k)
	for k: Variant in s.progVoti.keys():
		if not ids.has(k) or not (s.progVoti[k] is float or s.progVoti[k] is int):
			s.progVoti.erase(k)
	Mercato.pulisci(s) # mercato con le squadre: ceduti, trattative, offerte, inVendita
	var d := div()
	if d < 0:
		return
	var altre: Array = []
	var ids_div: Array = []
	for id: String in s.divs[d]:
		if id != "me" and s.teams.has(id):
			altre.append(int(s.teams[id].rating))
			ids_div.append(id)
	var mia := myRating()
	s["rivale"] = Dirigenza.scegli_rivale(s.get("rivale"), ids_div, s.teams, mia)
	var ob: Variant = s.get("obiettivo")
	if not ob is Dictionary or not JS.is_integer(ob.get("stagione")) or int(ob.stagione) != int(s.season) \
			or not Dirigenza.TIPI.has(ob.get("tipo")) or not JS.is_integer(ob.get("posto")):
		s["obiettivo"] = Dirigenza.nuovo(int(s.season), d, mia, altre)


## ruoli specifici per chi nella rosa non li ha (salvataggi vecchi, giocatori comprati dal vecchio mercato): ruolo e
## seconda scelta dal posto in formazione e dalle statistiche, che NON cambiano (Ruoli.assegna_rosa). Il potenziale
## si sposta di quanto si è spostata la valutazione (coi pesi del ruolo), così il margine di crescita resta uguale.
func _ruoli_rosa() -> void:
	if not ruoli:
		return
	var prima := {}
	for p: Dictionary in s.squad:
		if not Ruoli.valido(p.get("ruolo")):
			p.erase("ruolo")
			prima[p.id] = overall(p)
	if prima.is_empty():
		for p: Dictionary in s.squad:
			Ruoli.sistema_seconda(p)
		return
	var lineup: Array = s.lineup if s.get("lineup") is Array else []
	Ruoli.assegna_rosa(s.squad, lineup, ruoliPosti() if FORMATIONS.has(s.get("formation", "")) else [])
	for p: Dictionary in s.squad:
		if prima.has(p.id) and JS.is_integer(p.get("pot")):
			p.pot = int(p.pot) + overall(p) - int(prima[p.id])


## seconde scelte secondo la rarità (Pacchetti.SECONDE_RARITA: bronzo 0, argento 1, oro 2, fuoriclasse 3) per un
## giocatore della mia rosa che non è il campione né un portiere
func _seconde_rarita(p: Dictionary) -> void:
	if not ruoli or p.get("champ", false) or Ruoli.di(p) == "P":
		return
	var n := int(Pacchetti.SECONDE_RARITA.get(Pacchetti.rarita(overall(p)), 1))
	Ruoli.dai_seconde(p, n, JS.rng32(Asp.hash32("seconde", s.get("semeB", 0), p.id)))


## giocatori dei salvataggi di prima (Luis 2026-12-12, "con la stessa logica dei ruoli/rarità/tipologia aggiusta
## anche i giocatori già presenti"), una volta sola (chiave nuova `s.tipiRosa`): chi non ha un tipo prende quello
## più vicino alle sue statistiche (Ruoli.tipo_adatto, spostamenti del tipo con la valutazione uguale) e chi non ha
## già le seconde dei pacchetti nuovi le prende secondo la rarità. Il campione no: lo sceglie lui dal menu Aspetto.
func _tipi_rosa() -> void:
	if not ruoli or s.get("tipiRosa") == true:
		return
	for p: Dictionary in s.squad:
		if p.get("champ", false) or Ruoli.di(p) == "P" or not Ruoli.valido(p.get("ruolo")):
			continue
		if Ruoli.tipo_di(p) == "":
			var prima := overall(p)
			var t := Ruoli.tipo_adatto(p)
			if t != "":
				Ruoli.cambia_ruolo(p, Ruoli.di(p), t)
			if JS.is_integer(p.get("pot")):
				p.pot = int(p.pot) + overall(p) - prima
		if not p.has("seconde") and not p.has("nSeconde"):
			_seconde_rarita(p)
	s["tipiRosa"] = true


## esultanza del giocatore p (campo "esultanza" del campione, fase C): senza campo, o sbagliato, la predefinita.
## Il campo si scrive solo con setEsultanza (editor): addChampion resta identico al JS, i salvataggi vecchi vanno.
static func esultanza_di(p: Variant) -> String:
	return Esultanze.valida(p.get("esultanza") if p is Dictionary else null)


## sceglie l'esultanza del campione (solo lui ne ha una); false se id non è il campione
## nazionalità del campione (scripts/carriera/nazioni.gd, campo nuovo `naz`): solo una di Nazioni.NAZIONI
func setNazione(id: Variant, n: Variant) -> bool:
	var p: Variant = player(id)
	if not p is Dictionary or not p.get("champ", false) or not (n is String and Nazioni.NAZIONI.has(n)):
		return false
	p["naz"] = n
	save()
	return true


func setEsultanza(id: Variant, e: Variant) -> bool:
	var p: Variant = player(id)
	if not p is Dictionary or not p.get("champ", false):
		return false
	p["esultanza"] = Esultanze.valida(e)
	save()
	return true


## altezza e corporatura del campione (indici di Fisico.ALTEZZE / CORPORATURE; solo lui si sceglie il fisico, gli
## altri lo hanno dal seme). Come l'esultanza: lo scrive solo l'editor, addChampion resta identico al JS.
## ruolo e tipo del campione dal menu Aspetto (Luis 2026-12-11): statistiche spostate col ruolo, valutazione uguale
## (Ruoli.cambia_ruolo); solo il campione, mai da o verso la porta
func setRuoloCampione(id: Variant, ruolo: String, tipo: String = "") -> bool:
	var p: Variant = player(id)
	if not p is Dictionary or not p.get("champ", false):
		return false
	if Ruoli.di(p) == ruolo and Ruoli.tipo_di(p) == tipo:
		return true
	if not Ruoli.cambia_ruolo(p, ruolo, tipo):
		return false
	save()
	return true


func setFisico(id: Variant, altezza: Variant, corporatura: Variant) -> bool:
	var p: Variant = player(id)
	if not p is Dictionary or not p.get("champ", false):
		return false
	var f := Fisico.di(p)
	p["altezza"] = int(altezza) if Fisico.valido(altezza) else f.altezza
	p["corporatura"] = int(corporatura) if Fisico.valido(corporatura) else f.corporatura
	save()
	return true


## squadra del computer per la partita (al posto di aiMatchTeam): chi le ho comprato è sostituito da un rimpiazzo
## (mercato_squadre.gd), statistiche col fisico (Fisico.applicaSquadra)
func avversarioPartita(t: Dictionary) -> Dictionary:
	var sq: Dictionary = Fisico.applicaSquadra(evolviCpu(t, Mercato.rimpiazza(self, t, aiMatchTeam(t, formazioneDi(t)))))
	sq["moduli"] = true # posti dei moduli del gioco (C.FORMATIONS_GODOT)
	var st := stileDi(t)
	sq["stileAtt"] = st.att
	sq["stileDif"] = st.dif
	# istruzioni dei giocatori della CPU secondo i loro stili (Luis 2026-11-28), fisse per squadra e stagione
	var F: Array = C.schema(String(sq.get("formation", "4-4-2")))
	var ist := Istr.per_squadra(st.att, st.dif, Ruoli.posti(String(sq.get("formation", "4-4-2")), F), Asp.hash32("istruzioni", t.get("seed", 0), s.season))
	for i in mini(ist.size(), (sq.players as Array).size()):
		if not (ist[i] as Dictionary).is_empty() and sq.players[i] is Dictionary:
			sq.players[i]["istr"] = ist[i]
	return sq


## numeri casuali delle novità per questa giornata (stessa carriera = stessi numeri)
func _rng_novita(nome: String) -> Callable:
	return JS.rng32(Asp.hash32(s.get("semeB", 0), nome, s.season, s.day))


## voti della partita (pagella di voti.gd) → crescita a voti della rosa (campione escluso); dopo la 9ª giornata
## la metà stagione (età +1 e salita/discesa con la media dei voti, anche gli avversari). Aggiunge res.meta_stagione
func _crescita_voti(res: Dictionary, esito: Dictionary, mie: int, loro: int) -> void:
	if crescitaRosa:
		return
	var tab: Variant = esito.get("tabellino")
	var gioc: Variant = tab.get("giocatori") if tab is Dictionary else null
	if gioc is Array and not gioc.is_empty():
		CrescitaVoti.dopo_partita(s.squad, Voti.calcola(gioc, mie, loro), s.voti)
	if res.get("season") == null and int(s.day) >= giornate() / 2 and int(s.metaStagione) != int(s.season):
		res["meta_stagione"] = metaStagione()


## metà stagione (Luis 2026-11-25: le statistiche salgono e scendono solo qui, anche per gli avversari): la mia rosa
## con la media dei voti, gli avversari con la media dai punti del girone d'andata (valgono da adesso in squadraCpu).
## Ritorna {rosa: righe di CrescitaVoti.meta_stagione, cpu: [{id, name, short, media}] dalla migliore}
func metaStagione() -> Dictionary:
	s.metaStagione = int(s.season)
	var rosa: Array = [] if soloCampione else CrescitaVoti.meta_stagione(s.squad, s.voti, _rng_novita("meta"), func(p: Dictionary) -> int: return overall(p))
	var medie := {}
	var cpu: Array = []
	for id: String in s.tab:
		if id == "me" or not s.teams.has(id):
			continue
		var r: Dictionary = s.tab[id]
		var m := CrescitaVoti.media_cpu(int(r.pts), int(r.p))
		medie[id] = m
		cpu.append({"id": id, "name": s.teams[id].name, "short": s.teams[id].short, "media": m, "div": divOf(s.teams[id])})
	s.metaCpu = {"stagione": int(s.season), "medie": medie}
	cpu.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.media > b.media)
	s.teams.me.rating = myRating()
	return {"rosa": rosa, "cpu": cpu}


## giocatori di una squadra della CPU come sono adesso: statistiche dettagliate (seme della squadra e del posto) e,
## dal girone di ritorno, +1 anno e la crescita di metà stagione (CrescitaVoti.meta_cpu). Cambia sq e la ritorna
func evolviCpu(t: Dictionary, sq: Dictionary) -> Dictionary:
	var mc: Variant = s.get("metaCpu")
	var media: Variant = null
	if mc is Dictionary and int(mc.get("stagione", 0)) == int(s.season) and mc.get("medie") is Dictionary:
		media = mc.medie.get(str(t.get("id", "")))
	var FR: Array = Ruoli.posti(String(sq.get("formation", "")), FORMATIONS.get(sq.get("formation", ""), []))
	for i in sq.players.size():
		var p: Dictionary = sq.players[i]
		Sotto.crea(p, JS.rng32(Asp.hash32("subcpu", int(t.seed), int(s.season), i)))
		if ruoli and i < FR.size() and not p.has("ruolo"): # ruolo del posto e statistiche del ruolo
			Ruoli.modella(p, FR[i], JS.rng32(Asp.hash32("ruolocpu", int(t.seed), int(s.season), i)),
				JS.rng32(Asp.hash32("tipocpu", int(t.seed), int(s.season), i)))
		if media != null:
			CrescitaVoti.meta_cpu(p, float(media), JS.rng32(Asp.hash32("metacpu", int(t.seed), int(s.season), i)))
	return sq


## squadra della CPU per il mercato e la partita (aiMatchTeam con la formazione Godot, poi evolviCpu)
func squadraCpu(t: Dictionary) -> Dictionary:
	return evolviCpu(t, aiMatchTeam(t, formazioneDi(t)))


## media dei voti in pagella di id da metà stagione (null se non ha giocato): per le offerte del mercato
func media_voti(id: Variant) -> Variant:
	return CrescitaVoti.media(s.get("voti", {}) if s.get("voti") is Dictionary else {}, id)


## il giocatore principale (creato nell'editor iniziale), o null
func campione() -> Variant:
	for p: Dictionary in s.squad:
		if p.get("champ", false):
			return p
	return null


## giornate di infortunio che restano (0 = sano)
func infortunio(id: Variant) -> int:
	var inf: Variant = s.get("infortuni")
	return int(inf.get(str(id), 0)) if inf is Dictionary else 0 # il campione non è mai nell'elenco (Forma.giornata)


func _ha_infortunati() -> bool:
	return s is Dictionary and s.get("infortuni") is Dictionary and not s.infortuni.is_empty()


## lo scambio a⇄b farebbe entrare in campo un infortunato?
func entraInfortunato(a: Variant, b: Variant) -> bool:
	if s.lineup.has(a) and not s.lineup.has(b):
		return infortunio(b) > 0
	if s.lineup.has(b) and not s.lineup.has(a):
		return infortunio(a) > 0
	return false


## lo scambio a⇄b manderebbe in panchina il campione? (fuori partita non si può, Luis 2026-11-24)
func campioneInPanchina(a: Variant, b: Variant) -> bool:
	var ch: Variant = campione()
	if ch == null:
		return false
	if ch.id == a:
		return s.lineup.has(a) and not s.lineup.has(b)
	if ch.id == b:
		return s.lineup.has(b) and not s.lineup.has(a)
	return false


## il campione è sempre titolare (Luis 2026-11-24: "il giocatore principale non può essere sostituito dalla rosa";
## in partita sì, ma alla partita dopo è di nuovo in campo). Se è in panchina (sostituito in partita, salvataggio
## vecchio) prende il posto del titolare più debole del suo ruolo (sennò del più debole di movimento; il portiere
## solo se è portiere). Non se è infortunato. Ritorna true se ha cambiato la formazione.
func tieniCampione() -> bool:
	var ch: Variant = campione()
	if ch == null or not s.get("lineup") is Array or s.lineup.has(ch.id) or infortunio(ch.id) > 0:
		return false
	var F: Array = FORMATIONS.get(s.formation, FORMATIONS["4-4-2"])
	var FR := ruoliPosti()
	var best := -1
	var bo := 1 << 30
	for giro in 2: # prima i posti del suo ruolo, poi qualunque posto (il portiere solo per un portiere)
		for i in mini(F.size(), s.lineup.size()):
			var r: String = F[i][0]
			if (giro == 0 and r != ch.pos) or (giro == 1 and (r == "P") != (ch.pos == "P")):
				continue
			var q: Variant = player(s.lineup[i])
			var o := overallAs(q, FR[i]) if q != null else -1
			if ruoli and q != null: # meglio il posto dove il campione rende di più
				o -= overallAs(ch, FR[i]) * 2
			if o < bo:
				bo = o
				best = i
		if best >= 0:
			break
	if best < 0:
		return false
	var prima: Array = s.lineup.duplicate()
	s.lineup[best] = ch.id
	_panchina_dopo(prima) # chi lascia il posto al campione prende il suo posto in panchina
	return true


## titolari infortunati → il miglior sostituto sano per quel posto (la CPU fa i cambi). Ritorna [{fuori, dentro}]
func schieraSani() -> Array:
	var cambi: Array = []
	if not _ha_infortunati():
		return cambi
	var prima: Array = s.lineup.duplicate()
	var FR := ruoliPosti()
	for i in s.lineup.size():
		var id: Variant = s.lineup[i]
		if id == null or infortunio(id) <= 0:
			continue
		var best: Variant = null
		var bo := -INF
		for p: Dictionary in s.squad:
			if s.lineup.has(p.id) or infortunio(p.id) > 0:
				continue
			var o := _punti_posto(p, FR[i])
			if o > bo:
				bo = o
				best = p
		if best != null:
			var fuori: Variant = player(id)
			cambi.append({"fuori": fuori.name if fuori != null else "?", "dentro": best.name})
			s.lineup[i] = best.id
	_panchina_dopo(prima) # l'infortunato prende il posto in panchina di chi è entrato
	return cambi


## la mia squadra per la partita (al posto di myMatchTeam): niente infortunati, tutti a energia piena
## (Luis 2026-12-17) e le statistiche tengono conto del fisico (fisico.gd).
## I giocatori sono copie: lo stato della carriera non cambia.
func squadraPartita() -> Dictionary:
	var prima: Array = s.lineup.duplicate()
	schieraSani()
	tieniCampione() # sostituito nella partita prima: torna titolare
	_panchina_dopo(prima)
	var t := myMatchTeam()
	var gioc: Array = []
	for p: Variant in t.players:
		if not p is Dictionary:
			gioc.append(p)
			continue
		var q: Dictionary = Fisico.applica(p) # copia con le statistiche del fisico (altezza, corporatura)
		var ist := istruzioni(p.id)
		if not ist.is_empty():
			q["istr"] = ist # istruzioni del giocatore (sim/istruzioni.gd): le legge il motore
		gioc.append(q)
	t.players = gioc
	t.bench = t.bench.filter(func(p: Dictionary) -> bool: return infortunio(p.id) <= 0).map(func(p: Dictionary) -> Dictionary: return Fisico.applica(p))
	t["stileAtt"] = stileAtt()
	t["stileDif"] = stileDif()
	t["moduli"] = true # posti dei moduli del gioco (C.FORMATIONS_GODOT)
	t["piazzati"] = piazzati() # battitori scelti (chi non è in campo: sceglie il motore)
	return t


# ---------------------------------------------------------------- calci piazzati e capitano (Luis 2026-11-26)
## battitori scelti {rig, punL, punV, angD, angS}: id di un giocatore della rosa, o null = automatico (il motore
## sceglie il migliore in campo, come sempre). Sempre tutte le chiavi; chi non è più in rosa torna automatico.
func piazzati() -> Dictionary:
	var pz: Variant = s.get("piazzati") if s is Dictionary else null
	var out := {}
	for k: String in PIAZZATI:
		var id: Variant = pz.get(k) if pz is Dictionary else null
		out[k] = int(id) if JS.is_integer(id) and player(int(id)) != null else null
	return out


## affida il calcio piazzato k al giocatore id (null = automatico) e salva; false se k o id non vanno
func setPiazzato(k: String, id: Variant) -> bool:
	if not PIAZZATI.has(k) or (id != null and (not JS.is_integer(id) or player(int(id)) == null or player(int(id)).pos == "P")):
		return false
	var pz := piazzati()
	pz[k] = int(id) if id != null else null
	s["piazzati"] = pz
	save()
	return true


# ---------------------------------------------------------------- istruzioni ai giocatori (Luis 2026-11-28)
# Valgono per il posto del modulo, non per il giocatore (Luis: "le istruzioni valgono sul modulo: se sostituisco
# l'attaccante le istruzioni restano"): s.istrModuli = {modulo: {"<posto 0..10>": {chiave: scelta}}} (campo nuovo).
# Il vecchio s.istruzioni (per id del giocatore) si porta una volta sui posti dei titolari (_migra_istruzioni).

## istruzioni del posto i (0..10) del modulo (predefinito quello attuale): solo quelle diverse da "come sempre"
func istruzioniPosto(i: int, modulo: String = "") -> Dictionary:
	_migra_istruzioni()
	var mo: Variant = (s.get("istrModuli") as Dictionary).get(modulo if modulo != "" else str(s.formation))
	return Istr.pulisci(mo.get(str(i)) if mo is Dictionary else null)


## dà al posto i del modulo attuale la scelta per l'istruzione chiave e salva; false se non va
func setIstruzionePosto(i: int, chiave: String, scelta: String) -> bool:
	if i < 0 or i >= 11 or not Istr.valida(chiave, scelta):
		return false
	_migra_istruzioni()
	var tutti: Dictionary = s.istrModuli
	var f := str(s.formation)
	var mo: Dictionary = tutti.get(f) if tutti.get(f) is Dictionary else {}
	var d := istruzioniPosto(i)
	d[chiave] = scelta
	d = Istr.pulisci(d)
	if d.is_empty():
		mo.erase(str(i))
	else:
		mo[str(i)] = d
	if mo.is_empty():
		tutti.erase(f)
	else:
		tutti[f] = mo
	save()
	return true


## istruzioni di chi gioca adesso nel posto del giocatore id ({} se non è titolare)
func istruzioni(id: Variant) -> Dictionary:
	var i: int = s.lineup.find(id) if s is Dictionary and s.get("lineup") is Array else -1
	return istruzioniPosto(i) if i >= 0 else {}


## dà al posto del titolare id la scelta per l'istruzione chiave e salva; false se non va o se è in panchina
func setIstruzione(id: Variant, chiave: String, scelta: String) -> bool:
	if player(id) == null:
		return false
	var i: int = s.lineup.find(id)
	return setIstruzionePosto(i, chiave, scelta) if i >= 0 else false


## compito del posto i del modulo attuale (Luis 2026-12-06, i ruoli di FC, sim/compiti.gd): "<compito>/<modo>" mette
## quel compito e rimette le istruzioni del posto come le vuole il compito; "" = Standard (toglie solo il compito, le
## istruzioni restano). false se il compito non è del ruolo del posto
func setCompitoPosto(i: int, valore: String) -> bool:
	if i < 0 or i >= 11:
		return false
	var ruoli_p := ruoliPosti()
	var ruolo: String = String(ruoli_p[i]) if i < ruoli_p.size() else ""
	var d := istruzioniPosto(i)
	if valore == "":
		d.erase(Istr.Compiti.CHIAVE)
	elif Istr.Compiti.modo(ruolo, valore).is_empty():
		return false
	else:
		d[Istr.Compiti.CHIAVE] = valore
	_scrivi_istruzioni_posto(i, Istr.dal_compito(d, ruolo) if ruoli else d)
	return true


## compito del posto del titolare id ("" = Standard); false se non va o se è in panchina
func setCompito(id: Variant, valore: String) -> bool:
	if player(id) == null:
		return false
	var i: int = s.lineup.find(id)
	return setCompitoPosto(i, valore) if i >= 0 else false


func _scrivi_istruzioni_posto(i: int, d: Dictionary) -> void:
	_migra_istruzioni()
	var tutti: Dictionary = s.istrModuli
	var f := str(s.formation)
	var mo: Dictionary = tutti.get(f) if tutti.get(f) is Dictionary else {}
	d = Istr.pulisci(d)
	if d.is_empty():
		mo.erase(str(i))
	else:
		mo[str(i)] = d
	if mo.is_empty():
		tutti.erase(f)
	else:
		tutti[f] = mo
	save()


func _migra_istruzioni() -> void:
	if s.get("istrModuli") is Dictionary:
		_istr_dal_compito()
		return
	var mo := {}
	var vecchie: Variant = s.get("istruzioni")
	if vecchie is Dictionary and s.get("lineup") is Array:
		for i in mini(s.lineup.size(), 11):
			var d := Istr.pulisci((vecchie as Dictionary).get(str(s.lineup[i])))
			if not d.is_empty():
				mo[str(i)] = d
	s["istrModuli"] = {str(s.formation): mo} if not mo.is_empty() else {}
	_istr_dal_compito()


## una volta sola (chiave `s.istrCompito` Luis 2026-12-12, poi `s.istrCompitoDif` 2026-12-22): nei posti di tutti i
## moduli e negli slot tutte e tre le istruzioni diventano quelle del compito (Istr.dal_compito)
func _istr_dal_compito() -> void:
	if not ruoli or s.get("istrCompitoDif") == true:
		return
	s["istrCompito"] = true
	s["istrCompitoDif"] = true
	var tabelle: Array = [s.istrModuli]
	for x: Variant in (s.get("slotFormazioni") if s.get("slotFormazioni") is Array else []):
		if x is Dictionary and x.get("istr") is Dictionary:
			tabelle.append({str(x.get("formation", "")): x.istr})
	for t: Dictionary in tabelle:
		for f: String in t:
			var mo: Variant = t[f]
			if not mo is Dictionary or not Ruoli.POSTI.has(f):
				continue
			for k: String in (mo as Dictionary).keys():
				var i := int(k)
				var ruolo: String = String(Ruoli.POSTI[f][i]) if i >= 0 and i < 11 else ""
				var d := Istr.dal_compito(mo[k], ruolo)
				if d.is_empty():
					(mo as Dictionary).erase(k)
				else:
					mo[k] = d


# ---------------------------------------------------------------- formazioni salvate (Luis 2026-11-28)
# "5 slot di formazioni da salvare con tattiche e istruzioni": s.slotFormazioni = [null | {formation, stileAtt,
# stileDif, istr: {"<posto>": {...}}, lineup, piazzati}] × SLOT_FORMAZIONI (campo nuovo).
const SLOT_FORMAZIONI := 5


## gli slot (sempre SLOT_FORMAZIONI elementi, null = vuoto)
func slotFormazioni() -> Array:
	var v: Variant = s.get("slotFormazioni") if s is Dictionary else null
	var out: Array = []
	for i in SLOT_FORMAZIONI:
		var x: Variant = v[i] if v is Array and i < (v as Array).size() else null
		if x is Dictionary and C.MODULI_TOLTI.has(str(x.get("formation", ""))):
			# modulo tolto: lo slot resta col modulo che lo sostituisce, titolari e istruzioni dei posti da rifare
			x = (x as Dictionary).duplicate(true)
			x.formation = C.MODULI_TOLTI[str(x.formation)]
			x.erase("istr")
			x["migrato"] = true
		out.append(x if x is Dictionary and C.FORMATIONS.has(str(x.get("formation", ""))) else null)
	return out


## salva nello slot k modulo, stili, istruzioni dei posti, titolari e calci piazzati di adesso
func salvaSlot(k: int) -> bool:
	if k < 0 or k >= SLOT_FORMAZIONI:
		return false
	_migra_istruzioni()
	var sl := slotFormazioni()
	var f := str(s.formation)
	var ist: Variant = (s.istrModuli as Dictionary).get(f)
	sl[k] = {"formation": f, "stileAtt": stileAtt(), "stileDif": stileDif(),
		"istr": (ist as Dictionary).duplicate(true) if ist is Dictionary else {},
		"lineup": (s.lineup as Array).duplicate(), "piazzati": piazzati()}
	s["slotFormazioni"] = sl
	save()
	return true


## carica lo slot k: modulo, stili, istruzioni dei posti, titolari (chi non c'è più o è infortunato lo sostituisce
## il migliore per quel posto) e calci piazzati; false se lo slot è vuoto
func caricaSlot(k: int) -> bool:
	var sl := slotFormazioni()
	if k < 0 or k >= SLOT_FORMAZIONI or sl[k] == null:
		return false
	var x: Dictionary = sl[k]
	_migra_istruzioni()
	var prima: Array = s.lineup.duplicate()
	var f := str(x.formation)
	s.formation = f
	s["stileAtt"] = Stili.valido_att(x.get("stileAtt"))
	s["stileDif"] = Stili.valido_dif(x.get("stileDif"))
	var ist: Variant = x.get("istr")
	if ist is Dictionary and not (ist as Dictionary).is_empty():
		s.istrModuli[f] = (ist as Dictionary).duplicate(true)
	else:
		(s.istrModuli as Dictionary).erase(f)
	var lu: Variant = x.get("lineup")
	if lu is Array and (lu as Array).size() == 11:
		s.lineup = (lu as Array).duplicate()
	if x.get("migrato", false):
		autoLineup()   # slot di un modulo tolto: i titolari del vecchio modulo non stanno nei posti nuovi
	else:
		fixLineup() # chi non è più in rosa (o è infortunato) → il migliore per quel posto; il campione resta titolare
	_panchina_dopo(prima) # i titolari di prima che restano fuori vanno in panchina (se c'è posto)
	var pz: Variant = x.get("piazzati")
	if pz is Dictionary:
		s["piazzati"] = (pz as Dictionary).duplicate()
		s["piazzati"] = piazzati()
	save()
	return true


## riga breve dello slot: "4-3-3 · Possesso · Pressing" ("" se vuoto)
func testoSlot(k: int) -> String:
	var sl := slotFormazioni()
	if k < 0 or k >= SLOT_FORMAZIONI or sl[k] == null:
		return ""
	var x: Dictionary = sl[k]
	return "%s · %s · %s" % [x.formation, Stili.CORTI[Stili.valido_att(x.get("stileAtt"))], Stili.CORTI[Stili.valido_dif(x.get("stileDif"))]]


## il capitano è sempre il campione (niente scelta)
func capitano() -> Variant:
	return campione()


# ---------------------------------------------------------------- stili di gioco (fase D, sim/stili.gd)
func stileAtt() -> String:
	return Stili.valido_att(s.get("stileAtt"))


func stileDif() -> String:
	return Stili.valido_dif(s.get("stileDif"))


## sceglie lo stile d'attacco e/o di difesa della mia squadra (null = lascia com'è) e salva
func setStili(att: Variant, dif: Variant) -> void:
	if att != null:
		s["stileAtt"] = Stili.valido_att(att)
	if dif != null:
		s["stileDif"] = Stili.valido_dif(dif)
	save()


## formazione della squadra del computer in questa stagione (quella che usa in partita, avversarioPartita):
## la formazione del web di aiMatchTeam oppure, per metà delle squadre (dal seme e dalla stagione, senza toccare
## i numeri casuali dei giocatori), una delle sue "cugine" solo Godot (C.FORMAZIONE_CUGINE): così escono tutte.
func formazioneDi(t: Dictionary) -> String:
	var r := JS.rng32(int(t.get("seed", 0)) + int(s.season) * 977)
	var fs: Array = C.FORMATIONS_WEB
	var web: String = fs[int(floor(r.call() * fs.size()))]
	var h := Asp.hash32("formazione", int(t.get("seed", 0)), int(s.season))
	if h % 2 == 1:
		var cugine: Array = C.FORMAZIONE_CUGINE[web]
		return cugine[(h >> 1) % cugine.size()]
	return web


## stile della squadra del computer {att, dif}: fisso per squadra e stagione (seme, nome, forza, formazione)
func stileDi(t: Dictionary) -> Dictionary:
	return Stili.perSquadra(int(t.get("seed", 0)), str(t.get("name", "")), float(t.get("rating", 55)), formazioneDi(t))


func rivale() -> Variant:
	var id: Variant = s.get("rivale")
	return team(id) if id is String and id != "" else null


## la partita contro questa squadra è un derby?
func isDerby(t: Variant) -> bool:
	return t is Dictionary and t.get("id", "") != "" and t.get("id") == s.get("rivale")


func obiettivo() -> Dictionary:
	var ob: Variant = s.get("obiettivo")
	return ob if ob is Dictionary else {}


## dopo finishMatch (partita di campionato): premio del derby, crescita del campione, forma e infortuni,
## e a fine stagione l'obiettivo della dirigenza (premio o penalità) e quello nuovo. Aggiunge a res:
## derby (soldi), crescita {nome, righe}, infortuni [{id, name, giornate}], cambi [{fuori, dentro}],
## offerte [{id, squadra, soldi, scade}] (nuove offerte per i miei giocatori, mercato_squadre.gd),
## obiettivo {tipo, testo, riuscito, soldi, messaggio} (anche in res.season). esito = quello della partita
## ({gol_a, gol_b, me, derby, conteggi}). Ritorna res.
func dopoPartita(res: Dictionary, esito: Dictionary) -> Dictionary:
	if res.is_empty() or not s is Dictionary:
		return res
	var stagione: Variant = res.get("season")
	# obiettivo della stagione giocata: a fine stagione endSeason l'ha già sostituito con quello nuovo
	var ob: Dictionary = _obiettivo_finito if stagione is Dictionary else obiettivo().duplicate()
	_obiettivo_finito = {}
	novita()
	var d: int = int(stagione.div) if stagione is Dictionary else div()
	var base: int = DIV_INCOME[clampi(d, 0, 2)]
	var me := int(esito.get("me", 0))
	var mie := int(esito.get("gol_a", 0)) if me == 0 else int(esito.get("gol_b", 0))
	var loro := int(esito.get("gol_b", 0)) if me == 0 else int(esito.get("gol_a", 0))
	if esito.get("derby", false):
		var premio := Dirigenza.premio_derby(base, mie, loro)
		res["derby"] = premio
		s.money += premio
	var ch: Variant = campione()
	var cont: Variant = esito.get("conteggi", {})
	if ch != null and cont is Dictionary and cont.get(str(ch.id)) is Dictionary:
		# cresce con gli obiettivi del ruolo, non più un po' dopo ogni partita (Luis 2026-12-22, crescita_obiettivi.gd)
		var conti_ch: Dictionary = (cont[str(ch.id)] as Dictionary).duplicate()
		conti_ch["inviolata"] = 1 if loro == 0 else 0
		var cr := CrescitaOb.dopo_partita(s, ch, conti_ch)
		res["crescita"] = {"nome": ch.name, "righe": cr.righe, "fatti": cr.fatti}
	_crescita_voti(res, esito, mie, loro)
	s.teams.me.rating = myRating()
	if stagione is Dictionary:
		Forma.estate(s.infortuni)
		if not ob.is_empty() and int(ob.get("stagione", -1)) == int(s.season) - 1:
			var val := Dirigenza.valuta(ob, int(stagione.pos), base, int(s.money))
			s.money += int(val.soldi)
			res["obiettivo"] = val
			stagione["obiettivo"] = val
		Mercato.nuova_stagione(s) # le squadre si riprendono i giocatori comprati
		novita() # obiettivo e rivale della stagione nuova
	else:
		res["infortuni"] = Forma.giornata(s.squad, s.lineup.duplicate(), s.infortuni, _rng_novita("infortuni"))
		res["cambi"] = schieraSani()
	# offerte delle squadre per i miei giocatori: solo col mercato visibile (Luis 2026-12-01: mercato da parte)
	res["offerte"] = Mercato.ricevi(self, _rng_novita("offerte")) if Pacchetti.MERCATO_VISIBILE else []
	save()
	return res
