# Il campione cresce con gli obiettivi del suo ruolo (Luis 2026-12-22: "Il campione deve crescere ad obiettivi non più
# dopo ogni partita. Ovviamente devono essere obiettivi incrementali e concordi con il ruolo"). Prima cresceva un po'
# dopo ogni partita (crescita.gd, che resta per i confronti).
#
# Ogni ruolo ha 5 scale (SCALE): un conteggio delle partite (gol, assist, contrasti, parate...) e le sotto-statistiche
# che salgono. Il livello n si prende arrivando a passo × n × (n + 1) / 2 (1, 3, 6, 10, 15... volte il passo: sempre
# più difficile, senza fine) e dà +1 a ognuna delle sue sotto-statistiche (al massimo 99).
# Si contano solo le scale del ruolo attuale: cambiando ruolo si riparte da dove erano quelle del ruolo nuovo.
#
# Stato nella carriera (chiave nuova): s.crescitaCampione = {totali: {chiave: quanti}, livelli: {chiave: livello}}
extends RefCounted

const Sotto := preload("res://sim/sottostat.gd")

const MASSIMO := 99

## chiave del conteggio → [testo con %d, passo]. "inviolata" = partita senza gol subiti (non viene dal tabellino)
const CONTI := {
	"gol": ["Segna %d gol", 1],
	"in_porta": ["Fai %d tiri in porta", 2],
	"assist": ["Fai %d assist", 1],
	"passaggi": ["Fai %d passaggi riusciti", 15],
	"dribbling": ["Fai %d dribbling riusciti", 2],
	"scatti": ["Fai %d scatti", 2],
	"testa": ["Vinci %d colpi di testa", 2],
	"contrasti": ["Vinci %d contrasti", 2],
	"intercetti": ["Fai %d intercetti", 2],
	"km": ["Corri %d km", 2],
	"parate": ["Fai %d parate", 2],
	"inviolata": ["Chiudi %d partite senza subire gol", 1],
}

## ruolo → [[chiave, [sotto-statistiche che salgono]], ...]
const SCALE := {
	"ATT": [["gol", ["fin", "pot"]], ["in_porta", ["vol", "lon"]], ["testa", ["tes", "ele"]], ["dribbling", ["drb", "agi"]], ["scatti", ["acc", "vmax"]]],
	"AD": [["gol", ["fin", "eff"]], ["assist", ["cro", "pco"]], ["dribbling", ["drb", "agi"]], ["scatti", ["acc", "vmax"]], ["in_porta", ["lon", "pot"]]],
	"COC": [["assist", ["pco", "plu"]], ["gol", ["fin", "lon"]], ["dribbling", ["drb", "ctl"]], ["passaggi", ["pco", "eff"]], ["in_porta", ["pot", "pun"]]],
	"CC": [["passaggi", ["pco", "plu"]], ["assist", ["plu", "eff"]], ["intercetti", ["int", "equ"]], ["contrasti", ["ctr", "frz"]], ["km", ["res", "acc"]]],
	"CDC": [["intercetti", ["int", "equ"]], ["contrasti", ["ctr", "agg"]], ["passaggi", ["pco", "plu"]], ["km", ["res", "frz"]], ["testa", ["tes", "ele"]]],
	"ED": [["assist", ["cro", "pco"]], ["scatti", ["acc", "vmax"]], ["dribbling", ["drb", "agi"]], ["km", ["res", "ctl"]], ["intercetti", ["int", "ctr"]]],
	"TD": [["contrasti", ["ctr", "agg"]], ["intercetti", ["int", "equ"]], ["assist", ["cro", "pco"]], ["scatti", ["acc", "vmax"]], ["km", ["res", "frz"]]],
	"DC": [["contrasti", ["ctr", "agg"]], ["intercetti", ["int", "equ"]], ["testa", ["tes", "ele"]], ["inviolata", ["frz", "res"]], ["passaggi", ["plu", "pco"]]],
	"P": [["parate", ["rif", "tuf"]], ["inviolata", ["pia", "pre"]], ["passaggi", ["plu", "pco"]]],
}
## ruoli di sinistra = quelli di destra
const UGUALE := {"AS": "AD", "ES": "ED", "TS": "TD"}


