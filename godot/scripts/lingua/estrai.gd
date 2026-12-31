# Trova nei file .gd i testi da tradurre (Luis 2026-12-03, "fallo multilingua"): legge le stringhe vere (salta
# commenti, StringName &"..", NodePath ^"..", messaggi di debug) e tiene quelle che sembrano testo per chi gioca.
# La chiave della traduzione è il testo italiano così com'è nel codice (gettext: msgid). Usato da
# tools/estrai_testi.gd (scrive lingue/testi.pot) e da tests/test_lingue.gd (ogni testo tradotto in ogni lingua).
extends RefCounted

const POT := "res://lingue/testi.pot"
const CARTELLE := ["res://scripts/", "res://sim/"]
# file che non scrivono niente a schermo per chi gioca (prove, strumenti di sviluppo)
const SALTA_FILE := ["app_prove.gd", "prova_campo.gd", "estrai.gd", "lingua.gd", "cartelloni.gd", "maxischermo.gd", "bandiere.gd",
	"pubblico.gd", "disegno_svg.gd", "svg.gd", "icone.gd", "bandiera.gd", "registrazione.gd", "report_video.gd", "report_archivio.gd", "server_report.gd", "invio_report.gd",
	"diario_app.gd", "prova_shader.gd", "shader_livelli.gd", "arredo.gd", "rete_epic.gd"]
# liste di nomi inventati (persone, città, squadre): restano uguali in tutte le lingue
const SALTA_CONST := {"carriera.gd": ["NOMI", "COGNOMI", "PRE", "TOWN", "TOWN2", "KITS"], "champions.gd": ["CITTA", "PRE"]}
# file dove si traduce solo il contenuto di queste costanti
const SOLO_CONST := {"nomi_calciatori.gd": [], "nazioni.gd": ["NAZIONI"]}
# sigle di ruoli e gruppi: corte, a volte nelle chiavi dei dizionari, si traducono sempre
const SIGLE := ["P", "POR", "DIF", "CEN", "ATT", "TD", "TS", "DC", "CDC", "CC", "ED", "ES", "COC", "AD", "AS"]
# righe di debug: le stringhe lì non si traducono
const SALTA_RIGHE := ["print(", "_segna(", "printerr(", "push_error(", "push_warning(", "assert(", "get_cmdline", "begins_with(\"--",
	"trim_prefix(\"--", "has_method(", "get_node(", "find_child(", "load(\"", "preload(\"", "set_shader_parameter(",
	"set_instance_shader_parameter(", "add_theme_", "has_theme_", "get_theme_", "connect(\"", "emit_signal(",
	"is_action", "Input.", "OS.has_feature(", "theme_type_variation", "ProjectSettings."]


static func raccogli() -> Dictionary:
	var out := {}
	for k: String in SIGLE:
		out[k] = ["sigla"]
	for c: String in CARTELLE:
		_cartella(c, out)
	return out


static func _cartella(dir: String, out: Dictionary) -> void:
	for f in DirAccess.get_files_at(dir):
		if f.ends_with(".gd") and not SALTA_FILE.has(f):
			_file(dir + f, out)
	for d in DirAccess.get_directories_at(dir):
		_cartella(dir + d + "/", out)


static func _file(percorso: String, out: Dictionary) -> void:
	var testo := FileAccess.get_file_as_string(percorso).replace(char(13), "")
	var righe := testo.split("\n")
	var nome := percorso.get_file()
	var blocchi := _blocchi_const(righe)
	for r in stringhe(testo):
		var s: String = r[0]
		var riga: int = r[1]
		var linea := righe[riga - 1] if riga - 1 < righe.size() else ""
		if _riga_di_debug(linea) or not visibile(s):
			continue
		var blocco: String = blocchi.get(riga, "")
		if SALTA_CONST.get(nome, []).has(blocco) or (SOLO_CONST.has(nome) and not SOLO_CONST[nome].has(blocco)):
			continue
		if not out.has(s):
			out[s] = []
		out[s].append("%s:%d" % [nome, riga])


