# Scena 3D della festa di fine stagione (Luis 2026-12-15: "un piccolo video della squadra attorno al campione, con il
# campione che alza la coppa... Fai anche scendere intorno le stelle filanti e sullo sfondo metti i fuochi
# d'artificio"). Di notte nello stadio: il campione al centro alza la coppa sopra la testa (posa con la IK, come le
# esultanze: mosse/esultanza.gd), i compagni intorno saltano ed esultano, coriandoli e stelle filanti che scendono,
# fuochi d'artificio dietro le tribune, telecamera che gira piano. Tutto disegnato a codice (coppe: coppa_3d.gd);
# particelle su CPU e poche (renderer Mobile).
# Uso: Festa3D.new(), poi imposta(liv, metallo, champions, kit, aspetto_campione, aspetti_compagni) prima di metterla
# nell'albero. `t` = secondi dall'inizio (hold >= 0 = fermo a quell'istante, per le foto).
extends Node3D

const Figura := preload("res://scripts/partita/figura.gd")
const TV := preload("res://scripts/partita/texture_vista.gd")
const Coord := preload("res://scripts/coord.gd")
const Esultanza := preload("res://scripts/partita/mosse/esultanza.gd")
const Sfondo := preload("res://scripts/menu/sfondo_menu.gd")
const Coppa := preload("res://scripts/menu/coppa_3d.gd")
const Campo := preload("res://scripts/campo.gd")
const Stadio := preload("res://scripts/stadio.gd")

const FIG_S := Coord.SCALE
const POSTO := Vector2(0, 18)          # dove si fa la festa (x, y del campo)
const SPALLA_X := 0.18                 # mezza larghezza delle spalle (m del modello): le mani vanno ai manici
const ALZA_T := 2.4                    # un ciclo di "su e giù" della coppa (s)
const ALZA := [0.6, 0.7]               # mani sopra le spalle: giù e su (m), braccia quasi tese
const AVANTI := 0.14                   # mani un po' davanti: la coppa sta sopra la fronte, non dietro la testa
const MANO_BASE := 0.035                # mani appena fuori dal bordo della base
const SOTTO_BASE := 0.02               # la base appoggia sulle dita
const TESTA_SU := 0.17                 # la base della coppa mai sotto questa altezza sopra l'osso della testa (m)
# compagni: posto nel gruppo (x di lato, z dietro, m), esultanza e sfasamento
const COMPAGNI := [
	[Vector2(-1.15, -0.55), "salto", 0.0], [Vector2(1.2, -0.5), "salto", 0.9],
	[Vector2(-2.0, -1.2), "ballo", 0.3], [Vector2(2.05, -1.15), "pugno", 0.5],
	[Vector2(-0.6, -1.6), "giravolta", 1.2], [Vector2(0.65, -1.7), "salto", 1.6],
	[Vector2(-2.6, 0.1), "indice", 0.0],
]
const CAM_D := 8.6
const CAM_H := 1.75
const CAM_LOOK := 1.95
const CAM_FOV := 50.0
const ORBITA := 0.45                   # rad: la telecamera gira piano da un lato all'altro...
const ORBITA_T := 14.0                 # ... in tanti secondi
const AVVICINA := 1.6                  # m: e si avvicina piano nei primi secondi
const FUOCHI_OGNI := [0.25, 0.55]       # s tra un fuoco e l'altro
const FUOCHI_N := 6
const COLORI_FESTA := [Color("#ff3b4e"), Color("#ffd23f"), Color("#3fa7ff"), Color("#3fe08a"), Color("#ff6bd6"), Color("#ffffff"), Color("#ff9a2e")]

var t := 0.0
var hold := -1.0
var _liv := 0
var _met := "oro"
var _champions := false
var _kit := {}
var _asp := {}
var _asp_compagni: Array = []
var _gruppo: Node3D
var _cam: Camera3D
var _campione: Node3D
var _figure: Array = []                # [{fig, p (Allenato), id, sfasa, campione}]
var _coppa: Node3D
var _presa := Vector2(0.2, 0.3)
var _alza: Object = null               # coreografia del campione con la coppa
var _fuochi: Array[CPUParticles3D] = []
var _prossimo_fuoco := 0.4
var _fuoco_i := 0
var _rng := RandomNumberGenerator.new()


