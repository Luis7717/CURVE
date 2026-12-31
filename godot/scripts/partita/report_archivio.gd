# Report salvati sul telefono (Luis 2026-12-14: "un tasto nel gioco per esportare tutti i report... nella stessa
# schermata posso cancellarli o esportarli... anche singoli... te li do solo una volta, poi li cancello"): la cartella
# dei report (registrazione.gd CARTELLA, user://report) letta a gruppi. Un report = i file con lo stesso nome
# report_AAAAMMGG_HHMMSS[_N] e le estensioni .partita, .txt, .avi, .png. Qui solo file: la schermata è
# scripts/menu/report_salvati.gd, l'esportazione via Wi-Fi scripts/rete/server_report.gd.
class_name ReportArchivio
extends RefCounted

const ESTENSIONI := ["partita", "txt", "avi", "png"]
const PROBLEMA_DA := "IL PROBLEMA (scritto da chi gioca):"   # .txt dalla 0.1.26
const MOTIVO_DA := "Motivo:"                                 # .txt della 0.1.25


## i report della cartella, dal più nuovo: [{nome, file: [nomi], byte, quando, problema, titolo, risultato, versione}]
static func elenco(cartella: String) -> Array:
	var gruppi := {}
	if not DirAccess.dir_exists_absolute(cartella):
		return []   # nessun report ancora (sennò un errore nel log a ogni avvio)
	for f: String in DirAccess.get_files_at(cartella):
		var est := f.get_extension()
		if not f.begins_with("report_") or not ESTENSIONI.has(est):
			continue
		var nome := f.get_basename()
		if not gruppi.has(nome):
			gruppi[nome] = {"nome": nome, "file": [], "byte": 0}
		gruppi[nome].file.append(f)
		var fa := FileAccess.open(cartella.path_join(f), FileAccess.READ)
		if fa != null:
			gruppi[nome].byte += fa.get_length()
			fa.close()
	var out: Array = []
	for nome: String in gruppi:
		var g: Dictionary = gruppi[nome]
		g.file.sort()
		g.quando = _quando(nome)
		g.merge(_leggi_txt(cartella.path_join(nome + ".txt")))
		out.append(g)
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return String(a.nome) > String(b.nome))
	return out


## cancella i file di un report: quanti ne ha cancellati
static func elimina(cartella: String, nome: String) -> int:
	var n := 0
	for est: String in ESTENSIONI:
		var p := cartella.path_join(nome + "." + est)
		if FileAccess.file_exists(p) and DirAccess.remove_absolute(p) == OK:
			n += 1
	return n


## cancella tutti i report: quanti report
static func elimina_tutti(cartella: String) -> int:
	var n := 0
	for r: Dictionary in elenco(cartella):
		if elimina(cartella, r.nome) > 0:
			n += 1
	return n


## zip con tutti i report (o solo `nomi`), senza ricomprimere (video e .partita sono già compressi): ok o no
static func zip(cartella: String, percorso: String, nomi: Array = []) -> bool:
	var z := ZIPPacker.new()
	if z.open(percorso) != OK:
		return false
	z.compression_level = ZIPPacker.COMPRESSION_NONE
	for r: Dictionary in elenco(cartella):
		if not nomi.is_empty() and not nomi.has(r.nome):
			continue
		for f: String in r.file:
			z.start_file(String(r.nome).path_join(f))
			z.write_file(FileAccess.get_file_as_bytes(cartella.path_join(f)))
			z.close_file()
	z.close()
	return true


## "13/12 22:45" dal nome report_20261213_224540
static func _quando(nome: String) -> String:
	var p := nome.trim_prefix("report_")
	if p.length() < 13:
		return p
	return "%s/%s %s:%s" % [p.substr(6, 2), p.substr(4, 2), p.substr(9, 2), p.substr(11, 2)]


## dal .txt: il problema scritto, titolo e risultato della partita
static func _leggi_txt(percorso: String) -> Dictionary:
	var out := {"problema": "", "titolo": "", "risultato": "", "versione": ""}
	if not FileAccess.file_exists(percorso):
		return out
	var dentro := false
	var problema := PackedStringArray()
	for r: String in FileAccess.get_file_as_string(percorso).split("\n"):
		if out.versione == "" and r.begins_with("CURVE "):   # prima riga: "CURVE 0.1.26 · data · telefono"
			out.versione = r.get_slice(" ", 1)
			continue
		if r.begins_with("{") and out.titolo == "":
			var info: Variant = JSON.parse_string(r)
			if info is Dictionary:
				out.titolo = str(info.get("titolo", ""))
				out.risultato = str(info.get("risultato", ""))
			dentro = false
			continue
		if r == PROBLEMA_DA or r == MOTIVO_DA:
			dentro = true
			continue
		if dentro:
			if r.strip_edges() == "":
				dentro = false
			else:
				problema.append(r)
	out.problema = " ".join(problema).strip_edges()
	return out
