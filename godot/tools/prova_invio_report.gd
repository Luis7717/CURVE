# Prova dell'invio automatico dei report (invio_report.gd) col ricevitore vero acceso sul PC:
#   node tools/ricevi_report.mjs CARTELLA   (in un'altra finestra)
#   $G --headless --path godot -s res://tools/prova_invio_report.gd -- --da=CARTELLA_CON_REPORT [--modo=udp|giro]
# Copia i report in user://prove_invio, li manda e scrive cosa è arrivato; una seconda volta non manda niente.
extends SceneTree


func _init() -> void:
	await process_frame
	var arg := {}
	for a: String in OS.get_cmdline_user_args():
		var p := a.trim_prefix("--").split("=", true, 1)
		arg[p[0]] = p[1] if p.size() > 1 else "1"
	var dir := "user://prove_invio"
	DirAccess.make_dir_recursive_absolute(dir)
	for f: String in DirAccess.get_files_at(dir):
		DirAccess.remove_absolute(dir.path_join(f))
	for f: String in DirAccess.get_files_at(str(arg.get("da", ""))):
		DirAccess.copy_absolute(str(arg.da).path_join(f), dir.path_join(f))
	await process_frame
	var inv := InvioReport.di(self)
	inv.forza = true
	inv.cartella = dir
	inv.inviati_file = "user://prove_invio_inviati.json"
	inv.pc_file = "user://prove_invio_pc.txt"
	for f: String in [inv.inviati_file, inv.pc_file]:
		DirAccess.remove_absolute(f)
	if str(arg.get("modo", "udp")) == "giro":
		inv.indirizzi_prova = ["127.0.0.2", "127.0.0.1"]
		inv.senza_udp = true
	print("da mandare: ", inv.da_inviare().size(), " file")
	var t0 := Time.get_ticks_msec()
	inv.invia()
	var r: Array = await inv.finito
	print("mandati %d file a %s in %.1f s, esito %s" % [r[0], r[1], (Time.get_ticks_msec() - t0) / 1000.0, inv.ultimo_esito])
	print("restano: ", inv.da_inviare().size())
	inv.invia()
	r = await inv.finito
	print("seconda volta: mandati %d" % r[0])
	quit()
