# Arredo dello stadio (Luis 2026-12-28, "geometry nodes" e "PBR textures" applicati al gioco): riempie la fascia vuota
# tra cartelloni e tribune. Tutto a codice: pista di cemento, ringhiere sul muretto, striscioni coi colori delle
# squadre, scalette tra i settori, tettoie dietro le porte (aperte al centro per il maxischermo), fotografi seduti
# dietro i cartelloni, steward davanti alle tribune, due panchine a sinistra e un cameraman a destra.
#
# Costo: ogni lato è fuso in poche mesh (una chiamata di disegno l'una) coi colori nei vertici; niente ombre vere.
# Chi sta tra i cartelloni e le tribune sparisce se la telecamera è là dietro (parata, angolo, replay): coprirebbe il campo.
# Solo grafica: il motore non sa niente di questi oggetti (misure in sim/riprese.gd: BOARD_*, STAND_*).
extends Node3D

const Coord := preload("res://scripts/coord.gd")

const SCALA_OGNI := 15.0       # una scaletta ogni tanti metri di tribuna
const SCALA_LARGA := 1.3       # m
const PISTA_DA := 7.9          # la pista comincia a tanti metri dalla linea di porta (dietro i cartelloni)
const PISTA_H := 0.035           # sopra i ciuffi d'erba in rilievo (campo.gd CIUFFI_QUOTE), che sennò la bucano
const PISTA_DA_X := 5.4        # ... e da quella laterale
const FOTO_D := 6.9            # fila dei fotografi (m dalla linea di porta)
const STEWARD_D := 16.7        # fila degli steward dietro le porte
const PANCA_X := 6.7           # panchine: m oltre la linea laterale sinistra
const PANCA_Y := 13.0          # ... e a tanti metri dalla metà campo
const PANCA_LUNGA := 8.0
const RINGHIERA_H := 0.85
const TETTO_BUCO := 11.0       # tettoie dietro le porte: aperte entro tanti metri dal centro (maxischermo)
const TETTO_FONDO := 11.0
const CAM_OLTRE := 4.0         # telecamera oltre la linea di tanto: le persone di quel lato spariscono

const FERRO := Color("#8b939e")
const SCURO := Color("#1b1e24")
const PELLI := [Color("#f1c9a5"), Color("#d9a47a"), Color("#a9744f"), Color("#6b4630")]
const CAPELLI := [Color("#17120d"), Color("#38240f"), Color("#6b4524"), Color("#8c8c8c")]
# giacche dei fotografi: colori spenti, mai quelli forti delle maglie (in blu sembravano giocatori)
const GIACCHE_FOTO := [Color("#4a4f58"), Color("#6d6a5c"), Color("#33373f"), Color("#8a8475"), Color("#50584c")]
const PISTA := Color("#6a6f78")
const PETTORINA_STEWARD := Color("#ff7a1a")

static var _forme: Dictionary = {}

var _mat: StandardMaterial3D           # colori dei vertici
var _persone: Array = []               # {nodo: MeshInstance3D, asse: "x"/"y", s: ±1}
var _panche: MeshInstance3D = null
var _striscioni: Array[MeshInstance3D] = []
var _mostra_persone := true
var _m: Dictionary = {}                # misure dello stadio (dx, dy, fonda, h, muretto)
var _pos := PackedVector3Array()
var _nor := PackedVector3Array()
var _col := PackedColorArray()


func _init() -> void:
	name = "Arredo"
	_mat = StandardMaterial3D.new()
	_mat.vertex_color_use_as_albedo = true
	_mat.vertex_color_is_srgb = true
	_mat.roughness = 0.8