func imposta(liv: int, met: String, champions: bool, kit: Dictionary, asp: Dictionary, compagni: Array) -> void:
	_liv = liv
	_met = met
	_champions = champions
	_kit = kit
	_asp = asp
	_asp_compagni = compagni


func _ready() -> void:
	_rng.seed = 20261215
	_ambiente()
	add_child(Campo.new())
	add_child(Stadio.new())
	_gruppo = Node3D.new()
	_gruppo.name = "gruppo"
	_gruppo.position = Coord.a_godot(POSTO.x, POSTO.y)
	_gruppo.rotation.y = PI
	add_child(_gruppo)
	_crea_figure()
	_crea_coppa()
	_coriandoli()
	_crea_fuochi()
	_cam = Camera3D.new()
	_cam.fov = CAM_FOV
	_cam.far = 600.0
	add_child(_cam)
	_cam.current = true
	_aggiorna(0.0)


func _process(delta: float) -> void:
	var dt := minf(0.05, delta)
	t = hold if hold >= 0.0 else t + dt
	_aggiorna(dt)


func _aggiorna(dt: float) -> void:
	for f: Dictionary in _figure:
		var fig: Node3D = f.fig
		var e: Dictionary
		if f.campione:
			e = _alza.posa(fmod(t, ALZA_T))
		else:
			var c: Object = Esultanza.coreografia(f.id)
			e = c.posa(fmod(t + float(f.sfasa), c.T))
		e["w"] = 1.0
		fig.esultanza = e
		fig.posa(f.p, dt, {})
	_metti_coppa()
	_metti_telecamera()
	if hold < 0.0:
		_prossimo_fuoco -= dt
		if _prossimo_fuoco <= 0.0:
			_spara_fuoco()
			_prossimo_fuoco = _rng.randf_range(FUOCHI_OGNI[0], FUOCHI_OGNI[1])


# ---------------------------------------------------------------- figure
func _crea_figure() -> void:
	_presa = Coppa.presa(_liv, _champions)
	_alza = coreografia_coppa(Coppa.base_r(_liv, _champions) + MANO_BASE)
	_campione = _nuova_figura(Vector2.ZERO, _kit, _asp, "", 0.0, true)
	for i in COMPAGNI.size():
		var c: Array = COMPAGNI[i]
		var a: Dictionary = _asp_compagni[i % _asp_compagni.size()] if not _asp_compagni.is_empty() else _asp
		_nuova_figura(c[0], _kit, a, c[1], c[2], false)


func _nuova_figura(pos: Vector2, kit: Dictionary, asp: Dictionary, id: String, sfasa: float, campione: bool) -> Node3D:
	var n := Node3D.new()
	n.position = Vector3(pos.x, 0, pos.y) * FIG_S
	n.rotation.y = -pos.x * 0.12  # quelli ai lati girati un po' verso il centro
	n.scale = Vector3.ONE * FIG_S
	_gruppo.add_child(n)
	var fig: Node3D = Figura.new()
	n.add_child(fig)
	fig.prepara(Sfondo._kit_figura(kit), Sfondo._aspetto_figura(asp, kit.get("style")), sfasa, TV.avviso())
	_figure.append({"fig": fig, "p": Sfondo.Allenato.new(), "id": id, "sfasa": sfasa, "campione": campione})
	return fig


## il campione con la coppa sopra la testa: mani ai manici (mezza distanza `presa_x`), la alza e la abbassa un po'
## piegando le ginocchia, testa all'insù
static func coreografia_coppa(presa_x: float) -> Object:
	var c: Object = Esultanza.Coreografia.new("coppa", ALZA_T)
	var x := presa_x - SPALLA_X
	var giu := Vector3(x, ALZA[0], AVANTI)
	var su := Vector3(x, ALZA[1], AVANTI)
	c.braccia(0.0, giu).braccia(ALZA_T * 0.5, su).braccia(ALZA_T, giu)
	c.poli(0.0, Esultanza.POLO_FUORI)
	for s: String in ["l", "r"]:
		c.mano(s, 0.0, Vector3(0, 1, 0.05), Vector3(-1, 0, 0.2)).mano(s, ALZA_T, Vector3(0, 1, 0.05), Vector3(-1, 0, 0.2))
	c.mv.pelvis(0.0, Vector3(0, 0.88, -0.05)).pelvis(ALZA_T * 0.5, Esultanza.PELVIS).pelvis(ALZA_T, Vector3(0, 0.88, -0.05))
	c.mv.bend(0.0, Vector3(-0.08, 0, 0)).bend(ALZA_T, Vector3(-0.08, 0, 0))
	c.mv.head(0.0, Vector2(-0.35, 0)).head(ALZA_T, Vector2(-0.35, 0))
	return c.pronta()


