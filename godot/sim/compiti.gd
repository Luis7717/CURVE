# Compiti dei giocatori (Luis 2026-12-06: "ti mando le immagini di ogni ruolo su FC, adattali al mio gioco"). Come nei
# ruoli di un gioco di calcio: ogni ruolo ha alcuni compiti (Terzino, Tornante, Falso difensore, Regista, Rapace...) e
# ogni compito ha uno, due o tre modi di farlo (Difensivo, Bilanciato, Offensivo, Supporto, Costruzione manovra,
# Svaria...). Ogni modo ha la sua FORMA delle zone di movimento (caselle senza palla e con la palla, pezzi come in
# zone.gd: [colonne verso il centro (negativo = verso la fascia), prima riga, ultima riga]) e le istruzioni che mette
# (sim/istruzioni.gd) quando si sceglie: il compito le rimette tutte, poi si possono cambiare una per una (e le
# istruzioni di zona spostano ancora le caselle del compito).
#
# Dove sta: nelle istruzioni del posto, chiave "compito" = "<compito>/<modo>" (s.istrModuli; senza = "Standard", le zone
# di sempre del ruolo, motore identico). Il portiere non ha caselle: il compito gli mette solo le istruzioni.
# Solo dati e funzioni pure (niente grafica, niente traduzioni, niente numeri casuali).
extends RefCounted

const CHIAVE := "compito"
const STANDARD := "Standard"
const STANDARD_SPIEGA := "Le zone di sempre del ruolo."

## nomi dei modi
const MODI := {
	"difensivo": "Difensivo", "bilanciato": "Bilanciato", "offensivo": "Offensivo", "supporto": "Supporto",
	"costruzione": "Costruzione manovra", "svaria": "Svaria", "versatile": "Versatile", "aggressivo": "Aggressivo",
	"riconquista": "Riconquista palla", "largo": "Gioco largo",
}