## misure = {dx, dy, fonda, h, muretto} dello stadio; tribune = quelle di stadio.gd; cemento = materiale di muri e pista
func costruisci(misure: Dictionary, tribune: Array, cemento: Material) -> void:
	_m = misure
	_pista(cemento)
	for t: Dictionary in tribune:
		_scalette(t)
		_mesh("Scalette", _mat)      # una mesh per tribuna: quelle fuori dall'inquadratura non si disegnano
	_ringhiere()
	_mesh("Ringhiere", _mat)
	for s: float in [1.0, -1.0]:
		_tettoia_fondo(s)
	_mesh("TettoieFondo", _mat)
	var r := RandomNumberGenerator.new()
	r.seed = 20261228
	for s: float in [1.0, -1.0]:
		_fotografi(s, r)
		_steward_fondo(s, r)
		_persone.append({"nodo": _mesh("PersoneFondo", _mat), "asse": "y", "s": s})
	_steward_lato(1.0, r)
	_cameraman(r)
	_persone.append({"nodo": _mesh("PersoneLato", _mat), "asse": "x", "s": 1.0})
	_panche = _mesh("Panchine", _mat)
	_persone.append({"nodo": _panche, "asse": "x", "s": -1.0})
	for i in 2:
		_striscioni.append(_mesh("Striscioni", _mat))
	imposta_colori([Color("#c8102e"), Color.WHITE], [Color("#1746a2"), Color.WHITE])


## colori [maglia, secondo colore] di casa e ospiti: striscioni sui muretti e tute delle panchine
func imposta_colori(casa: Array, ospiti: Array) -> void:
	for i in 2:
		var sq: Array = casa if i == 0 else ospiti
		_striscioni_curva(-1.0 if i == 0 else 1.0, sq)
		_striscioni[i].mesh = _chiudi()
	var r := RandomNumberGenerator.new()
	r.seed = 77
	_panchina(-PANCA_Y, casa[0], r)
	_panchina(PANCA_Y, ospiti[0], r)
	_panche.mesh = _chiudi()


## qualità minima: via le persone (restano muri, scalette e tettoie)
func set_persone(si: bool) -> void:
	_mostra_persone = si
	_aggiorna_visibili()


func _process(_dt: float) -> void:
	_aggiorna_visibili()


func _aggiorna_visibili() -> void:
	var cam: Camera3D = get_viewport().get_camera_3d() if is_inside_tree() else null
	for p: Dictionary in _persone:
		var si := _mostra_persone
		if si and cam != null:
			si = not cam_dietro(cam.global_position, p.asse, p.s)
		(p.nodo as MeshInstance3D).visible = si


## la telecamera (posizione di Godot) è oltre la linea dal lato s dell'asse ("x" laterale, "y" di porta)?
static func cam_dietro(pos: Vector3, asse: String, s: float) -> bool:
	var g := Coord.da_godot(pos)
	return g.x * s > Coord.HW + CAM_OLTRE if asse == "x" else g.y * s > Coord.HL + CAM_OLTRE


## il posto a `metri` dall'inizio di una tribuna lunga `lungo` è su una scaletta (niente tifosi)
static func sulla_scaletta(metri: float, lungo: float) -> bool:
	var n := maxi(1, roundi(lungo / SCALA_OGNI))
	var passo := lungo / n
	return absf(fposmod(metri, passo) - passo * 0.5) < SCALA_LARGA * 0.5 + 0.25


# ---------------------------------------------------------------- cemento
## cemento: macchie larghe, grana e giunti ogni 4 m, con le normali della stessa altezza (niente file)
static func materiale_cemento() -> StandardMaterial3D:
	var n := FastNoiseLite.new()
	n.seed = 11
	n.frequency = 0.02
	n.fractal_octaves = 5
	var lato := 256
	var rumore := n.get_seamless_image(lato, lato)
	var img := Image.create(lato, lato, false, Image.FORMAT_RGBA8)
	var alt := Image.create(lato, lato, false, Image.FORMAT_RGBA8)
	for y in lato:
		for x in lato:
			var v := rumore.get_pixel(x, y).r
			var giunto := x < 2 or y < 2
			var c := lerpf(0.72, 1.0, v) * (0.6 if giunto else 1.0)
			img.set_pixel(x, y, Color(c, c, c * 0.99))
			var h := v * 0.5 + (0.0 if giunto else 0.4)
			alt.set_pixel(x, y, Color(h, h, h))
	alt.bump_map_to_normal_map(3.0)
	img.generate_mipmaps()
	alt.generate_mipmaps()
	var m := StandardMaterial3D.new()
	m.albedo_color = Color("#8d929b")
	m.albedo_texture = ImageTexture.create_from_image(img)
	m.normal_enabled = true
	m.normal_texture = ImageTexture.create_from_image(alt)
	m.normal_scale = 0.6
	m.roughness = 0.92
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	return m


