# Rallenty quando l'avversario mi salta col dribbling (Luis 2026-12-11, "quando l'avversario fa un dribbling deve
# esserci il rallenty ma la telecamera non deve cambiare. Serve per capire che sono stato dribblato e sarà comodo per
# il multiplayer"). Evento 'dribble' riuscito del motore con il portatore dell'altra squadra e il difensore della mia:
# il tempo va a TS per DURATA s di partita, poi torna normale (dolce, TEMPO_K del gioco). La telecamera non lo sa:
# resta quella di sempre. Conti puri: gira anche nei test senza schermo.
extends RefCounted

const TS := 0.3        # velocità del tempo durante il dribbling subito
const DURATA := 0.5    # s di partita (circa 1,7 s veri): il giochetto della CPU e il sorpasso

var resta := 0.0


## eventi del motore, `me` = la mia squadra
func evento(e: Dictionary, me: int) -> void:
	if String(e.get("type", "")) != "dribble" or not bool(e.get("ok", false)):
		return
	var p: Object = e.get("p")
	var o: Object = e.get("o")
	if p == null or o == null or int(p.team) == me or int(o.team) != me:
		return
	resta = DURATA + float(e.get("show", 0.0))


## dopo i passi del motore (sdt = tempo di partita passato)
func passo(sdt: float, in_gioco: bool) -> void:
	if not in_gioco:
		resta = 0.0
		return
	resta = maxf(0.0, resta - sdt)


## velocità del tempo voluta, −1 = nessuna
func velocita() -> float:
	return TS if resta > 0.0 else -1.0