## gruppo del ruolo → [[id, nome, spiegazione, [[modo, spiegazione, caselle senza palla, caselle con la palla,
## {istruzione: scelta}] ...]] ...]
const COMPITI := {
	"P": [
		["classico", "Portiere classico", "Resta in porta e pensa a parare.", [
			["bilanciato", "Ogni tanto esce sui palloni lunghi o vaganti.", [], [], {}],
			["difensivo", "Non esce mai dai pali.", [], [], {"libero": "classico", "uscite": "pali"}]]],
		["piedi", "Portiere abile con i piedi", "Gioca coi piedi e si offre per il passaggio; quando difendiamo resta tra i pali.", [
			["costruzione", "Si mette più avanti per aiutare la costruzione.", [], [], {"rinvio": "corto", "libero": "libero"}]]],
		["fuori", "Portiere fuori dai pali", "Ama i rischi: esce dall'area per fermare gli attacchi.", [
			["bilanciato", "Esce sui palloni vicino alla sua area.", [], [], {"uscite": "esce"}],
			["costruzione", "Esce dall'area per prendere palla e far partire l'azione.", [], [], {"rinvio": "corto", "libero": "libero", "uscite": "esce"}]]],
	],
	"T": [
		["terzino", "Terzino", "Protegge la porta e tiene la linea.", [
			["bilanciato", "Ogni tanto si spinge sulla fascia.", [[0, 0, 2], [1, 0, 1]], [[0, 0, 4], [1, 1, 2]], {}],
			["versatile", "Stringe in mezzo per difendere a tre o sale un po' largo.", [[0, 0, 2], [1, 0, 2]], [[0, 0, 3], [1, 0, 2]], {}],
			["difensivo", "Resta dietro coi centrali.", [[0, 0, 2], [1, 0, 1]], [[0, 0, 2], [1, 0, 1]], {"spinta": "bloccato"}]]],
		["tornante", "Tornante", "Sale sulla fascia e poi torna al suo posto.", [
			["bilanciato", "Libero di restare su o rientrare.", [[0, 0, 3], [1, 0, 1]], [[0, 0, 4], [1, 2, 3]], {}],
			["supporto", "Attacca quando abbiamo palla, difende quando ce l'hanno loro.", [[0, 0, 3], [1, 0, 1]], [[0, 1, 5], [1, 2, 3]], {"spinta": "sovrapposizione"}]]],
		["tornante_off", "Tornante offensivo", "Pensa ad avanzare e a dare ampiezza.", [
			["supporto", "Rientra solo sui contropiede.", [[0, 0, 4]], [[0, 1, 5], [1, 3, 4]], {"spinta": "sovrapposizione", "palla_fascia": "fondo"}],
			["offensivo", "Sta ancora più avanti e difende meno.", [[0, 1, 5]], [[0, 2, 5], [1, 4, 4]], {"spinta": "sovrapposizione", "palla_fascia": "fondo", "marcatura": "copre"}]]],
		["falso", "Falso difensore", "Quando abbiamo palla stringe in mezzo al campo.", [
			["difensivo", "Con la palla fa il mediano davanti ai centrali.", [[0, 0, 2], [1, 0, 1]], [[1, 1, 2], [2, 1, 2]], {"palla_fascia": "accentra"}],
			["bilanciato", "Con la palla fa il centrocampista centrale.", [[0, 0, 2], [1, 0, 2]], [[1, 2, 3], [2, 2, 3]], {"palla_fascia": "accentra"}]]],
	],
	"DC": [
		["difensore", "Difensore", "Tiene la linea e chiude gli attaccanti quando serve.", [
			["bilanciato", "Difende la sua zona e sale un po' con la squadra.", [[0, 0, 2], [1, 0, 1], [-1, 0, 0]], [[0, 0, 3], [1, 0, 2]], {}],
			["difensivo", "Solo compiti difensivi: resta basso.", [[0, 0, 1], [1, 0, 1]], [[0, 0, 2], [1, 0, 1]], {"salita": "linea"}]]],
		["stopper", "Stopper", "Esce forte a contrastare e guida il pressing.", [
			["bilanciato", "Anticipa e pressa chi riceve vicino a lui.", [[0, 0, 2], [1, 0, 2]], [[0, 0, 3], [1, 0, 2]], {"marcatura": "stretta"}],
			["aggressivo", "Si alza fino a centrocampo per intercettare.", [[0, 0, 3], [1, 1, 2]], [[0, 0, 3], [1, 0, 2]], {"marcatura": "stretta", "salita": "sale"}]]],
		["laterale", "Laterale", "Si allarga a coprire il terzino (difese a tre).", [
			["difensivo", "Copre il lato senza lasciare la linea.", [[0, 0, 1], [-1, 0, 1]], [[0, 0, 2], [-1, 0, 1]], {}],
			["aggressivo", "Esce sugli avversari larghi e intercetta.", [[0, 0, 2], [-1, 0, 2]], [[0, 0, 2], [-1, 0, 2]], {"marcatura": "stretta"}]]],
		["regista", "Regista difensivo", "Imposta il gioco dalla difesa.", [
			["difensivo", "Sale un po' per far partire la manovra.", [[0, 0, 2], [1, 0, 1], [-1, 0, 0]], [[0, 0, 3], [1, 1, 2]], {"imposta": "imposta"}],
			["costruzione", "Con la palla va a fare il mediano.", [[0, 0, 2], [1, 0, 1]], [[0, 1, 3], [1, 1, 2]], {"imposta": "imposta", "salita": "sale"}],
			["aggressivo", "Intercetta e chiude gli avversari, anche a centrocampo.", [[0, 0, 3], [1, 1, 2]], [[0, 0, 3], [1, 1, 2]], {"imposta": "imposta", "marcatura": "stretta"}]]],
	],
	"CDC": [
		["centromediano", "Centromediano", "Protegge i centrali e con la palla scende tra loro.", [
			["difensivo", "Resta basso, davanti alla difesa.", [[0, 0, 2], [1, 0, 1]], [[0, 0, 2], [1, 0, 1]], {"mediano": "abbassa"}]]],
		["ampiezza", "Centrocampista d'ampiezza", "Marca e copre i lati del campo.", [
			["costruzione", "Con la palla va largo come un esterno.", [[0, 1, 2], [1, 1, 2], [-1, 1, 1]], [[0, 1, 3], [-1, 2, 3], [-2, 2, 3]], {}],
			["difensivo", "Con la palla scende largo come un terzino.", [[0, 1, 2], [1, 1, 2], [-1, 1, 1]], [[0, 1, 2], [-1, 1, 2], [-2, 1, 2]], {}]]],
		["regista_arr", "Regista arretrato", "Costruisce il gioco da dietro.", [
			["difensivo", "Chiude le linee di passaggio e resta dietro.", [[0, 1, 2], [1, 1, 1]], [[0, 1, 2], [1, 1, 2]], {"con_palla": "semplice"}],
			["svaria", "Si muove su tutta la larghezza del campo.", [[0, 1, 3], [1, 1, 3], [-1, 1, 2]], [[0, 1, 3], [1, 1, 3], [-1, 2, 3], [-2, 2, 3]], {"con_palla": "semplice"}],
			["costruzione", "Avanza per dare un passaggio ai compagni.", [[0, 1, 3], [1, 1, 2]], [[0, 1, 4], [1, 2, 3]], {"con_palla": "semplice", "mediano": "accompagna"}]]],
		["incursore", "Incursore", "Sale palla al piede e si inserisce in area.", [
			["bilanciato", "Corre da un'area all'altra sulla corsia centrale.", [[0, 1, 3], [1, 1, 2]], [[0, 1, 5], [1, 3, 4]], {"con_palla": "porta", "mediano": "accompagna"}]]],
		["contenimento", "Centrocampista di contenimento", "Protegge la difesa e recupera palla.", [
			["difensivo", "Si alza solo per un passaggio, poi torna a difendere.", [[0, 1, 2], [1, 1, 2]], [[0, 1, 3], [1, 1, 2]], {"mediano": "abbassa"}],
			["svaria", "Copre tutta la larghezza: chiude le linee e pressa.", [[0, 1, 3], [1, 1, 3], [-1, 1, 2], [-2, 2, 2]], [[0, 1, 3], [1, 1, 3]], {}],
			["riconquista", "Intercetta i passaggi ed esce forte sul portatore.", [[0, 1, 3], [1, 1, 3]], [[0, 1, 3], [1, 2, 3]], {"marcatura": "stretta"}]]],
	],
	"CC": [
		["box", "Box to box", "Corre tra le due aree: ultimo a difendere e primo ad attaccare.", [
			["bilanciato", "Copre il centro del campo in attacco e in difesa.", [[0, 1, 4], [1, 2, 3]], [[0, 1, 5], [1, 2, 4]], {"mezzala": "box"}],
			["riconquista", "Recupera palla e copre il centro.", [[0, 1, 4], [1, 1, 3]], [[0, 1, 5], [1, 2, 4]], {"mezzala": "box", "pressing": "pressa"}]]],
		["regista_arr", "Regista arretrato", "Costruisce il gioco da dietro.", [
			["difensivo", "Chiude le linee di passaggio e resta dietro.", [[0, 1, 2], [1, 1, 2]], [[0, 1, 3], [1, 1, 2]], {"con_palla": "semplice", "mezzala": "copertura"}],
			["costruzione", "Avanza per dare un passaggio ai compagni.", [[0, 1, 3], [1, 2, 3]], [[0, 1, 3], [1, 2, 3]], {"con_palla": "semplice"}]]],
		["contenimento", "Centrocampista di contenimento", "Protegge la difesa e recupera palla.", [
			["difensivo", "Si alza solo per un passaggio, poi torna a difendere.", [[0, 1, 2], [1, 1, 2]], [[0, 1, 3], [1, 2, 2]], {"mezzala": "copertura", "pressing": "posizione"}],
			["riconquista", "Intercetta i passaggi ed esce forte sul portatore.", [[0, 1, 3], [1, 1, 3]], [[0, 1, 3], [1, 2, 3]], {"pressing": "pressa"}]]],
		["regista", "Regista", "Detta i tempi del gioco a centrocampo.", [
			["offensivo", "Più avanti, vicino agli attaccanti.", [[0, 1, 3], [1, 2, 3]], [[0, 2, 4], [1, 3, 4]], {"con_palla": "semplice"}],
			["svaria", "Libero di cercare spazio su tutta la larghezza.", [[0, 2, 3], [-1, 2, 3], [-2, 2, 2]], [[0, 2, 4], [-1, 2, 4], [-2, 3, 3]], {"con_palla": "semplice"}]]],
		["mezzala", "Mezzala", "Allarga il gioco e attacca dal mezzo spazio.", [
			["bilanciato", "Attacca e difende allo stesso modo.", [[0, 1, 3], [-1, 2, 3]], [[0, 2, 4], [-1, 3, 4]], {}],
			["supporto", "Sostiene la manovra più che attaccare o difendere.", [[0, 1, 3], [1, 2, 3]], [[0, 2, 4], [1, 2, 3]], {"con_palla": "semplice"}],
			["offensivo", "Avanza libera, aiuta poco in difesa.", [[0, 2, 3], [-1, 2, 3]], [[0, 3, 5], [-1, 3, 5]], {"mezzala": "box", "pressing": "posizione"}]]],
	],
	"E": [
		["esterno", "Esterno di centrocampo", "Copre tutta la fascia, avanti e indietro.", [
			["difensivo", "Rientra fino alla nostra trequarti.", [[0, 0, 3], [1, 1, 2]], [[0, 1, 4], [1, 2, 3]], {"ripiego": "torna"}],
			["supporto", "Largo a sostenere il possesso, aiuta in difesa.", [[0, 1, 3], [1, 2, 2]], [[0, 1, 4], [1, 2, 4]], {}],
			["costruzione", "Si alza un po' per costruire ma copre se serve.", [[0, 1, 3], [1, 2, 3]], [[0, 1, 4], [1, 2, 4]], {"palla_fascia": "accentra"}]]],
		["ala", "Ala", "Corre sempre lungo la fascia.", [
			["bilanciato", "Attacca e difende, si inserisce da dietro.", [[0, 1, 4]], [[0, 1, 5], [1, 3, 4]], {"palla_fascia": "fondo"}],
			["offensivo", "Si inserisce alle spalle dei difensori.", [[0, 2, 5]], [[0, 3, 5], [1, 4, 5]], {"palla_fascia": "fondo", "ripiego": "alto"}]]],
		["regista_largo", "Regista largo", "Fantasista largo che taglia verso il centro.", [
			["costruzione", "Viene incontro per un passaggio e aiuta in difesa.", [[0, 1, 3], [1, 2, 3]], [[0, 2, 4], [1, 2, 4]], {"palla_fascia": "accentra"}],
			["offensivo", "Avanza per ricevere lungo la fascia.", [[0, 2, 4], [1, 3, 3]], [[0, 3, 5], [1, 3, 4]], {"palla_fascia": "accentra", "ripiego": "alto"}]]],
		["interno", "Attaccante interno", "Parte largo e taglia dentro per tirare.", [
			["bilanciato", "Difende poco, dà linee di passaggio.", [[0, 2, 4], [1, 3, 4]], [[0, 3, 5], [1, 3, 5], [2, 4, 5]], {"palla_fascia": "accentra", "ampiezza": "dentro"}],
			["offensivo", "Taglia al centro e si inserisce in area.", [[0, 3, 4], [1, 3, 4]], [[1, 3, 5], [2, 4, 5]], {"palla_fascia": "accentra", "ampiezza": "dentro", "ripiego": "alto"}]]],
	],
	"COC": [
		["regista", "Regista", "Fantasia e libertà di svariare.", [
			["costruzione", "Torna a prendere palla e a impostare.", [[0, 1, 3], [1, 2, 3]], [[0, 2, 4], [1, 2, 3]], {"con_palla": "semplice", "area": "tra_linee", "ripiego_coc": "aiuta"}],
			["svaria", "Libero di cercare spazio.", [[0, 2, 3], [1, 2, 3], [-1, 2, 2], [-2, 2, 2]], [[0, 2, 4], [1, 2, 4], [-1, 3, 3], [-2, 3, 3]], {"area": "tra_linee"}],
			["bilanciato", "Aiuta in difesa e imposta.", [[0, 1, 3], [1, 2, 3]], [[0, 2, 4], [1, 3, 4]], {"ripiego_coc": "aiuta"}]]],
		["dieci", "10 vecchia scuola", "Il centro del gioco d'attacco.", [
			["offensivo", "Alle spalle delle punte.", [[0, 2, 4], [1, 3, 3]], [[0, 3, 5], [1, 3, 4]], {"area": "tra_linee", "ripiego_coc": "alto"}],
			["versatile", "In mezzo o largo, secondo l'azione.", [[0, 2, 3], [1, 2, 3], [-1, 3, 3], [-2, 3, 3]], [[0, 3, 4], [1, 3, 4], [-1, 3, 4], [-2, 3, 4]], {}],
			["largo", "Si allarga per giocare dalla fascia.", [[0, 2, 3], [-1, 2, 3], [-2, 3, 3]], [[0, 3, 4], [-1, 3, 4], [-2, 3, 4]], {}]]],
		["mezzala", "Mezzala", "Dà ampiezza e crea pericoli dalle fasce.", [
			["bilanciato", "Attacca e difende allo stesso modo.", [[0, 2, 3], [-1, 2, 3]], [[0, 3, 4], [-1, 3, 5]], {}],
			["offensivo", "Avanza libera, aiuta poco in difesa.", [[0, 3, 4], [-1, 3, 4]], [[0, 3, 5], [-1, 3, 5]], {"ripiego_coc": "alto"}],
			["svaria", "Sceglie da che parte andare.", [[0, 2, 3], [1, 2, 3], [-1, 2, 3], [-2, 2, 2]], [[0, 3, 5], [1, 3, 5], [-1, 3, 5]], {}]]],
		["ombra", "Attaccante ombra", "Si inserisce in area alle spalle della punta.", [
			["offensivo", "Sempre pronto a entrare in area.", [[0, 3, 4], [1, 3, 4]], [[0, 4, 5], [1, 4, 5]], {"area": "inserimento", "ripiego_coc": "alto"}]]],
	],
	"A": [
		["ala", "Ala", "Sempre lungo la fascia, aiuta sulle fasce.", [
			["bilanciato", "Quasi tutta la fascia, avanti e indietro.", [[0, 1, 5]], [[0, 2, 5], [1, 4, 5]], {"palla_ala": "fondo"}],
			["offensivo", "Solo in alto, inserimenti alle spalle.", [[0, 3, 5]], [[0, 3, 5], [1, 5, 5]], {"palla_ala": "fondo", "pressione": "resta"}],
			["versatile", "Sceglie quando attaccare e quando difendere.", [[0, 2, 5], [1, 3, 4]], [[0, 3, 5], [1, 3, 5]], {}]]],
		["interno", "Attaccante interno", "Parte largo e taglia dentro per tirare o per l'ultimo passaggio.", [
			["svaria", "Libero di muoversi negli spazi.", [[0, 3, 5], [1, 3, 5]], [[0, 4, 5], [1, 3, 5], [2, 4, 5]], {"palla_ala": "rientra"}],
			["bilanciato", "Aiuta poco in difesa, dà linee di passaggio.", [[0, 3, 5], [1, 4, 5]], [[0, 3, 5], [1, 3, 5], [2, 5, 5]], {"palla_ala": "rientra", "pressione": "resta"}]]],
		["regista_largo", "Regista largo", "Fantasista largo che taglia verso il centro.", [
			["costruzione", "Viene incontro per un passaggio e aiuta in difesa.", [[0, 2, 4], [1, 3, 3]], [[0, 2, 4], [1, 3, 4]], {"cross": "fuori"}],
			["offensivo", "Avanza lungo la fascia.", [[0, 2, 5], [1, 4, 4]], [[0, 3, 5], [1, 3, 4]], {}]]],
	],
	"ATT": [
		["avanzato", "Attaccante avanzato", "Vicino alla linea dei difensori, si fa vedere anche in costruzione.", [
			["versatile", "Gioca largo o si inserisce.", [[0, 3, 5], [1, 4, 5]], [[0, 3, 5], [1, 3, 5], [-2, 4, 5]], {}],
			["supporto", "Si inserisce da dietro o da fuori e pressa.", [[0, 3, 5], [1, 3, 4]], [[0, 3, 5], [1, 3, 5]], {"pressione": "pressa"}],
			["offensivo", "Centrale e avanzato, a caccia di occasioni.", [[0, 4, 5]], [[0, 4, 5], [1, 4, 5]], {"movimento": "profondita"}]]],
		["rapace", "Rapace", "Pensa solo al gol: resta avanti e scatta alle spalle.", [
			["versatile", "Sceglie se rientrare o pressare.", [[0, 4, 5]], [[0, 4, 5]], {"movimento": "profondita"}],
			["supporto", "Pressa forte i difensori.", [[0, 4, 5], [1, 5, 5]], [[0, 4, 5]], {"movimento": "profondita", "pressione": "pressa"}],
			["offensivo", "Sempre sul filo del fuorigioco.", [[0, 5, 5]], [[0, 4, 5]], {"movimento": "profondita", "pressione": "resta"}]]],
		["falso9", "Falso 9", "Arretra davanti alla difesa per dettare i tempi.", [
			["costruzione", "Arretra e fa il regista.", [[0, 3, 4], [1, 3, 3]], [[0, 3, 4], [1, 3, 4]], {"movimento": "incontro", "palla_att": "sponda"}],
			["offensivo", "Arretra e poi si inserisce da dietro.", [[0, 3, 4], [1, 3, 4]], [[0, 3, 5], [1, 3, 4]], {"movimento": "incontro", "palla_att": "punta"}]]],
		["torre", "Torre", "Fisico: tiene palla e aspetta i cross.", [
			["largo", "Si sposta sulle fasce dell'area.", [[0, 3, 5], [1, 4, 5]], [[0, 4, 5], [1, 4, 5], [-1, 4, 5]], {"palla_att": "sponda"}],
			["bilanciato", "Si stacca e fa da sponda, difende poco.", [[0, 3, 5]], [[0, 4, 5], [1, 5, 5]], {"palla_att": "sponda"}],
			["offensivo", "Libero di avanzare, niente difesa.", [[0, 4, 5]], [[0, 4, 5]], {"palla_att": "sponda", "pressione": "resta"}]]],
	],
}


