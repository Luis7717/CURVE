# Tiri acrobatici (Luis 2026-12-11, "i tiri al volo, rovesciata e mezza rovesciata, in base a posizione della palla
# rispetto al giocatore e una statistica"; solo con "rifiniture", spenta = motore identico, confronti col JS intatti).
# Il colpo al volo verso la porta c'era già (motion.gd airPlay/airHit, "volley", pallone tra VOLLEY_LO e HEAD_LO):
# ora, secondo dove sta la porta rispetto a dove arriva il pallone, il colpo diventa
#   - "rovesciata": porta alle spalle (angolo tra porta e arrivo del pallone oltre ~110°), pallone tra ROV_LO e ROV_HI
#     (anche all'altezza della testa: di testa, girato di spalle, verso la porta non si colpisce);
#   - "mezza" (mezza rovesciata / sforbiciata): porta di lato (oltre ~70°), pallone tra MEZZA_LO e MEZZA_HI;
#   - "" = colpo di sempre (al volo o di testa).
# Statistica: `acroSkill` = Al volo e in girata (`vol`) ACRO_VOL + Agilità (`agi`) ACRO_AGI: chi sta sotto ACRO_MIN non
# ci prova (colpisce di testa o al volo come prima); per gli altri decide la precisione (errore più grande del colpo al
# volo normale, ACRO_SIG*) e un po' la potenza. Dopo il colpo il giocatore cade a terra (stato "down",
# ACRO_A_TERRA): resta fuori dall'azione per un attimo. Niente numeri casuali in più: la sequenza del seme resta uguale.
# `acroPrevisto` è la stessa scelta fatta in anticipo sul volo del pallone (senza numeri casuali, non cambia niente):
# la grafica la usa per far partire il salto prima del contatto.
extends "contatti.gd"

const ACRO_VOL := 0.6        # bravura acrobatica = vol × 0,6 + agi × 0,4
const ACRO_AGI := 0.4
const ACRO_MIN := 55.0       # sotto: niente acrobazie (colpo di testa o al volo di sempre)
const ACRO_SCHIENA_COS := -0.34 # coseno dell'angolo porta / arrivo del pallone sotto il quale la porta è alle spalle (~110°)
const ACRO_LATO_COS := 0.34     # ... e sotto il quale è di lato (~70°)
const ROV_LO := 1.0          # rovesciata: pallone tra queste altezze (m)
const ROV_HI := 2.1       # (era 2,6 come il colpo di testa più alto; Luis 2026-12-15, report "quella schifezza era
                          # una rovesciata? Non ha colpito la palla col piede": la CPU la faceva col pallone a 2,5 m e
                          # il piede della posa arriva a ~1,4 m, alzato al più di ALZA_MAX in mosse/acrobazia.gd)
const MEZZA_LO := 1.0      # mezza rovesciata: pallone tra queste altezze (m; più basso, all'altezza del ginocchio, è un colpo al volo normale)
const MEZZA_HI := 1.8
# errore del tiro (gradi, sigma): base + (100 − bravura) × k (al volo normale 3 + (100 − vol) × 0,08)
const ACRO_SIG0 := {"mezza": 4.0, "rovesciata": 5.0}
const ACRO_SIG_K := {"mezza": 0.11, "rovesciata": 0.14}
const ACRO_V_MENO := {"mezza": 1.0, "rovesciata": 2.0} # m/s in meno del colpo al volo (VOLLEY_V0 + bravura × 0,12)
const ACRO_A_TERRA := {"mezza": 0.55, "rovesciata": 0.95} # s a terra dopo il colpo
const ACRO_PREVISTO_T := 0.4  # acroPrevisto guarda il volo fin qui avanti (s)
const ACRO_PREVISTO_R := 1.1  # ... e lo conta in arrivo se passa così vicino al giocatore (m)


## bravura acrobatica di p (sotto-statistiche; senza `sub` = tir/dri)
static func acroSkill(p: R.Player) -> float:
	return p.st.sv("vol") * ACRO_VOL + p.st.sv("agi") * ACRO_AGI