# pista di cemento tra i cartelloni e le tribune (quattro strisce in una mesh)
func _pista(cemento: Material) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var xe: float = Coord.HW + _m.dx
	var ye: float = Coord.HL + _m.dy
	for s: float in [1.0, -1.0]:
		_striscia(st, -xe, xe, s * (Coord.HL + PISTA_DA), s * ye)
		_striscia(st, s * (Coord.HW + PISTA_DA_X), s * xe, -(Coord.HL + PISTA_DA), Coord.HL + PISTA_DA)
	st.generate_tangents()
	var mi := MeshInstance3D.new()
	mi.name = "Pista"
	mi.mesh = st.commit()
	var m := cemento.duplicate() as StandardMaterial3D
	m.albedo_color = PISTA
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)


func _striscia(st: SurfaceTool, xa: float, xb: float, ya: float, yb: float) -> void:
	# sempre lo stesso verso (orario visto dall'alto, il davanti per Godot): al contrario la luce arriva da sotto
	var x0 := minf(xa, xb)
	var x1 := maxf(xa, xb)
	var y0 := minf(ya, yb)
	var y1 := maxf(ya, yb)
	var pts := [Vector2(x0, y0), Vector2(x0, y1), Vector2(x1, y1), Vector2(x1, y0)]
	for i: int in [0, 1, 2, 0, 2, 3]:
		var p: Vector2 = pts[i]
		st.set_uv(p / 4.0)
		st.set_normal(Vector3.UP)
		st.add_vertex(Coord.a_godot(p.x, p.y, PISTA_H))


# ---------------------------------------------------------------- tribune
func _scalette(t: Dictionary) -> void:
	var a0: Vector3 = t.a0
	var b0: Vector3 = t.b0
	var a1: Vector3 = t.a1
	var lungo := a0.distance_to(b0)
	var lungo_dir := (b0 - a0) / lungo
	var su := a1 - a0
	var n := maxi(1, roundi(lungo / SCALA_OGNI))
	var gradini := int(su.length() / 0.95)
	var dentro := Vector3(su.x, 0.0, su.z).normalized()
	var base := Basis(lungo_dir, Vector3.UP, lungo_dir.cross(Vector3.UP))
	var pedata := Vector3(su.x, 0.0, su.z).length() / gradini
	for k in n:
		var piede := a0 + lungo_dir * lungo * (k + 0.5) / n
		for g in gradini:
			var p := piede + su * (g + 0.5) / gradini
			_scatola(Vector3(SCALA_LARGA, 0.5, pedata), Transform3D(base, p + Vector3(0, -0.06, 0)), Color("#a4a9b1") if g % 2 == 0 else Color("#8f949d"))
		# corrimano al centro della scaletta
		_asta(piede + su * 0.03 + Vector3(0, 0.95, 0), piede + su * 0.97 + Vector3(0, 0.95, 0), 0.07, Color("#e0b020"))
		for q in 7:
			var b := piede + su * (0.03 + 0.94 * q / 6.0)
			_asta(b, b + Vector3(0, 0.95, 0), 0.06, FERRO)
		_scatola(Vector3(SCALA_LARGA + 0.2, 0.12, 0.3), Transform3D(base, piede + dentro * 0.1 + Vector3(0, 0.05, 0)), Color("#e0b020"))


func _ringhiere() -> void:
	var xe: float = Coord.HW + _m.dx
	var ye: float = Coord.HL + _m.dy
	var h: float = _m.muretto
	for s: float in [1.0, -1.0]:
		for lato: Array in [[Coord.a_godot(-xe, s * ye, h), Coord.a_godot(xe, s * ye, h)], [Coord.a_godot(s * xe, -ye, h), Coord.a_godot(s * xe, ye, h)]]:
			var a: Vector3 = lato[0]
			var b: Vector3 = lato[1]
			_asta(a, b, 0.16, Color("#c3c8cf"))      # copertina del muretto
			for q: float in [0.45, 1.0]:
				_asta(a + Vector3(0, RINGHIERA_H * q, 0), b + Vector3(0, RINGHIERA_H * q, 0), 0.07, FERRO)
			var n := int(a.distance_to(b) / 2.5)
			for i in n + 1:
				var p := a.lerp(b, float(i) / n)
				_asta(p, p + Vector3(0, RINGHIERA_H, 0), 0.07, FERRO)