## gruppo dei compiti del ruolo (TD/TS → T, ED/ES/QD/QS → E, AD/AS → A); "" se il ruolo non ne ha
static func gruppo(ruolo: String) -> String:
	match ruolo:
		"TD", "TS":
			return "T"
		"ED", "ES", "QD", "QS":
			return "E"
		"AD", "AS":
			return "A"
	return ruolo if COMPITI.has(ruolo) else ""


## compiti del ruolo: [[id, nome, spiegazione, modi]]
static func del_ruolo(ruolo: String) -> Array:
	return COMPITI.get(gruppo(ruolo), [])


## compito del ruolo con quell'id; [] se non c'è
static func compito(ruolo: String, id: String) -> Array:
	for c: Array in del_ruolo(ruolo):
		if c[0] == id:
			return c
	return []


## modo [modo, spiegazione, senza palla, con la palla, istruzioni] del valore "<compito>/<modo>" per il ruolo; [] se non va
static func modo(ruolo: String, valore: Variant) -> Array:
	if not valore is String or not (valore as String).contains("/"):
		return []
	var c := compito(ruolo, (valore as String).get_slice("/", 0))
	if c.is_empty():
		return []
	for m: Array in c[3]:
		if m[0] == (valore as String).get_slice("/", 1):
			return m
	return []


