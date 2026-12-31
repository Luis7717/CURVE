# Ritratti 3D dei giocatori nei menu (Luis 2026-12-02: "riesci a mettere un'immagine a 45 gradi del modello in game al
# posto delle facce semplici?"). Il modello della partita (Figura, come nell'anteprima dell'editor) fermo in posa,
# girato di 45°, inquadrato testa e spalle con la maglia della squadra, fotografato UNA volta in una SubViewport fuori
# schermo (sfondo trasparente, nelle carte tonde la ritaglia faccia.gd) e tenuto come texture (in memoria e su disco, user://ritratti/). Una foto ogni pochi fotogrammi, in coda.
# Chi disegna (MenuFaccia, MenuCartaGiocatore) chiede texture(albero, look, maglia, colletto): se non c'è ancora la
# mette in coda e ritorna null (intanto resta la faccina disegnata); quando è pronta arriva il segnale pronto(chiave).
# Senza grafica vera (headless: test e controlli) è spento e restano le faccine di sempre.
extends Node

signal pronto(chiave: String)

const Figura := preload("res://scripts/partita/figura.gd")
const Livelli := preload("res://scripts/partita/shader_livelli.gd")
const TV := preload("res://scripts/partita/texture_vista.gd")
const Coord := preload("res://scripts/coord.gd")
const Asp := preload("res://scripts/carriera/aspetto.gd")
const Anteprima := preload("res://scripts/menu/anteprima_giocatore.gd")

const NOME_NODO := "Ritratti"
const LATO := 192                 # pixel della foto (quadrata)
const ANGOLO := 45.0              # gradi di rotazione del giocatore verso la telecamera
const CAM := {"y": 2.0, "z": 1.75, "look": 1.95}    # metri: testa e spalle
const FOV := 30.0
const DIR := "user://ritratti/"
const VERSIONE := 11               # cambia se cambia l'inquadratura, il viso o i capelli (5: capelli sfumati 2026-12-03): le foto vecchie su disco non valgono più
const MAX_MEMORIA := 300

var _vp: SubViewport
var _cam: Camera3D
var _fig: Node3D
var _mesh: MeshInstance3D
var _cache := {}                  # chiave → ImageTexture
var _coda: Array = []             # [chiave, kit, aspetto]
var _in_coda := {}
var _attesa := 0                  # fotogrammi da aspettare prima di leggere la foto
var _corrente := ""
var _fermo := Anteprima.Fermo.new()
var _ctx := {"t": 0.0, "phase": "menu", "flip": 1.0, "yaw": 0.0, "ball": null, "trick": null}


static func attivi() -> bool:
	return DisplayServer.get_name() != "headless"


static func di(albero: SceneTree) -> Node:
	if albero == null:
		return null
	var n := albero.root.get_node_or_null(NOME_NODO)
	if n == null:
		n = (load("res://scripts/menu/ritratti.gd") as GDScript).new()
		n.name = NOME_NODO
		albero.root.add_child(n)
	return n


## texture pronta per questo giocatore, o null (allora la chiede: arriverà col segnale pronto)
static func texture(albero: SceneTree, look: Dictionary, maglia: String, colletto: String) -> Texture2D:
	if not attivi() or albero == null:
		return null
	return di(albero).chiedi(look, maglia, colletto)


static func chiave_di(look: Dictionary, maglia: String, colletto: String, stile: Dictionary) -> String:
	var l := Asp.normalizeLook(look)
	var parti: Array = [str(VERSIONE), maglia, colletto]
	if int(Livelli.livelli.divisa) > 0:   # versione leggera: le foto fatte prima su quel telefono erano vuote
		parti.append(str(int(Livelli.livelli.divisa)))
	for k: String in l.keys():
		parti.append("%s%s" % [k, str(l[k])])
	for k: String in stile.keys():
		parti.append("%s%s" % [k, str(stile[k])])
	return "%08x" % (hash("|".join(PackedStringArray(parti))) & 0xffffffff)


