# Prova degli shader dei giocatori sul telefono (Luis 2026-12-31, giocatori invisibili): prima del menu fotografa un
# giocatore vero in una SubViewport fuori schermo e conta i pixel disegnati. Se un pezzo (corpo, calotta dei capelli,
# ciocche) non si vede, passa alla versione più leggera del suo shader (shader_livelli.gd) e riprova. Una volta sola per
# telefono e versione del gioco. Solo Android; sul PC con --prova-shader (e --shader-rotto=N per fingere che le versioni
# della divisa sotto N non si vedano).
extends Node

const Livelli := preload("res://scripts/partita/shader_livelli.gd")
const Figura := preload("res://scripts/partita/figura.gd")
const Capelli := preload("res://scripts/partita/capelli.gd")
const Giocatore := preload("res://scripts/giocatore.gd")
const Coord := preload("res://scripts/coord.gd")
const TV := preload("res://scripts/partita/texture_vista.gd")
const Asp := preload("res://scripts/carriera/aspetto.gd")

const LATO := 128
const ATTESA := 3               # fotogrammi prima di guardare la foto
const VISTO := {"divisa": 0.04, "capelli": 0.002, "ciocche": 0.002}   # frazione minima di pixel disegnati
const DISTANZA := 1.7           # m dalla testa: da più lontano le ciocche non si disegnano

var rotto_sotto := 0            # solo per le prove
var righe: PackedStringArray = []   # cosa è successo, per il diario
var _vp: SubViewport
var _fig: Node3D


## livelli già provati su questo telefono: true = niente da provare
static func gia_fatta() -> bool:
	var d := Livelli.leggi()
	if d.is_empty():
		return false
	Livelli.riprendi(d)
	return bool(d.finita)


func prova() -> void:
	_prepara()
	for nome: String in ["divisa", "capelli", "ciocche"]:
		while true:
			var liv := int(Livelli.livelli[nome])
			Livelli.scrivi(false, nome)
			_metti(nome)
			var quanti := await _guarda(nome)
			if nome == "divisa" and liv < rotto_sotto:
				quanti = 0.0
			righe.append("%s livello %d: %s (%.1f%%)" % [nome, liv, "si vede" if quanti >= VISTO[nome] else "NON SI VEDE", quanti * 100.0])
			if quanti >= VISTO[nome] or liv >= Livelli.MASSIMO[nome]:
				break
			Livelli.livelli[nome] = liv + 1
	Livelli.scrivi(true)
	_vp.queue_free()


func _metti(nome: String) -> void:
	if nome == "divisa":
		Giocatore.aggiorna_shader()
	else:
		Capelli.aggiorna_shader()


# pezzi della figura: il corpo è la mesh del modello, gli altri li riconosce il materiale
func _pezzo(mi: MeshInstance3D) -> String:
	if mi.material_override == Capelli._materiale:
		return "capelli"
	return "ciocche" if mi.material_override == Capelli._mat_ciocche else "divisa"


func _guarda(nome: String) -> float:
	for n in _fig.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		mi.layers = 1 if _pezzo(mi) == nome else 0
	_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	for i in ATTESA:
		await RenderingServer.frame_post_draw
	var img := _vp.get_texture().get_image()
	_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	return coperti(img)


static func coperti(img: Image) -> float:
	if img == null or img.is_empty():
		return 0.0
	var n := 0
	for y in img.get_height():
		for x in img.get_width():
			if img.get_pixel(x, y).a > 0.5:
				n += 1
	return float(n) / (img.get_width() * img.get_height())


func _prepara() -> void:
	_vp = SubViewport.new()
	_vp.own_world_3d = true
	_vp.transparent_bg = true
	_vp.msaa_3d = get_viewport().msaa_3d
	_vp.size = Vector2i(LATO, LATO)
	add_child(_vp)
	var sole := DirectionalLight3D.new()
	sole.shadow_enabled = true      # come in partita: la variante con le ombre è la più pesante
	sole.position = Vector3(2, 4, 3)
	_vp.add_child(sole)
	sole.look_at(Vector3.ZERO)
	var cam := Camera3D.new()
	cam.fov = 45.0
	_vp.add_child(cam)
	var alto := 1.6 * Coord.SCALE
	cam.position = Vector3(0, alto, DISTANZA)
	cam.look_at(Vector3(0, alto - 0.15, 0))
	_fig = Figura.new()
	_fig.scale = Vector3.ONE * Coord.SCALE
	_vp.add_child(_fig)
	var stile := Asp.normalizeKitStyle(null)
	var kit := {"maglia": Color.RED, "calzoncini": Color.WHITE, "calzettoni": Color.RED, "bordino": Color.WHITE,
		"stile": Asp.stile_figura(stile), "numero": Vector4.ZERO}
	_fig.prepara(kit, Asp.parametri_figura(Asp.normalizeLook({}), stile), 0.0, TV.avviso())