# due metà di tettoia dietro la porta, col maxischermo libero in mezzo
func _tettoia_fondo(s: float) -> void:
	var yf: float = Coord.HL + _m.dy + _m.fonda
	var h: float = _m.h + 4.0
	var xe: float = Coord.HW + _m.dx
	for l: float in [1.0, -1.0]:
		var largo := xe - TETTO_BUCO
		var xc := l * (TETTO_BUCO + xe) * 0.5
		_scatola(Vector3(largo, 0.3, TETTO_FONDO), Transform3D(Basis(), Coord.a_godot(xc, s * (yf - TETTO_FONDO * 0.5), h + 0.4)), Color("#d6d9de"))
		_scatola(Vector3(largo, 1.0, 0.6), Transform3D(Basis(), Coord.a_godot(xc, s * (yf - TETTO_FONDO), h + 0.1)), Color("#5d6672"))
		for i in 4:
			var x := l * lerpf(TETTO_BUCO + 0.5, xe - 0.5, i / 3.0)
			_asta(Coord.a_godot(x, s * (yf + 0.5), 0.0), Coord.a_godot(x, s * (yf + 0.5), h + 0.4), 0.35, FERRO)
			_asta(Coord.a_godot(x, s * (yf + 0.3), h - 4.0), Coord.a_godot(x, s * (yf - TETTO_FONDO * 0.7), h + 0.1), 0.2, FERRO)


# teli coi colori della squadra appesi al muretto della sua curva
func _striscioni_curva(s: float, sq: Array) -> void:
	var y: float = s * (Coord.HL + _m.dy - 0.06)
	var h: float = _m.muretto
	var x := -34.0
	var i := 0
	while x < 34.0:
		var largo := 5.2 if i % 3 != 1 else 7.6
		var c1: Color = sq[i % 2]
		var c2: Color = sq[1 - i % 2]
		var c := x + largo * 0.5
		_scatola(Vector3(largo, h - 0.35, 0.05), Transform3D(Basis(), Coord.a_godot(c, y, h * 0.5 + 0.05)), c1)
		if i % 2 == 0:
			_scatola(Vector3(largo, 0.3, 0.07), Transform3D(Basis(), Coord.a_godot(c, y, h * 0.5 + 0.05)), c2)
		else:
			for q in 3:
				_scatola(Vector3(0.5, h - 0.35, 0.07), Transform3D(Basis(), Coord.a_godot(c + (q - 1) * largo * 0.3, y, h * 0.5 + 0.05)), c2)
		x += largo + 1.4
		i += 1


# ---------------------------------------------------------------- persone
func _fotografi(s: float, r: RandomNumberGenerator) -> void:
	for l: float in [1.0, -1.0]:
		var x := 5.5
		while x < Coord.HW - 2.0:
			if r.randf() < 0.8:
				_persona(Vector2(l * x, s * (Coord.HL + FOTO_D + r.randf_range(-0.2, 0.3))), Vector2(-l * x * 0.35, -s * 12.0), true, GIACCHE_FOTO[r.randi() % GIACCHE_FOTO.size()], Color("#23262d"), r, "foto")
			x += r.randf_range(1.5, 2.8)


func _steward_fondo(s: float, r: RandomNumberGenerator) -> void:
	var x := -34.0
	while x <= 34.0:
		var verso := -s if r.randf() < 0.4 else s    # quasi tutti guardano le tribune, come negli stadi veri
		_persona(Vector2(x + r.randf_range(-1.0, 1.0), s * (Coord.HL + STEWARD_D)), Vector2(r.randf_range(-0.3, 0.3), verso), false, PETTORINA_STEWARD, SCURO, r, "")
		x += 8.5


func _steward_lato(s: float, r: RandomNumberGenerator) -> void:
	var y := -44.0
	while y <= 44.0:
		if absf(y) > 5.0:
			_persona(Vector2(s * (Coord.HW + 7.2), y + r.randf_range(-1.5, 1.5)), Vector2(s, r.randf_range(-0.3, 0.3)), false, PETTORINA_STEWARD, SCURO, r, "")
		y += 11.0


