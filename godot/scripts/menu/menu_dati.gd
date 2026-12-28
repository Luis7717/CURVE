# Dati e piccoli aiuti dei menu (porting di src/ui-util.js) e unico punto di contatto coi file della carriera
# (scripts/carriera/: Carriera = career.js, Aspetto = looks.js, StemmaDati = dati di crest.js). Le schermate
# chiamano MenuDati.overall(p), MenuDati.look_of(p), ... e qui si gira tutto alla carriera vera: se un giorno
# cambia un nome là, si corregge solo questo file.
class_name MenuDati
extends RefCounted

const Car := preload("res://scripts/carriera/carriera.gd")
const Asp := preload("res://scripts/carriera/aspetto.gd")
const Stm := preload("res://scripts/carriera/stemma_dati.gd")
const JS := preload("res://scripts/carriera/js.gd")
const Core := preload("res://sim/core.gd")
const Ruoli := preload("res://sim/ruoli.gd")

# ---------------------------------------------------------------- carriera (career.js)
const DIV_NAMES := Car.DIV_NAMES
const POS_NAME := Car.POS_NAME
const KITS := Car.KITS
const POS_FULL := {"P": "Portiere", "D": "Difensore", "C": "Centrocampista", "A": "Attaccante"}

# ---------------------------------------------------------------- ui-util.js
const STATS := [["vel", "VEL"], ["fis", "RES"], ["tir", "TIR"], ["pas", "PAS"], ["dri", "DRI"], ["dif", "DIF"], ["tes", "TES"]]
const GK_STATS := [["por", "POR"], ["pas", "PAS"], ["fis", "RES"], ["vel", "VEL"]]

# ---------------------------------------------------------------- looks.js e crest.js
const SKINS := Asp.SKINS
const HAIR_COLORS := Asp.HAIR_COLORS
const HAIR_STYLES := Asp.HAIR_STYLES
const EYE_SHAPES := Asp.EYE_SHAPES
const FACE_SHAPES := Asp.FACE_SHAPES
const EYE_COLORS := Asp.EYE_COLORS
const BEARD_COLORS := Asp.BEARD_COLORS
const BROWS := Asp.BROWS
const BEARDS := Asp.BEARDS
const BOOTS := Asp.BOOTS
const LOOK_KEYS := Asp.LOOK_KEYS
const LOOK_DEFAULT := Asp.DEFAULT_LOOK
const KIT_OPTS := Asp.KIT_OPTS
const KIT_KEYS := Asp.KIT_KEYS
const CREST_SHAPES := Stm.CREST_SHAPES
const CREST_PATTERNS := Stm.CREST_PATTERNS
const CREST_ICONS := Stm.CREST_ICONS


static func kits() -> Array:
	return KITS


static func kit(i: Variant) -> Array:
	var n := int(i) if (typeof(i) == TYPE_INT or typeof(i) == TYPE_FLOAT) else 0
	return KITS[n] if n >= 0 and n < KITS.size() else KITS[0]


static func div_names() -> Array:
	return DIV_NAMES.map(func(n: String) -> String: return Lingua.t(n))


## sigla a schermo di un gruppo (POR, DIF, CEN, ATT) o di un ruolo specifico (TS, DC, CDC, ...: è già la sigla)
static func pos_name(pos: Variant) -> String:
	return str(POS_NAME.get(str(pos), str(pos)))


# ---------------------------------------------------------------- ruoli specifici (sim/ruoli.gd)
## ruolo del giocatore: quello specifico se ce l'ha, sennò il gruppo (P/D/C/A)
static func ruolo_di(p: Dictionary) -> String:
	var r: Variant = p.get("ruolo")
	return r if Ruoli.valido(r) else str(p.get("pos", "C"))


## seconda scelta del giocatore ("" se non ce l'ha: portiere, giocatori senza ruolo)
static func ruolo2_di(p: Dictionary) -> String:
	return "/".join(Ruoli.seconde_di(p)) if Ruoli.valido(p.get("ruolo")) else "" # più seconde: "CDC/TD"


## gruppo (P/D/C/A) di un ruolo o di un gruppo: per i colori
static func gruppo(r: Variant) -> String:
	return Ruoli.gruppo(str(r))


## nome per esteso: "Terzino destro" (o "Difensore" per chi ha solo il gruppo)
static func ruolo_nome(r: Variant) -> String:
	return Lingua.t(str(Ruoli.NOMI.get(str(r), POS_FULL.get(str(r), str(r)))))


## "DC · 2ª CDC" (sigla del ruolo e della seconda scelta)
static func ruolo_testo(p: Dictionary) -> String:
	var t := Lingua.t(pos_name(ruolo_di(p)))
	var r2 := ruolo2_testo(p)
	return t if r2 == "" else Lingua.t("%s · 2ª %s") % [t, r2]


