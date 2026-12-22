# Obiettivi (Luis 2026-12-02; logica in scripts/carriera/obiettivi.gd), casella nell'hub.
# - Oggi: i 3 obiettivi del giorno con barra d'avanzamento e crediti (verde = fatto, crediti già presi) e il bonus
#   se si fanno tutti e tre. Cambiano a mezzanotte.
# - Traguardi: una riga per scala con la prossima soglia, quanto manca, i crediti e le stelle (soglie già prese).
extends MenuSchermata

const Ob := preload("res://scripts/carriera/obiettivi.gd")
const CrescitaOb := preload("res://scripts/carriera/crescita_obiettivi.gd")


func prepara() -> void:
	titolo = "Obiettivi"


func costruisci() -> void:
	var s := stato()
	if s.is_empty():
		return
	Ob.controlla(carriera()) # pacchetti aperti: i traguardi che non vengono dalle partite
	_campione(s)
	var oggi := U.sezione("Oggi")
	oggi.set_meta("guida", "oggi")
	corpo.add_child(oggi)
	var gg := Ob.giornalieri(s)
	var fatti := 0
	for g: Dictionary in gg:
		corpo.add_child(_riga(str(g.testo), int(g.fatto), int(g.quanti), int(g.crediti), bool(g.completato), ""))
		fatti += 1 if g.completato else 0
	corpo.add_child(U.paragrafo(Lingua.t("Tutti e tre: +%s in più · %d/%d fatti · cambiano a mezzanotte. Contano le partite della carriera (campionato, Champions, amichevoli).") % [D.fmt_money(Ob.BONUS_TUTTI), fatti, gg.size()], 12.5, T.DIM, T.PESO_MEDIO))
	var trg := U.sezione("Traguardi")
	trg.set_meta("guida", "traguardi")
	corpo.add_child(trg)
	for t: Dictionary in Ob.traguardi(s):
		var finita := int(t.soglia) == 0
		var stelle := "★ %d/%d" % [int(t.fatti), int(t.quante)]
		if finita:
			corpo.add_child(_riga(str(t.testo), 1, 1, 0, true, stelle))
		else:
			corpo.add_child(_riga(str(t.testo), mini(int(t.totale), int(t.soglia)), int(t.soglia), int(t.crediti), false, stelle))


# obiettivi del campione (Luis 2026-12-22, crescita_obiettivi.gd): cresce solo con questi, una riga per scala del
# suo ruolo con la prossima soglia e le statistiche che salgono
func _campione(s: Dictionary) -> void:
	var ch: Variant = carriera().campione()
	if not ch is Dictionary:
		return
	var sez := U.sezione("Il tuo campione")
	sez.set_meta("guida", "campione")
	corpo.add_child(sez)
	corpo.add_child(U.paragrafo(Lingua.t("%s cresce solo con questi obiettivi del suo ruolo: ogni livello alza le statistiche scritte sotto, il prossimo chiede di più.") % str(ch.name), 12.5, T.DIM, T.PESO_MEDIO))
	for r: Dictionary in CrescitaOb.elenco(s, ch):
		var riga := _riga(str(r.testo), mini(int(r.totale), int(r.soglia)), int(r.soglia), 0, false, "★ %d" % int(r.livello), str(r.premio))
		corpo.add_child(riga)


# riga: testo, barra fatto/quanti, crediti a destra (o "fatto"), stelle della scala (traguardi)
func _riga(testo: String, fatto: int, quanti: int, crediti: int, completato: bool, stelle: String, premio_campione := "") -> Control:
	var carta := U.pannello("Carta")
	var v := U.vbox(6)
	carta.add_child(v)
	var su := U.hbox(8)
	var t := U.paragrafo(testo, 14, T.GOOD if completato else T.TXT, T.PESO_FORTE)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	su.add_child(t)
	if premio_campione == "":
		var premio := "fatto ✓" if completato else "+" + D.fmt_money(float(crediti))
		su.add_child(U.testo(premio, 13, T.GOOD if completato else T.GOLD, T.PESO_NERO))
	v.add_child(su)
	if premio_campione != "":
		v.add_child(U.paragrafo(premio_campione, 12, T.GOOD, T.PESO_FORTE))
	var giu := U.hbox(8)
	var b := U.barra(float(fatto) / maxf(1.0, float(quanti)), 6.0, T.GOOD if completato else T.GOLD)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	giu.add_child(b)
	giu.add_child(U.testo("%d/%d" % [fatto, quanti], 12, T.DIM, T.PESO_MEDIO))
	if stelle != "":
		giu.add_child(U.testo(stelle, 12, T.GOLD, T.PESO_FORTE))
	v.add_child(giu)
	return carta