## tipo di colpo acrobatico di p sul pallone ad altezza h che arriva con velocità (vx, vy): "rovesciata", "mezza" o ""
func acroTipo(p: R.Player, h: float, vx: float, vy: float) -> String:
	if not rifiniture or p.pos == "P":
		return ""
	var v: float = C.hyp(vx, vy)
	if v < 1.0 or acroSkill(p) < ACRO_MIN:
		return ""
	var gy: float = (-1.0 if p.team else 1.0) * HL
	if C.hyp(p.x, p.y - gy) >= AIR_SHOT_RANGE_ACRO:
		return "" # solo vicino alla porta avversaria (come il colpo verso la porta di airPlay)
	var gd: float = C.orf(C.hyp(-p.x, gy - p.y), 1.0)
	# porta vista dal giocatore · da dove arriva il pallone (opposto alla sua velocità)
	var c: float = (-p.x / gd) * (-vx / v) + ((gy - p.y) / gd) * (-vy / v)
	if c < ACRO_SCHIENA_COS and h >= ROV_LO and h <= ROV_HI:
		return "rovesciata"
	if c < ACRO_LATO_COS and h >= MEZZA_LO and h <= MEZZA_HI:
		return "mezza"
	return ""


## colpo alto verso la porta di p sul pallone di adesso: "header" o "volley" (anche acrobatico)
func colpoAlto(p: R.Player) -> String:
	var b := ball
	if b.h >= HEAD_LO_ACRO and acroTipo(p, b.h, b.vx, b.vy) == "":
		return "header"
	return "volley"


## dopo il colpo acrobatico: a terra per un attimo (la grafica fa la caduta) e girato verso dove arrivava il pallone
func acroDopo(p: R.Player, tipo: String, vx0: float, vy0: float) -> void:
	var v: float = C.orf(C.hyp(vx0, vy0), 1.0)
	p.fx = -vx0 / v
	p.fy = -vy0 / v
	p.acro = tipo
	p.acroT = 0.0
	p.acroH = ball.h # solo grafica: la posa porta il piede a quest'altezza
	p.acroH = ball.h # solo grafica: la posa porta il piede a quest'altezza
	p.state = "down"
	p.t = float(ACRO_A_TERRA[tipo])
	p.vx = 0.0
	p.vy = 0.0


## errore (gradi) e velocità del colpo acrobatico: [sig, v] (press = ×1,3 con un avversario addosso)
func acroTiro(p: R.Player, tipo: String, press: float) -> Array:
	var s: float = acroSkill(p)
	var sig: float = (float(ACRO_SIG0[tipo]) + (100.0 - s) * float(ACRO_SIG_K[tipo])) * press
	var v: float = VOLLEY_V0_ACRO - float(ACRO_V_MENO[tipo]) + s * 0.12
	return [sig, v]


## Previsione per la grafica (nessun effetto sul motore): se il pallone in volo, lancio di un compagno, arriva entro
## ACRO_PREVISTO_T s vicino a p per un colpo acrobatico verso la porta: {tipo, t (s al contatto)}; altrimenti {}.
func acroPrevisto(p: R.Player) -> Dictionary:
	var b := ball
	var k := b.kick
	if not rifiniture or phase != "play" or b.owner != null or k == null or k.team != p.team or k.kicker == p or k.type != "loft" or b.shot != null:
		return {}
	if p.state != "play" or p.pos == "P":
		return {}
	var dir: float = -1.0 if p.team else 1.0
	if C.hyp(p.x, p.y - dir * HL) >= AIR_SHOT_RANGE_ACRO:
		return {}
	var n := 8
	for i in range(n + 1):
		var t: float = ACRO_PREVISTO_T * float(i) / float(n)
		var x: float = b.x + b.vx * t
		var y: float = b.y + b.vy * t
		var h: float = b.h + b.vh * t - 0.5 * G * t * t
		if C.hyp(x - p.x, y - p.y) < ACRO_PREVISTO_R:
			var tipo := acroTipo(p, h, b.vx, b.vy)
			return {"tipo": tipo, "t": t, "h": h} if tipo != "" else {}
	return {}


# costanti di motion.gd usate qui (motion.gd estende questo file: lì restano i valori veri, qui solo una copia uguale,
# controllata da tests/test_acrobazie.gd)
const HEAD_LO_ACRO := 1.3
const VOLLEY_V0_ACRO := 18.0
const AIR_SHOT_RANGE_ACRO := 17.0