## seconde scelte tradotte una per una ("CDC/TD"), "" se non ce ne sono
static func ruolo2_testo(p: Dictionary) -> String:
	if not Ruoli.valido(p.get("ruolo")):
		return ""
	return "/".join(Ruoli.seconde_di(p).map(func(x: String) -> String: return Lingua.t(x)))


## il giocatore nel posto `posto` è fuori ruolo? (no nel suo ruolo e nella seconda scelta)
static func fuori_ruolo(p: Dictionary, posto: String) -> bool:
	if Ruoli.valido(p.get("ruolo")):
		return Ruoli.fuori_ruolo(p, posto)
	return Ruoli.gruppo(posto) != str(p.get("pos", ""))


# ---------------------------------------------------------------- valutazioni e soldi
static func overall_as(p: Dictionary, pos: String) -> int:
	return Car.overallAs(p, pos)


static func overall(p: Dictionary) -> int:
	return Car.overall(p)


static func value(p: Dictionary) -> int:
	return Car.value(p)


## soldi della carriera = crediti (Luis 2026-12-01, pacchetti): "1.250 crediti" (Car.fmtMoney resta quella del web)
static func fmt_money(k: float) -> String:
	var n := roundi(absf(k))
	var t := str(n)
	var out := ""
	while t.length() > 3:
		out = Lingua.migliaia() + t.right(3) + out
		t = t.left(t.length() - 3)
	return Lingua.t("%s crediti") % (("-" if k < 0.0 and n > 0 else "") + t + out)


# Math.round del JS (le metà vanno verso +∞)
static func _round_js(x: float) -> int:
	return JS.jround(x)


static func stat_of(p: Dictionary, k: String) -> int:
	return int(Core.headingOf(p)) if k == "tes" else int(p.get(k, 0))


## ordinamento come Array.sort del JS (stabile, stesso ordine del web a pari valore); cmp(a, b) -> numero
static func ordina(a: Array, cmp: Callable) -> Array:
	return JS.v8_sort(a, cmp)


## errore di Carriera.buy/sell: "" (o null) = tutto bene
static func errore(v: Variant) -> String:
	return "" if v == null else str(v)


# fascia di valutazione: colore del numero e del bordo della carta (o1..o4)
static func ovr_cls(o: int) -> String:
	return "o4" if o >= 75 else ("o3" if o >= 65 else ("o2" if o >= 55 else "o1"))


static func hex(n: int) -> String:
	return "#" + ("%06x" % (n & 0xFFFFFF))


static func colore(n: int) -> Color:
	return Color.hex((n << 8) | 0xff)


# ---------------------------------------------------------------- aspetto e stemmi
static func hash32(parts: Array) -> int:
	match parts.size():
		1:
			return Asp.hash32(parts[0])
		2:
			return Asp.hash32(parts[0], parts[1])
		3:
			return Asp.hash32(parts[0], parts[1], parts[2])
		_:
			return Asp.hash32(parts[0], parts[1], parts[2], parts[3])


static func look_from_seed(seed_value: int) -> Dictionary:
	return Asp.lookFromSeed(seed_value)


## look casuale coi colori particolari rari (editor: "Casuale" e campione nuovo)
static func look_casuale(seed_value: int) -> Dictionary:
	return Asp.lookCasuale(seed_value)


static func normalize_look(l: Variant, fallback: Variant = null) -> Dictionary:
	return Asp.normalizeLook(l, fallback)


static func look_of(p: Variant) -> Dictionary:
	return Asp.lookOf(p)


static func normalize_kit_style(st: Variant) -> Dictionary:
	return Asp.normalizeKitStyle(st)


static func kit_style_from_seed(seed_value: int) -> Dictionary:
	return Asp.kitStyleFromSeed(seed_value)


static func crest_from_seed(seed_value: int) -> Dictionary:
	return Stm.crestFromSeed(seed_value)


static func normalize_crest(c: Variant, fallback: Variant = null) -> Dictionary:
	return Stm.normalizeCrest(c, fallback)


static func crest_shapes() -> Array:
	return CREST_SHAPES


static func crest_patterns() -> Array:
	return CREST_PATTERNS


static func crest_icons() -> Array:
	return CREST_ICONS


static func random_name(seed_value: int) -> String:
	return Car.randomName(Asp.seeded(seed_value))


# ---------------------------------------------------------------- lettura comoda di Dictionary e oggetti
## valore di un campo sia da un Dictionary sia da un oggetto (risultati della partita, squadre del motore)
static func campo(o: Variant, k: String, def: Variant = null) -> Variant:
	if o is Dictionary:
		return o.get(k, def)
	if o is Object and o != null:
		var v: Variant = o.get(k)
		return def if v == null else v
	return def
