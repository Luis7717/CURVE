# Quanto costa l'arredo dello stadio (scripts/stadio/arredo.gd) e foto da vicino. Finestra vera, non --headless:
#   $G --path godot -s res://tools/misura_stadio.gd -- [--cartella=DIR]
# Per ogni inquadratura: chiamate di disegno, triangoli e ms della scheda video con e senza arredo.
extends SceneTree

const VISTE := {
	"porta": [Vector3(4, 9, -22), Vector3(0, 1, -60)],
	"campo": [Vector3(0, 26, 38), Vector3(0, 0, -10)],
	"panchine": [Vector3(-24, 3.2, -4), Vector3(-39, 1.0, -13)],
	"fotografi": [Vector3(12, 2.6, -47), Vector3(16, 1.0, -58)],
	"steward": [Vector3(26, 3.0, 6), Vector3(40, 2.0, -2)],
	"angolo": [Vector3(14, 24, -12), Vector3(46, 2, -92)],
}

func _initialize() -> void:
	_vai()

func _vai() -> void:
	var dir := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--cartella="):
			dir = a.trim_prefix("--cartella=")
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	var sc: Node = (load("res://scenes/prova_campo.tscn") as PackedScene).instantiate()
	root.add_child(sc)
	await process_frame
	var cam := Camera3D.new()
	cam.fov = 60.0
	root.add_child(cam)
	cam.make_current()
	var t0 := Time.get_ticks_usec()
	var st: Node3D = load("res://scripts/stadio.gd").new()
	st._ready()
	var t1 := Time.get_ticks_usec()
	var ar: Node3D = load("res://scripts/stadio/arredo.gd").new()
	ar.costruisci({"dx": 8.0, "dy": 18.0, "fonda": 24.0, "h": 19.0, "muretto": 1.6}, st._tribune, st.arredo.materiale_cemento())
	print("costruzione: stadio intero %.0f ms, solo arredo %.0f ms" % [(t1 - t0) / 1000.0, (Time.get_ticks_usec() - t1) / 1000.0])
	ar.free()
	st.free()
	var vp := root.get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(vp, true)
	# riscaldamento: nei primi secondi la scheda video è lenta e falsa la prima vista
	cam.look_at_from_position(VISTE["porta"][0], VISTE["porta"][1])
	for i in 1500:
		await process_frame
	for nome: String in VISTE:
		cam.look_at_from_position(VISTE[nome][0], VISTE[nome][1])
		cam.make_current()
		var riga := nome
		for con: bool in [true, false]:
			sc.get_node("Stadio").arredo.visible = con
			for i in 20:
				await process_frame
			if con and dir != "":
				root.get_texture().get_image().save_png("%s/vicino_%s.png" % [dir, nome])
			var ms := 0.0
			for i in 200:
				await process_frame
				ms += RenderingServer.viewport_get_measured_render_time_gpu(vp)
			riga += " | %s: %d chiamate, %d triangoli, %.3f ms" % ["con" if con else "senza",
				RenderingServer.viewport_get_render_info(vp, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME),
				RenderingServer.viewport_get_render_info(vp, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME), ms / 200.0]
		print(riga)
	quit()