# ---------------------------------------------------------------- coppa
func _crea_coppa() -> void:
	_coppa = Coppa.crea(_liv, _met, _champions)
	var fig: Node3D = _campione
	fig.corpo.add_child(_coppa)


## la coppa tra le mani: presa dei manici sul punto di mezzo delle due mani
func _metti_coppa() -> void:
	var fig: Node3D = _campione
	fig._gcache.clear()
	var ml: Vector3 = fig.pos_corpo("hand_l")
	var mr: Vector3 = fig.pos_corpo("hand_r")
	var mezzo := (ml + mr) * 0.5
	var base := mezzo + Vector3(0, SOTTO_BASE, 0)   # le mani sotto il bordo della base
	base.y = maxf(base.y, fig.pos_corpo("Head").y + TESTA_SU)
	_coppa.position = base
	_coppa.rotation = Vector3.ZERO


# ---------------------------------------------------------------- telecamera e luce
func _metti_telecamera() -> void:
	var a := ORBITA * sin(TAU * t / ORBITA_T)
	var d := CAM_D - AVVICINA * minf(1.0, t / 4.0)
	var loc := Vector3(sin(a) * d, CAM_H, cos(a) * d)
	_cam.global_position = _gruppo.global_transform * loc
	_cam.look_at(_gruppo.global_transform * Vector3(0, CAM_LOOK, 0), Vector3.UP)


func _ambiente() -> void:
	var cielo := ProceduralSkyMaterial.new()
	cielo.sky_top_color = Color(0.02, 0.03, 0.09)
	cielo.sky_horizon_color = Color(0.16, 0.1, 0.24)
	cielo.ground_bottom_color = Color(0.02, 0.02, 0.03)
	cielo.ground_horizon_color = Color(0.16, 0.1, 0.24)
	cielo.sun_angle_max = 1.0
	var sky := Sky.new()
	sky.sky_material = cielo
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.45, 0.45, 0.6)
	env.ambient_light_energy = 0.55
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.glow_enabled = true
	env.glow_intensity = 0.7
	env.glow_bloom = 0.08
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	# luce dei fari dello stadio: forte, un po' fredda, da davanti in alto
	var faro := DirectionalLight3D.new()
	faro.light_color = Color(1.0, 0.95, 0.88)
	faro.light_energy = 1.5
	faro.shadow_enabled = true
	faro.directional_shadow_max_distance = 30.0
	faro.shadow_blur = 0.5   # niente ombre a puntini
	add_child(faro)
	faro.look_at_from_position(Coord.a_godot(POSTO.x + 6.0, POSTO.y - 14.0) + Vector3(0, 18, 0), Coord.a_godot(POSTO.x, POSTO.y), Vector3.UP)
	# luci di festa ai lati (calda e fredda), fanno brillare la coppa
	for k in [[Vector3(-3.5, 3.0, 2.5), Color(1.0, 0.75, 0.35)], [Vector3(3.5, 3.2, 2.0), Color(0.55, 0.7, 1.0)], [Vector3(0, 4.5, -2.0), Color(1, 1, 1)]]:
		var o := OmniLight3D.new()
		o.light_color = k[1]
		o.light_energy = 2.2
		o.omni_range = 9.0
		o.position = Coord.a_godot(POSTO.x, POSTO.y) + Vector3((k[0] as Vector3).x, (k[0] as Vector3).y, -(k[0] as Vector3).z)
		add_child(o)


# ---------------------------------------------------------------- coriandoli e stelle filanti
func _coriandoli() -> void:
	var colori := Gradient.new()
	colori.interpolation_mode = Gradient.GRADIENT_INTERPOLATE_CONSTANT
	colori.offsets = PackedFloat32Array()
	colori.colors = PackedColorArray()
	for i in COLORI_FESTA.size():
		colori.add_point(float(i) / COLORI_FESTA.size(), COLORI_FESTA[i])
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.roughness = 0.5
	mat.metallic = 0.3
	var q := QuadMesh.new()
	q.size = Vector2(0.07, 0.11)
	q.material = mat
	_gruppo.add_child(_pioggia("Coriandoli", q, 260, colori, 0.9))
	var nastro := _nastro()
	nastro.surface_set_material(0, mat)
	_gruppo.add_child(_pioggia("StelleFilanti", nastro, 70, colori, 0.6))