static func scale_di(ruolo: String) -> Array:
	return SCALE.get(UGUALE.get(ruolo, ruolo), SCALE.ATT)


## quanto serve per il livello n (n ≥ 1)
static func soglia(chiave: String, n: int) -> int:
	return int(CONTI[chiave][1]) * n * (n + 1) / 2


static func testo(chiave: String, quanti: int) -> String:
	return Lingua.t(String(CONTI[chiave][0])) % quanti


static func stato(s: Dictionary) -> Dictionary:
	var o: Variant = s.get("crescitaCampione")
	if not o is Dictionary:
		o = {}
	for k: String in ["totali", "livelli"]:
		if not o.get(k) is Dictionary:
			o[k] = {}
	s["crescitaCampione"] = o
	return o


static func _valore(p: Dictionary, st: String) -> int:
	return int(Sotto.valore(p, st)) if st != "tes" else int(p.get("tes", 50))


## dopo una partita: somma i conteggi del campione p (conta_giocatori.gd, più "inviolata") alle scale del suo ruolo e
## dà i livelli raggiunti. Ritorna {righe: [{k, nome, su, ora, parte}] come crescita.gd, fatti: [testi degli obiettivi
## raggiunti]}
static func dopo_partita(s: Dictionary, p: Dictionary, conteggi: Dictionary) -> Dictionary:
	var o := stato(s)
	if not Sotto.ha(p):
		Sotto.crea(p, func() -> float: return 0.5)
	var su := {}
	var prima := {}
	var fatti: Array = []
	for sc: Array in scale_di(String(p.get("ruolo", "ATT"))):
		var k: String = sc[0]
		var n := float(conteggi.get(k, 0))
		if n <= 0.0:
			continue
		o.totali[k] = float(o.totali.get(k, 0.0)) + n
		var liv := int(o.livelli.get(k, 0))
		while float(o.totali[k]) >= float(soglia(k, liv + 1)):
			liv += 1
			fatti.append(testo(k, soglia(k, liv)))
			for st: String in sc[1]:
				if not prima.has(st):
					prima[st] = _valore(p, st)
				if _valore(p, st) < MASSIMO:
					Sotto.muovi(p, st, 1)
					su[st] = int(su.get(st, 0)) + 1
		o.livelli[k] = liv
	var righe: Array = []
	for st: String in su:
		var ora := _valore(p, st)
		righe.append({"k": st, "nome": Sotto.NOMI.get(st, st), "su": ora - int(prima[st]), "ora": ora, "parte": 0.0})
	righe.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.su > b.su)
	return {"righe": righe.filter(func(r: Dictionary) -> bool: return int(r.su) > 0), "fatti": fatti}


## le scale del campione per la schermata Obiettivi: [{chiave, testo (prossima soglia), totale, da (soglia del
## livello già preso), soglia, livello, premio ("Finalizzazione +1 · Potenza di tiro +1")}]
static func elenco(s: Dictionary, p: Dictionary) -> Array:
	var o := stato(s)
	var out: Array = []
	for sc: Array in scale_di(String(p.get("ruolo", "ATT"))):
		var k: String = sc[0]
		var liv := int(o.livelli.get(k, 0))
		var premio: Array = []
		for st: String in sc[1]:
			premio.append("%s +1" % Lingua.t(String(Sotto.NOMI.get(st, st))))
		out.append({"chiave": k, "testo": testo(k, soglia(k, liv + 1)), "totale": int(floor(float(o.totali.get(k, 0.0)))),
			"da": soglia(k, liv) if liv > 0 else 0, "soglia": soglia(k, liv + 1), "livello": liv, "premio": " · ".join(premio)})
	return out