func _cameraman(r: RandomNumberGenerator) -> void:
	var x := Coord.HW + 6.6
	_scatola(Vector3(1.8, 0.6, 2.4), Transform3D(Basis(), Coord.a_godot(x + 0.2, 0.0, 0.3)), Color("#30343c"))
	_persona(Vector2(x + 0.5, 0.0), Vector2(-1, 0), false, Color("#3b4a63"), SCURO, r, "", 0.6)
	var c := Coord.a_godot(x - 0.3, 0.0, 2.15)
	for a in 3:
		var g := TAU * a / 3.0
		_asta(c, Vector3(c.x + cos(g) * 0.45, 0.6, c.z + sin(g) * 0.45), 0.05, SCURO)
	_scatola(Vector3(0.75, 0.38, 0.32), Transform3D(Basis(), c + Vector3(0, 0.15, 0)), SCURO)
	_scatola(Vector3(0.35, 0.26, 0.26), Transform3D(Basis(), c + Vector3(-0.5, 0.15, 0)), Color("#4a4f59"))


# tettuccio curvo con la panca e sette riserve in tuta
func _panchina(y: float, colore: Color, r: RandomNumberGenerator) -> void:
	var x := -(Coord.HW + PANCA_X)
	var telo := Color("#dfe6ee")
	var z := PANCA_LUNGA
	_scatola(Vector3(0.08, 1.7, z), Transform3D(Basis(), Coord.a_godot(x - 0.75, y, 0.95)), telo)
	_scatola(Vector3(0.08, 0.75, z), Transform3D(Basis(Vector3.BACK, -PI / 4.0), Coord.a_godot(x - 0.5, y, 2.0)), telo)
	_scatola(Vector3(1.2, 0.08, z), Transform3D(Basis(), Coord.a_godot(x + 0.33, y, 2.25)), telo)
	_scatola(Vector3(0.14, 0.2, z + 0.1), Transform3D(Basis(), Coord.a_godot(x + 0.93, y, 2.25)), colore)
	for l: float in [-1.0, 1.0]:
		_scatola(Vector3(1.5, 2.1, 0.06), Transform3D(Basis(), Coord.a_godot(x + 0.0, y + l * z * 0.5, 1.1)), telo.darkened(0.12))
	_scatola(Vector3(0.6, 0.12, z - 0.3), Transform3D(Basis(), Coord.a_godot(x - 0.2, y, 0.5)), SCURO)
	for i in 7:
		_persona(Vector2(x, y + (i - 3) * 1.05), Vector2(1, r.randf_range(-0.2, 0.2)), true, colore, colore.darkened(0.35), r, "")


# persona semplice (capsule e una testa) in p (coordinate del gioco) girata verso `verso`; seduta = su uno sgabello,
# attrezzo "foto" = macchina col teleobiettivo davanti al viso; quota = altezza del pavimento
func _persona(p: Vector2, verso: Vector2, seduta: bool, busto: Color, gambe: Color, r: RandomNumberGenerator, attrezzo: String, quota := 0.0) -> void:
	var k := Coord.SCALE * r.randf_range(0.93, 1.03)
	var base := Transform3D(Basis(Vector3.UP, Coord.yaw_verso(verso.x, verso.y)).scaled(Vector3.ONE * k), Coord.a_godot(p.x, p.y, quota))
	var pelle: Color = PELLI[r.randi() % PELLI.size()]
	var capelli: Color = CAPELLI[r.randi() % CAPELLI.size()]
	var anca := 0.5 if seduta else 0.9
	for l: float in [-1.0, 1.0]:
		if seduta:
			_arto(base, Vector3(l * 0.11, anca, 0.0), Vector3(l * 0.14, anca, -0.42), 0.085, gambe)
			_arto(base, Vector3(l * 0.14, anca, -0.42), Vector3(l * 0.14, 0.08, -0.4), 0.07, gambe)
		else:
			_arto(base, Vector3(l * 0.1, anca, 0.0), Vector3(l * 0.13, 0.06, 0.0), 0.085, gambe)
		var spalla := Vector3(l * 0.22, anca + 0.5, 0.0)
		if attrezzo == "foto":
			_arto(base, spalla, Vector3(l * 0.26, anca + 0.34, -0.24), 0.055, busto)
			_arto(base, Vector3(l * 0.26, anca + 0.34, -0.24), Vector3(l * 0.07, anca + 0.66, -0.3), 0.045, pelle)
		else:
			_arto(base, spalla, Vector3(l * 0.27, anca + 0.05, -0.06 if not seduta else -0.25), 0.055, busto)
	_forma("busto", base * Transform3D(Basis.from_scale(Vector3(0.42, 0.62, 0.26)), Vector3(0, anca + 0.28, 0)), busto)
	_forma("palla", base * Transform3D(Basis.from_scale(Vector3(0.2, 0.25, 0.22)), Vector3(0, anca + 0.74, -0.01)), pelle)
	_forma("palla", base * Transform3D(Basis.from_scale(Vector3(0.215, 0.18, 0.225)), Vector3(0, anca + 0.8, 0.02)), capelli)
	if attrezzo == "foto":
		_scatola(Vector3(0.18, 0.13, 0.1), base * Transform3D(Basis(), Vector3(0, anca + 0.72, -0.2)), SCURO)
		_scatola(Vector3(0.13, 0.13, 0.42), base * Transform3D(Basis(), Vector3(0, anca + 0.72, -0.46)), Color("#d9dbe0"))
	# ombra finta: macchia scura a terra
	_forma("busto", base * Transform3D(Basis.from_scale(Vector3(0.85, 0.012, 0.85)), Vector3(0, 0.04, 0)), Color("#3f4349"))


