# Posa calcolata dei tiri acrobatici (sim/acrobazie.gd; Luis 2026-12-11): rovesciata e mezza rovesciata.
# t = secondi dal contatto col pallone (negativo = prima: lo stacco parte quando il motore prevede il colpo,
# SimMatch.acroPrevisto, al più STACCO s prima). lato = +1 / −1: verso dove si inclina la mezza rovesciata.
# Fasi: stacco (il corpo sale e si piega all'indietro, la gamba che non calcia va su per prima), colpo (le gambe si
# scambiano a forbice: quella che calcia passa sopra il pallone), caduta (il corpo scende e appoggia schiena e
# braccia a terra), poi resta a terra come chi è caduto (figura.gd R_A_TERRA) finché il motore lo rialza.
# Ritorna {bx, bz, py, pz (m, misure vere: figura le divide per Coord.SCALE), rot: [[osso, asse, angolo], ...]}
# con gli assi di figura.gd (0 = X, 2 = Z) e i segni delle sue pose (bx negativo = indietro, coscia AX_X negativa =
# gamba in avanti). Conti puri.
extends RefCounted

const STACCO := 0.35         # s prima del contatto in cui parte il salto
const FORBICE := 0.12        # s intorno al contatto in cui le gambe si scambiano
const CADUTA := 0.45         # s dopo il contatto per arrivare a terra
# altezza (m) del piede che calcia al contatto con la posa di base (misurata con la figura, tests/test_acrobazie.gd)
# e di quanto al massimo si alza o abbassa il corpo per portarlo al pallone (sim/acrobazie.gd ROV_HI)
const PIEDE_H := {"rovesciata": 1.37, "mezza": 0.88}
const ALZA_RESA := 0.64      # il piede sale di tanto per ogni unità di py in più (scala della figura, misurato)
const ALZA_MAX := 1.45       # py in più al massimo (piede ~0,93 m più su: rovesciata fino a ~2,3 m, mezza ~1,8 m)
# rovesciata: al contatto quasi orizzontale all'indietro, alto; a terra sulla schiena come R_A_TERRA
const ROV := {"bx": -1.75, "py": 1.35, "pz": 1.2, "bx_terra": -1.42, "py_terra": 0.26, "pz_terra": -0.4,
	"calcia_su": -2.3, "altra_su": -1.7}
# mezza rovesciata: inclinata di lato, meno alta
const MEZZA := {"bx": -0.55, "bz": 1.15, "py": 0.75, "pz": 0.4, "bx_terra": -0.5, "bz_terra": 1.4, "py_terra": 0.22, "pz_terra": -0.1,
	"calcia_su": -1.9, "altra_su": -1.3}


## h = altezza del pallone al colpo (m; -1 = non nota): il corpo sale o scende perché il piede che calcia ci arrivi
## (Luis 2026-12-15, report "quella schifezza era una rovesciata? Non ha colpito la palla col piede": la posa era
## sempre la stessa, piede a ~1,4 m qualunque fosse il pallone)
static func posa(tipo: String, t: float, lato: float, h: float = -1.0) -> Dictionary:
	var d: Dictionary = ROV if tipo == "rovesciata" else MEZZA
	var su := smoothstep(-STACCO, 0.0, t)          # 0 → 1 fino al contatto
	var giu := smoothstep(0.0, CADUTA, t)          # 0 → 1 dopo il contatto
	var forbice := smoothstep(-FORBICE, FORBICE * 0.5, t)
	var bx := lerpf(lerpf(0.0, float(d.bx), su), float(d.bx_terra), giu)
	var bz := lerpf(lerpf(0.0, float(d.get("bz", 0.0)), su), float(d.get("bz_terra", 0.0)), giu) * lato
	var py := lerpf(lerpf(0.0, float(d.py), su), float(d.py_terra), giu)
	if h >= 0.0:
		py += alza(tipo, h) * su * (1.0 - giu)
	# (il corpo gira intorno ai piedi: avanti di pz così che i fianchi restino sotto il pallone)
	var pz := lerpf(lerpf(0.0, float(d.get("pz", 0.0)), su), float(d.pz_terra), giu)
	# gambe a forbice: prima sale quella che non calcia (sinistra), poi al contatto la destra passa sopra
	var calcia: float = lerpf(lerpf(0.0, -0.9, su), float(d.calcia_su), forbice)
	var altra: float = lerpf(lerpf(0.0, float(d.altra_su), su), -0.25, forbice)
	calcia = lerpf(calcia, -0.45, giu)
	altra = lerpf(altra, -0.25, giu)
	# ginocchio della gamba che calcia: piegato in carica, dritto al colpo
	var ginocchio := lerpf(lerpf(0.2, 0.9, su), 0.1, forbice)
	ginocchio = lerpf(ginocchio, 0.25, giu)
	# braccia larghe per l'equilibrio, poi giù verso terra ad attutire
	var braccia := lerpf(lerpf(0.3, 1.3, su), 0.7, giu)
	var rot: Array = [
		["thigh_r", 0, calcia], ["calf_r", 0, ginocchio],
		["thigh_l", 0, altra], ["calf_l", 0, lerpf(0.3, 0.5, giu)],
		["upperarm_l", 2, braccia], ["upperarm_r", 2, -braccia],
		["lowerarm_l", 2, 0.3 * su], ["lowerarm_r", 2, -0.3 * su],
		["spine_02", 0, -0.25 * su * (1.0 - giu)],    # schiena che si inarca nel salto
	]
	return {"bx": bx, "bz": bz, "py": py, "pz": pz, "rot": rot}


## di quanto alzare (o abbassare) il corpo al contatto perché il piede che calcia sia all'altezza h del pallone
static func alza(tipo: String, h: float) -> float:
	return clampf((h - float(PIEDE_H[tipo])) / ALZA_RESA, -ALZA_MAX, ALZA_MAX)