## il valore "<compito>/<modo>" esiste per qualche ruolo?
static func valido(valore: Variant) -> bool:
	for g: String in COMPITI:
		if not modo(g, valore).is_empty():
			return true
	return false


## [nome del compito, nome del modo] (da tradurre); [] se il valore non c'è o non è del ruolo (= Standard)
static func nomi(ruolo: String, valore: Variant) -> Array:
	var m := modo(ruolo, valore)
	if m.is_empty():
		return []
	return [String(compito(ruolo, String(valore).get_slice("/", 0))[1]), String(MODI[m[0]])]


## forma delle caselle del compito (attacca = con la palla): pezzi; null se non c'è compito o non dà caselle (portiere)
static func forma(ruolo: String, istr: Variant, attacca: bool) -> Variant:
	if not istr is Dictionary:
		return null
	var m := modo(ruolo, (istr as Dictionary).get(CHIAVE))
	if m.is_empty() or (m[3 if attacca else 2] as Array).is_empty():
		return null
	return m[3 if attacca else 2]


## istruzioni che il compito mette quando si sceglie ({} se non c'è)
static func istruzioni(ruolo: String, valore: Variant) -> Dictionary:
	var m := modo(ruolo, valore)
	return (m[4] as Dictionary).duplicate() if not m.is_empty() else {}
