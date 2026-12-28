# Prepara le mesh dei giocatori che costano troppo da costruire in partita e le salva pronte (Luis 2026-12-28):
# i 20 pezzi di stoffa delle divise 3D (scripts/partita/vestiti.gd) in assets/models/divise e le ciocche dei capelli (ciocche.gd) in
# assets/models/ciocche. Da rilanciare quando cambiano vestiti.gd, ciocche.gd, capelli.gd o proporzioni.gd:
#   $G --headless --path godot -s res://tools/cuoci_figure.gd [-- --solo=divise|ciocche]
extends SceneTree

const Figura := preload("res://scripts/partita/figura.gd")
const Giocatore := preload("res://scripts/giocatore.gd")
const Vestiti := preload("res://scripts/partita/vestiti.gd")
const Capelli := preload("res://scripts/partita/capelli.gd")
const Ciocche := preload("res://scripts/partita/ciocche.gd")
const Asp := preload("res://scripts/carriera/aspetto.gd")


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	Vestiti.forza(false)
	var f := Figura.new()
	f.prepara({"maglia": Color.RED, "calzoncini": Color.WHITE, "calzettoni": Color.RED, "bordino": Color.WHITE}, Asp.parametri_figura({"hair": 0}), 0.0, null)
	var peso := 0
	if not args.has("--solo=ciocche"):
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(Vestiti.CARTELLA))
		for k in Vestiti.PEZZI:
			peso += _salva(Vestiti.cuci(Giocatore._mesh_divisa, k), Vestiti.percorso(k))
	if not args.has("--solo=divise"):
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(Ciocche.percorso(0).get_base_dir()))
		for t in Capelli.N_TAGLI:
			if Ciocche.ha(t):
				peso += _salva(Capelli.costruisci_ciocche(t), Ciocche.percorso(t))
	for k in [0, 13, 23, 30]:   # tempo per vestire una figura coi pezzi pronti
		var t0 := Time.get_ticks_usec()
		var m := Vestiti.costruisci(Giocatore._mesh_divisa, k)
		print("divisa %d: %d vertici, %d triangoli, %.0f ms" % [k, m.surface_get_array_len(0), m.surface_get_array_index_len(0) / 3, (Time.get_ticks_usec() - t0) / 1000.0])
	print("figure pronte: %.1f MB in tutto" % (peso / 1048576.0))
	f.free()
	quit()


func _salva(m: ArrayMesh, dove: String) -> int:
	var e := ResourceSaver.save(m, dove, ResourceSaver.FLAG_COMPRESS)
	if e != OK:
		push_error("%s: %s" % [dove, error_string(e)])
		return 0
	return FileAccess.open(dove, FileAccess.READ).get_length()