# ---------------------------------------------------------------- mattoni della mesh
static func _prendi(nome: String) -> Array:
	if _forme.has(nome):
		return _forme[nome]
	var m: PrimitiveMesh
	match nome:
		"palla":
			var s := SphereMesh.new()
			s.radius = 0.5
			s.height = 1.0
			s.radial_segments = 8
			s.rings = 3
			m = s
		"busto", "arto":
			var c := CylinderMesh.new()
			c.top_radius = 0.5 if nome == "busto" else 0.45
			c.bottom_radius = 0.4
			c.height = 1.0
			c.radial_segments = 8 if nome == "busto" else 6
			c.rings = 0
			c.cap_top = nome == "busto"     # le punte degli arti non si vedono
			c.cap_bottom = false
			m = c
		_:
			m = BoxMesh.new()
	var a := m.get_mesh_arrays()
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var n: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
	var pv := PackedVector3Array()
	var pn := PackedVector3Array()
	for i: int in a[Mesh.ARRAY_INDEX]:
		pv.append(v[i])
		pn.append(n[i])
	_forme[nome] = [pv, pn]
	return _forme[nome]


func _forma(nome: String, t: Transform3D, c: Color) -> void:
	var f := _prendi(nome)
	_pos.append_array(t * (f[0] as PackedVector3Array))
	var b := t.basis.inverse().transposed()
	var n: PackedVector3Array = Transform3D(b, Vector3.ZERO) * (f[1] as PackedVector3Array)
	for i in n.size():
		n[i] = n[i].normalized()
	_nor.append_array(n)
	var col := PackedColorArray()
	col.resize(n.size())
	col.fill(c)
	_col.append_array(col)


func _scatola(dim: Vector3, t: Transform3D, c: Color) -> void:
	_forma("scatola", t * Transform3D(Basis.from_scale(dim), Vector3.ZERO), c)


static func _lungo(a: Vector3, b: Vector3, spesso: float) -> Transform3D:
	var asse := (b - a).normalized()
	var x := asse.cross(Vector3.FORWARD if absf(asse.z) < 0.9 else Vector3.RIGHT).normalized()
	return Transform3D(Basis(x * spesso, asse * a.distance_to(b), x.cross(asse) * spesso), (a + b) * 0.5)


func _asta(a: Vector3, b: Vector3, lato: float, c: Color) -> void:
	_forma("scatola", _lungo(a, b, lato), c)


func _arto(base: Transform3D, a: Vector3, b: Vector3, raggio: float, c: Color) -> void:
	_forma("arto", base * _lungo(a, b, raggio * 2.0), c)


# mesh coi pezzi aggiunti finora (e si ricomincia); null se non ce ne sono
func _chiudi() -> ArrayMesh:
	if _pos.is_empty():
		return null
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = _pos
	a[Mesh.ARRAY_NORMAL] = _nor
	a[Mesh.ARRAY_COLOR] = _col
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	_pos = PackedVector3Array()
	_nor = PackedVector3Array()
	_col = PackedColorArray()
	return m


func _mesh(nome: String, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = nome
	mi.mesh = _chiudi()
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	return mi
