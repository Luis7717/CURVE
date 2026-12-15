# Coppe della festa di fine stagione (Luis 2026-12-15: "il campione che alza la coppa (oro se primo, argento secondo,
# bronzo terzo). Poi man mano che la divisione aumenta la coppa diventa più bella ed elaborata", "per la Champions la
# coppa è la stessa della Champions League, falla simile"). Tutte fatte a codice (profilo girato attorno all'asse +
# manici a tubo), disegno originale, poche centinaia di triangoli: vanno bene sul renderer Mobile dell'iPhone.
#   livello 0 = Terza Divisione: calice piccolo, due manici sottili
#   livello 1 = Seconda: base a gradini, fascia sulla coppa, manici più grandi
#   livello 2 = Prima: alta, base a due piani, anelli, coperchio con la punta, manici a ricciolo
#   Champions: grande coppa d'argento ovale con due manici enormi ad anello dal bordo al fusto e base scura con fascia;
#              forma ispirata alla coppa vera, disegno nostro, niente loghi né scritte
# Misure in metri del modello (la coppa si appende al corpo della figura, scala 1). L'origine è al centro della base;
# `presa(...)` dice dove stanno le mani (mezza distanza tra i manici e altezza).
extends RefCounted

const LATI := 20           # spicchi del profilo girato
const LATI_TUBO := 7
const METALLI := {
	"oro": Color(1.0, 0.76, 0.3),
	"argento": Color(0.86, 0.88, 0.92),
	"bronzo": Color(0.78, 0.47, 0.25),
}
const SCURO := Color(0.08, 0.08, 0.1)

## metallo del posto: 1° oro, 2° argento, 3° bronzo (Champions vinta: argento)
static func metallo(posto: int, champions: bool) -> String:
	if champions:
		return "argento"
	return ["oro", "argento", "bronzo"][clampi(posto, 1, 3) - 1]


## livello della coppa dalla divisione (0 = Prima, 2 = Terza): più alta la divisione, più elaborata
static func livello(div: int) -> int:
	return 2 - clampi(div, 0, 2)


## mani sui manici: Vector2(mezza distanza tra le mani, altezza della presa) in metri della coppa
static func presa(liv: int, champions: bool) -> Vector2:
	if champions:
		return Vector2(0.44, 0.46)
	return [Vector2(0.17, 0.25), Vector2(0.26, 0.38), Vector2(0.33, 0.5)][clampi(liv, 0, 2)]


## altezza della coppa (m)
## raggio della base (m della coppa): alzata sopra la testa la coppa si tiene dalla base, con le due mani
## (coi manici le braccia non arrivano: la base finirebbe sulla faccia del campione)
static func base_r(liv: int, champions: bool) -> float:
	if champions:
		return 0.13
	return [0.08, 0.12, 0.15][clampi(liv, 0, 2)]


static func altezza(liv: int, champions: bool) -> float:
	if champions:
		return 0.74
	return [0.32, 0.48, 0.74][clampi(liv, 0, 2)]


## la coppa: Node3D con le mesh, base al centro dell'origine, manici lungo ±x
static func crea(liv: int, met: String, champions: bool) -> Node3D:
	var n := Node3D.new()
	n.name = "coppa"
	var m := materiale(METALLI.get(met, METALLI.oro))
	if champions:
		_champions(n, m)
	else:
		match clampi(liv, 0, 2):
			0: _terza(n, m)
			1: _seconda(n, m)
			_: _prima(n, m)
	return n