func _pioggia(nome: String, mesh: Mesh, n: int, colori: Gradient, giro: float) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.name = nome
	p.mesh = mesh
	p.amount = n
	p.lifetime = 6.0
	p.preprocess = 6.0
	p.position = Vector3(0, 7.0, -0.5)
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(4.5, 0.3, 3.0)
	p.direction = Vector3(0, -1, 0)
	p.spread = 25.0
	p.initial_velocity_min = 0.3
	p.initial_velocity_max = 1.0
	p.gravity = Vector3(0, -1.1, 0)
	p.damping_min = 0.2
	p.damping_max = 0.6
	p.particle_flag_rotate_y = true
	p.angular_velocity_min = -360.0 * giro
	p.angular_velocity_max = 360.0 * giro
	p.angle_min = 0.0
	p.angle_max = 360.0
	p.color_initial_ramp = colori
	p.local_coords = true
	return p


## stella filante: nastro stretto che ondeggia (mesh fatta a codice)
static func _nastro() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	var n := 12
	for i in n + 1:
		var u := float(i) / n
		var y := (u - 0.5) * 0.45
		var x := sin(u * TAU * 1.5) * 0.04
		var z := cos(u * TAU * 1.5) * 0.04
		st.set_normal(Vector3(0, 0, 1))
		st.add_vertex(Vector3(x - 0.012, y, z))
		st.set_normal(Vector3(0, 0, 1))
		st.add_vertex(Vector3(x + 0.012, y, z))
	return st.commit()


# ---------------------------------------------------------------- fuochi d'artificio
func _crea_fuochi() -> void:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.vertex_color_use_as_albedo = true
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mat.albedo_texture = _bagliore(32)
	var q := QuadMesh.new()
	q.size = Vector2(1.3, 1.3)
	q.material = mat
	var dimensione := Curve.new()
	dimensione.add_point(Vector2(0, 1))
	dimensione.add_point(Vector2(1, 0.3))
	for i in FUOCHI_N:
		var p := CPUParticles3D.new()
		p.name = "fuoco_%d" % i
		p.mesh = q
		p.amount = 110
		p.lifetime = 1.8
		p.one_shot = true
		p.explosiveness = 1.0
		p.emitting = false
		p.direction = Vector3(0, 1, 0)
		p.spread = 180.0
		p.initial_velocity_min = 10.0
		p.initial_velocity_max = 13.0
		p.gravity = Vector3(0, -5.0, 0)
		p.damping_min = 4.5
		p.damping_max = 5.5
		p.scale_amount_curve = dimensione
		p.local_coords = false
		_gruppo.add_child(p)
		_fuochi.append(p)
	# qualche fuoco già in cielo dall'inizio (anche nelle foto a tempo fermo)
	for i in 3:
		_spara_fuoco()


## puntino luminoso bianco che sfuma (TV.ombra è nero: sommato alla luce non si vedeva niente)
static func _bagliore(lato: int) -> ImageTexture:
	var img := Image.create(lato, lato, false, Image.FORMAT_RGBA8)
	var c := lato / 2.0
	for y in lato:
		for x in lato:
			var d := clampf(1.0 - Vector2(x + 0.5 - c, y + 0.5 - c).length() / c, 0.0, 1.0)
			img.set_pixel(x, y, Color(1, 1, 1, minf(1.0, d * d * 1.6)))
	return ImageTexture.create_from_image(img)


func _spara_fuoco() -> void:
	var p: CPUParticles3D = _fuochi[_fuoco_i % _fuochi.size()]
	_fuoco_i += 1
	var c: Color = COLORI_FESTA[_rng.randi() % COLORI_FESTA.size()]
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 1))
	g.set_color(1, Color(c, 0.0))
	g.add_point(0.25, c)
	p.color_ramp = g
	p.position = Vector3(_rng.randf_range(-7.0, 7.0), _rng.randf_range(19.0, 28.0), _rng.randf_range(-58.0, -48.0))
	p.restart()
	p.emitting = true