## riga -> nome della costante (const NOME := [ ... ] / { ... }) che la contiene
static func _blocchi_const(righe: PackedStringArray) -> Dictionary:
	var out := {}
	var nome := ""
	var livello := 0
	for i in righe.size():
		var r := righe[i]
		if nome == "" and r.begins_with("const ") and (r.contains("[") or r.contains("{")):
			nome = r.trim_prefix("const ").split(" ")[0].split(":")[0]
			livello = 0
		if nome != "":
			out[i + 1] = nome
			livello += r.count("[") + r.count("{") - r.count("]") - r.count("}")
			if livello <= 0:
				nome = ""
	return out


static func _riga_di_debug(linea: String) -> bool:
	for k: String in SALTA_RIGHE:
		if linea.contains(k):
			return true
	return false


## tutte le stringhe del sorgente: [[testo, riga], ...] (senza commenti, StringName e NodePath)
static func stringhe(src: String) -> Array:
	var out: Array = []
	var i := 0
	var n := src.length()
	var riga := 1
	while i < n:
		var c := src[i]
		if c == "\n":
			riga += 1
			i += 1
		elif c == "#":
			while i < n and src[i] != "\n":
				i += 1
		elif c == "\"" or c == "'":
			var prima := src[i - 1] if i > 0 else ""
			var salta := prima == "&" or prima == "^"
			var crudo := prima == "r"
			var tripla := i + 2 < n and src[i + 1] == c and src[i + 2] == c
			var chiusa := c + c + c if tripla else c
			var r0 := riga
			i += 3 if tripla else 1
			var buf := ""
			while i < n and not src.substr(i, chiusa.length()) == chiusa:
				var ch := src[i]
				if ch == "\n":
					riga += 1
					if not tripla:
						break
				if ch == "\\" and not crudo and i + 1 < n:
					buf += _escape(src[i + 1])
					i += 2
					continue
				buf += ch
				i += 1
			i += chiusa.length()
			if not salta:
				out.append([buf, r0])
		else:
			i += 1
	return out


static func _escape(c: String) -> String:
	match c:
		"n": return "\n"
		"t": return "\t"
		"\"": return "\""
		"'": return "'"
		"\\": return "\\"
	return "\\" + c


static var _re_ident: RegEx
static var _re_formato: RegEx
static var _re_misto: RegEx
static var _re_svg: RegEx
static var _re_bb: RegEx


## la stringa sembra un testo per chi gioca?
static func visibile(s: String) -> bool:
	if _re_ident == null:
		_re_ident = RegEx.create_from_string("^[a-z_][A-Za-z0-9_]*$|^#[0-9a-fA-F]{3,8}$|^[0-9a-f]{6}$|^[A-Z][a-z0-9]+[A-Z][A-Za-z0-9]*$|^[A-Z0-9_]*_[A-Z0-9_]*$")
		_re_formato = RegEx.create_from_string("%[-+0-9.]*[sdfxXc%]|\\{[^}]*\\}")
		_re_misto = RegEx.create_from_string("[A-Za-zÀ-ÿ]")
		_re_bb = RegEx.create_from_string("\\[/?[a-z]+(=[^\\]]*)?\\]")
		_re_svg = RegEx.create_from_string("^[MmLlHhVvCcSsQqAaZz0-9 .,-]*[0-9][MmLlHhVvCcSsQqAaZz0-9 .,-]*$|^[A-Za-z_]+([.][A-Za-z_]+)+$|^[a-z0-9]+(-[a-z0-9]+)+$")
	var t := s.strip_edges()
	if t.length() < 2 or _re_ident.search(t) != null:
		return false
	if _re_misto.search(_re_bb.sub(_re_formato.sub(t, "", true), "", true)) == null:
		return false
	for k: String in ["res://", "user://", "http", "::", ".gd", ".png", ".svg", ".tscn", ".tres", ".json", ".mp3", ".glb", ".ogg"]:
		if t.contains(k):
			return false
	if t.contains("=\"") or t.contains("/>") or t.contains("<svg") or _re_svg.search(t) != null:
		return false
	if t.begins_with("--") or (t.contains("/") and not t.contains(" ")) or (t.contains("_") and not t.contains(" ")):
		return false
	return true


## stringa in formato .po (tra virgolette, con gli escape)
static func po_stringa(s: String) -> String:
	return "\"" + s.replace("\\", "\\\\").replace("\"", "\\\"").replace("\n", "\\n").replace("\t", "\\t") + "\""