static func materiale(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.metallic = 0.75          # di notte senza riflessi un metallo pieno viene nero
	m.roughness = 0.28
	m.emission_enabled = true
	m.emission = c * 0.22
	m.metallic_specular = 0.8
	m.rim_enabled = true
	m.rim = 0.35
	m.rim_tint = 0.6
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m


# ---------------------------------------------------------------- forme
static func _terza(n: Node3D, m: Material) -> void:
	_metti(n, _giro([Vector2(0, 0), Vector2(0.08, 0), Vector2(0.08, 0.02), Vector2(0.03, 0.05), Vector2(0.022, 0.12),
		Vector2(0.032, 0.15), Vector2(0.07, 0.18), Vector2(0.1, 0.25), Vector2(0.11, 0.32), Vector2(0.1, 0.32),
		Vector2(0.0, 0.2)]), m)
	for s in [-1.0, 1.0]:
		_metti(n, _tubo(_curva([Vector3(0.1 * s, 0.3, 0), Vector3(0.17 * s, 0.3, 0), Vector3(0.17 * s, 0.2, 0), Vector3(0.07 * s, 0.19, 0)], 10), 0.008), m)


static func _seconda(n: Node3D, m: Material) -> void:
	_metti(n, _giro([Vector2(0, 0), Vector2(0.12, 0), Vector2(0.12, 0.03), Vector2(0.1, 0.03), Vector2(0.1, 0.06),
		Vector2(0.08, 0.06), Vector2(0.08, 0.08), Vector2(0.035, 0.11), Vector2(0.05, 0.17), Vector2(0.03, 0.22),
		Vector2(0.09, 0.27), Vector2(0.14, 0.35), Vector2(0.152, 0.36), Vector2(0.142, 0.37), Vector2(0.15, 0.46),
		Vector2(0.158, 0.48), Vector2(0.145, 0.48), Vector2(0.0, 0.33)]), m)
	for s in [-1.0, 1.0]:
		_metti(n, _tubo(_curva([Vector3(0.15 * s, 0.45, 0), Vector3(0.27 * s, 0.45, 0), Vector3(0.25 * s, 0.3, 0), Vector3(0.1 * s, 0.28, 0)], 14), 0.012), m)


static func _prima(n: Node3D, m: Material) -> void:
	_metti(n, _giro([Vector2(0, 0), Vector2(0.15, 0), Vector2(0.15, 0.04), Vector2(0.13, 0.05), Vector2(0.13, 0.09),
		Vector2(0.1, 0.1), Vector2(0.1, 0.14), Vector2(0.06, 0.16), Vector2(0.035, 0.24), Vector2(0.06, 0.27),
		Vector2(0.035, 0.3), Vector2(0.08, 0.34), Vector2(0.16, 0.43), Vector2(0.175, 0.44), Vector2(0.162, 0.45),
		Vector2(0.18, 0.52), Vector2(0.195, 0.53), Vector2(0.182, 0.54), Vector2(0.19, 0.58), Vector2(0.17, 0.6),
		Vector2(0.1, 0.63), Vector2(0.03, 0.66), Vector2(0.02, 0.7), Vector2(0.035, 0.72), Vector2(0.02, 0.74),
		Vector2(0.0, 0.745)]), m)
	for s in [-1.0, 1.0]:
		# manico a ricciolo: esce dal bordo, sale, gira in fuori e scende fino alla pancia della coppa
		_metti(n, _tubo(_curva([Vector3(0.18 * s, 0.55, 0), Vector3(0.33 * s, 0.6, 0), Vector3(0.33 * s, 0.44, 0),
			Vector3(0.24 * s, 0.42, 0), Vector3(0.15 * s, 0.38, 0)], 18), 0.014), m)
		# piccolo ricciolo in cima al manico
		_metti(n, _tubo(_curva([Vector3(0.3 * s, 0.57, 0), Vector3(0.36 * s, 0.62, 0), Vector3(0.36 * s, 0.55, 0)], 8), 0.008), m)


static func _champions(n: Node3D, m: Material) -> void:
	var scuro := StandardMaterial3D.new()
	scuro.albedo_color = SCURO
	scuro.roughness = 0.35
	scuro.metallic = 0.3
	_metti(n, _giro([Vector2(0, 0), Vector2(0.13, 0), Vector2(0.13, 0.1), Vector2(0.11, 0.12), Vector2(0.0, 0.12)]), scuro)
	# fascia d'argento sulla base
	_metti(n, _giro([Vector2(0.133, 0.04), Vector2(0.133, 0.07)]), m)
	# fusto e coppa ovale (più larga ai lati, dove stanno i manici)
	_metti(n, _giro([Vector2(0.06, 0.12), Vector2(0.05, 0.14), Vector2(0.035, 0.22), Vector2(0.05, 0.28),
		Vector2(0.1, 0.32), Vector2(0.16, 0.42), Vector2(0.19, 0.55), Vector2(0.2, 0.64), Vector2(0.185, 0.64),
		Vector2(0.0, 0.42)], 1.0, 0.8), m)
	for s in [-1.0, 1.0]:
		# "orecchie grandi": anello che parte dal bordo, si allarga molto in fuori e torna al fusto
		_metti(n, _tubo(_curva([Vector3(0.19 * s, 0.62, 0), Vector3(0.42 * s, 0.66, 0), Vector3(0.46 * s, 0.36, 0),
			Vector3(0.2 * s, 0.24, 0), Vector3(0.05 * s, 0.25, 0)], 22), 0.018), m)


# ---------------------------------------------------------------- mesh
static func _metti(n: Node3D, mesh: Mesh, m: Material) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = m
	n.add_child(mi)


## profilo (r, y) girato attorno all'asse y; sx, sz = coppa ovale
static func _giro(prof: Array, sx: float = 1.0, sz: float = 1.0) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for p: Vector2 in prof:
		for j in LATI + 1:
			var a := TAU * j / LATI
			st.add_vertex(Vector3(cos(a) * p.x * sx, p.y, sin(a) * p.x * sz))
	var w := LATI + 1
	for i in prof.size() - 1:
		for j in LATI:
			var a := i * w + j
			var b := a + w
			st.add_index(a)
			st.add_index(b)
			st.add_index(a + 1)
			st.add_index(a + 1)
			st.add_index(b)
			st.add_index(b + 1)
	st.generate_normals()
	return st.commit()


## tubo di raggio r lungo i punti
static func _tubo(pts: Array, r: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var k := pts.size()
	for i in k:
		var t: Vector3 = (pts[mini(i + 1, k - 1)] as Vector3) - (pts[maxi(i - 1, 0)] as Vector3)
		t = t.normalized()
		var su := Vector3(0, 0, 1) if absf(t.z) < 0.9 else Vector3(0, 1, 0)
		var lato := t.cross(su).normalized()
		var su2 := lato.cross(t).normalized()
		for j in LATI_TUBO + 1:
			var a := TAU * j / LATI_TUBO
			st.add_vertex(pts[i] + (lato * cos(a) + su2 * sin(a)) * r)
	var w := LATI_TUBO + 1
	for i in k - 1:
		for j in LATI_TUBO:
			var a := i * w + j
			var b := a + w
			st.add_index(a)
			st.add_index(b)
			st.add_index(a + 1)
			st.add_index(a + 1)
			st.add_index(b)
			st.add_index(b + 1)
	st.generate_normals()
	return st.commit()


## curva liscia (Catmull-Rom) che passa per i punti di controllo, n punti in tutto
static func _curva(c: Array, n: int) -> Array:
	var out: Array = []
	var seg := c.size() - 1
	for i in n:
		var u := float(i) / (n - 1) * seg
		var s := mini(int(u), seg - 1)
		var f := u - s
		var p0: Vector3 = c[maxi(s - 1, 0)]
		var p1: Vector3 = c[s]
		var p2: Vector3 = c[s + 1]
		var p3: Vector3 = c[mini(s + 2, seg)]
		out.append(0.5 * (2.0 * p1 + (p2 - p0) * f + (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * f * f + (3.0 * p1 - p0 - 3.0 * p2 + p3) * f * f * f))
	return out