func chiedi(look: Dictionary, maglia: String, colletto: String) -> Texture2D:
	var stile := _stile_squadra()
	var k := chiave_di(look, maglia, colletto, stile)
	if _cache.has(k):
		return _cache[k]
	var dal_disco := _leggi(k)
	if dal_disco != null:
		_metti_cache(k, dal_disco)
		return dal_disco
	if not _in_coda.has(k):
		_in_coda[k] = true
		var kit := {"maglia": Color(maglia), "calzoncini": Color(colletto), "calzettoni": Color(maglia),
			"bordino": Color(colletto), "stile": Asp.stile_figura(stile), "numero": Vector4(0, 0, 0, int(stile.get("fit", 0)))}
		_coda.append([k, kit, Asp.parametri_figura(look, stile)])
	return null


## stile della divisa della mia squadra (maniche, colletto, righe); senza carriera quello predefinito
func _stile_squadra() -> Dictionary:
	var app := get_node_or_null("/root/App")
	var c: Variant = app.get("carriera") if app != null else null
	if c is Object and c.get("s") is Dictionary:
		return c.kitStyle()
	return Asp.normalizeKitStyle(null)


func _metti_cache(k: String, t: Texture2D) -> void:
	if _cache.size() >= MAX_MEMORIA:
		_cache.erase(_cache.keys()[0])
	_cache[k] = t


func _leggi(k: String) -> Texture2D:
	var p := DIR + k + ".png"
	if not FileAccess.file_exists(p):
		return null
	var img := Image.load_from_file(p)
	if img == null or img.is_empty():
		return null
	return ImageTexture.create_from_image(img)


func _prepara_scena() -> void:
	_vp = SubViewport.new()
	_vp.own_world_3d = true
	_vp.transparent_bg = true
	_vp.msaa_3d = Viewport.MSAA_4X
	_vp.size = Vector2i(LATO, LATO)
	_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(_vp)
	var env := Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#9fb2d6")
	env.ambient_light_energy = 0.6
	var we := WorldEnvironment.new()
	we.environment = env
	_vp.add_child(we)
	var sole := DirectionalLight3D.new()
	sole.light_energy = 1.5
	sole.position = Vector3(2, 4, 3)
	_vp.add_child(sole)
	sole.look_at(Vector3.ZERO)
	var dietro := DirectionalLight3D.new()
	dietro.light_color = Color("#9ec5ff")
	dietro.light_energy = 0.8
	dietro.position = Vector3(-3, 2, -3)
	_vp.add_child(dietro)
	dietro.look_at(Vector3.ZERO)
	_cam = Camera3D.new()
	_cam.fov = FOV
	_cam.near = 0.05
	_cam.far = 20.0
	_vp.add_child(_cam)
	_cam.position = Vector3(0, CAM.y, CAM.z)
	_cam.look_at(Vector3(0, CAM.look, 0))


func _process(_dt: float) -> void:
	if _corrente != "":
		_attesa -= 1
		if _attesa <= 0:
			_raccogli()
		return
	if _coda.is_empty():
		return
	if _vp == null:
		_prepara_scena()
	var job: Array = _coda.pop_front()
	_corrente = job[0]
	if _fig == null:
		_fig = Figura.new()
		_fig.scale = Vector3.ONE * Coord.SCALE
		_vp.add_child(_fig)
		_fig.prepara(job[1], job[2], 0.0, TV.avviso())
		_mesh = _fig.get("_mesh") as MeshInstance3D
	else:
		for k: String in job[1]:
			_mesh.set_instance_shader_parameter(k, job[1][k])
		_fig.metti_aspetto(job[2])
	_fig.rotation.y = deg_to_rad(ANGOLO)
	_fig.posa(_fermo, 0.016, _ctx)
	_vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	_attesa = 2 # la foto è pronta dopo che il fotogramma è stato disegnato


func _raccogli() -> void:
	var k := _corrente
	_corrente = ""
	_in_coda.erase(k)
	var img := _vp.get_texture().get_image()
	if img == null or img.is_empty():
		return
	var t := ImageTexture.create_from_image(img)
	_metti_cache(k, t)
	DirAccess.make_dir_recursive_absolute(DIR)
	img.save_png(DIR + k + ".png")
	pronto.emit(k)

