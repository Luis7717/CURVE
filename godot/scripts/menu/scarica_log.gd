# Pulsante "Scarica il log" in fondo alle Impostazioni (Luis 2026-12-17). Android e PC: finestra di sistema per scegliere
# dove salvare il file (su Android risponde un indirizzo content://, che FileAccess apre). iPhone: Godot non ha quella
# finestra, quindi il log diventa un report (va al PC da solo o con Report salvati) e si copia negli appunti.
# Se il file non si salva, il log si copia negli appunti: si incolla in un messaggio.
class_name ScaricaLog
extends RefCounted

const Reg := preload("res://scripts/partita/registrazione.gd")
const APPUNTI_MAX := 100000   # lettere: con molte di più Android rifiuta la copia


## avvisa(testo) mostra il risultato a schermo
static func avvia(diario: DiarioApp, avvisa: Callable) -> void:
	var testo := diario.testo()
	var data := Time.get_datetime_string_from_system().replace("-", "").replace(":", "").replace("T", "_")
	if not DisplayServer.has_feature(DisplayServer.FEATURE_NATIVE_DIALOG_FILE):
		DirAccess.make_dir_recursive_absolute(Reg.CARTELLA)
		var ok := salva(Reg.CARTELLA.path_join("report_%s.txt" % data), testo)
		copia(testo)
		avvisa.call("Log copiato e messo nei Report salvati" if ok else "Log copiato: incollalo in un messaggio")
		return
	var fatto := func(scelto: bool, percorsi: PackedStringArray, _filtro: int) -> void:
		if scelto and not percorsi.is_empty():
			_concludi.call_deferred(percorsi[0], testo, avvisa)
	var err := DisplayServer.file_dialog_show("CURVE", OS.get_system_dir(OS.SYSTEM_DIR_DOWNLOADS), "CURVE_log_%s.txt" % data, false,
		DisplayServer.FILE_DIALOG_MODE_SAVE_FILE, PackedStringArray(["*.txt;Log;text/plain"]), fatto)
	if err != OK:
		copia(testo)
		avvisa.call("Log copiato: incollalo in un messaggio")


static func _concludi(percorso: String, testo: String, avvisa: Callable) -> void:
	var ok := salva(percorso, testo)
	if not ok:
		copia(testo)
	if avvisa.is_valid():
		avvisa.call("Log salvato" if ok else "Log copiato: incollalo in un messaggio")


static func salva(percorso: String, testo: String) -> bool:
	var f := FileAccess.open(percorso, FileAccess.WRITE)
	if f == null:
		return false
	var ok := f.store_string(testo)
	f.close()
	return ok


static func copia(testo: String) -> void:
	DisplayServer.clipboard_set(testo.left(APPUNTI_MAX))
