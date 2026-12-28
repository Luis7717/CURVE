# Ciocche 3D dei capelli viste da vicino (Luis 2026-12-28, "sistema sti capelli una volta per tutte"): pezzi solidi con
# la punta, appoggiati sulla calotta di capelli.gd e pettinati secondo il taglio. Prima erano strati bucherellati
# (pelliccia): da vicino il contorno era fatto di pixel e si vedeva lo sfondo tra capelli e orecchie.
# Coordinate locali della testa in raggi (come capelli.gd): x destra, y su, z avanti.
extends RefCounted

# n = ciocche provate su tutta la sfera, l = lunghezza, w = mezza larghezza, h = spessore, su = quanto si alzano
const TAGLI := {
	2: {"tipo": "pettine", "n": 2600, "l": 0.24, "w": 0.026, "h": 0.024, "su": 0.012, "dir": Vector3(0.1, -0.25, 1.0), "caso": 0.45},
	3: {"tipo": "dritti", "n": 2000, "l": 0.13, "w": 0.036, "h": 0.034, "caso": 0.25},
	4: {"tipo": "pettine", "n": 1300, "l": 0.46, "w": 0.045, "h": 0.042, "su": 0.045, "dir": Vector3(0.25, 0.35, -1.0), "caso": 0.2},
	5: {"tipo": "pettine", "n": 1300, "l": 0.44, "w": 0.044, "h": 0.038, "su": 0.03, "dir": Vector3(1.0, -0.1, 0.25), "caso": 0.15},
	6: {"tipo": "cresta"},
	7: {"tipo": "dritti", "n": 900, "l": 0.24, "w": 0.055, "h": 0.05, "caso": 0.6},
	8: {"tipo": "ricci", "n": 900, "r": 0.08, "w": 0.032, "h": 0.045},
	9: {"tipo": "ricci", "n": 1150, "r": 0.066, "w": 0.028, "h": 0.04},
	10: {"tipo": "giu", "n": 520, "l": 0.5, "w": 0.075, "h": 0.045, "su": 0.02},
	11: {"tipo": "giu", "n": 520, "l": 0.5, "w": 0.08, "h": 0.05, "su": 0.025},
	12: {"tipo": "pettine", "n": 900, "l": 0.5, "w": 0.045, "h": 0.035, "su": 0.008, "verso": Vector3(0.0, 0.25, -1.05), "caso": 0.06},
	13: {"tipo": "pettine", "n": 900, "l": 0.5, "w": 0.045, "h": 0.035, "su": 0.008, "verso": Vector3(0.0, 0.85, -0.75), "caso": 0.06},
	14: {"tipo": "trecce", "n": 26, "r": 0.075},
	15: {"tipo": "giu", "n": 560, "l": 0.55, "w": 0.065, "h": 0.045, "su": 0.02},
	16: {"tipo": "pettine", "n": 1400, "l": 0.48, "w": 0.042, "h": 0.036, "su": 0.02, "dir": Vector3(0.0, 0.2, -1.0), "caso": 0.12},
}
const SOTTO := 0.02           # i lati della ciocca entrano di tanto nella calotta: niente fessure
const SFUMA_MAX := 0.45       # nei tagli sfumati ai lati le ciocche si fermano qui

var C: GDScript               # capelli.gd (chi chiama lo passa: niente riferimenti incrociati)
var taglio := 0
var st := {}
var c := {}
var rng := RandomNumberGenerator.new()
var v := PackedVector3Array()
var n := PackedVector3Array()
var uv := PackedVector2Array()
var col := PackedColorArray()
var ind := PackedInt32Array()


## file della mesh già pronta: costruirla al momento costa fino a 0,1 s sul PC
static func percorso(t: int) -> String:
	return "res://assets/models/ciocche/ciocche_%02d.res" % t


static func ha(t: int) -> bool:
	return TAGLI.has(t)


func costruisci(capelli: GDScript, t: int) -> ArrayMesh:
	C = capelli
	taglio = t
	st = C.HAIR[t]
	c = TAGLI[t]
	rng.seed = 1000 + t
	match c.tipo:
		"cresta": _cresta()
		"trecce": _trecce()
		_: _sparse()
	if st.get("extra", "") == "tail":
		_coda()
	elif st.get("extra", "") == "bun":
		_crocchia()
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	for i in v.size():
		v[i] = C.mondo(v[i])
		n[i] = (C.testa.right * n[i].x + C.testa.up * n[i].y + C.testa.fwd * n[i].z).normalized()
	a[Mesh.ARRAY_VERTEX] = v
	a[Mesh.ARRAY_NORMAL] = n
	a[Mesh.ARRAY_TEX_UV] = uv
	a[Mesh.ARRAY_COLOR] = col
	a[Mesh.ARRAY_INDEX] = ind
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES)
	return m


func _caso(k: float) -> float:
	return rng.randf_range(-k, k)


# ---------------------------------------------------------------- la calotta
func _punto(az: float, vv: float) -> Vector3:
	var l: float = C.prof(az, st.line)
	return C._shell_point(taglio, st, l + (90.0 - l) * vv, az, clampf(vv, 0.0, 1.0))


# (giro, altezza 0 attaccatura .. 1 cima) del punto p
func _dove(p: Vector3) -> Vector2:
	var az := rad_to_deg(atan2(p.x, p.z))
	var l: float = C.prof(az, st.line)
	return Vector2(az, (rad_to_deg(atan2(p.y, Vector2(p.x, p.z).length())) - l) / (90.0 - l))


# quanto la sfumatura ai lati ha già accorciato i capelli (come fade_cute di divisa.gdshader)
func _sfuma(az: float, vv: float) -> float:
	if not taglio in C.STRETTI:
		return 0.0
	return smoothstep(40.0, 80.0, absf(az)) * (1.0 - smoothstep(0.0, 0.58, vv))


func _sparse() -> void:
	var tot: int = c.n
	for i in tot:   # punti sparsi in modo regolare sulla sfera
		var y := 1.0 - 2.0 * (i + 0.5) / tot
		var r := sqrt(1.0 - y * y)
		var a := i * 2.399963 + _caso(0.05)
		var d := _dove(Vector3(cos(a) * r, y + _caso(0.02), sin(a) * r))
		if d.y < 0.012 or d.y > 1.0:
			continue
		var f := _sfuma(d.x, d.y)
		if f > SFUMA_MAX:
			continue
		var k := (1.0 - f) * lerpf(0.75, 1.0, smoothstep(0.0, 0.16, d.y)) * rng.randf_range(0.8, 1.2)
		match c.tipo:
			"pettine": _pettine(d, k)
			"dritti": _dritta(d, k)
			"giu": _giu(d, k)
			"ricci": _riccio(d, k)


# segue la calotta nella direzione in cui è pettinato il taglio
func _pettine(d: Vector2, k: float) -> void:
	var p := _punto(d.x, d.y)
	var L: Vector3 = C.dir_l(C.prof(d.x, st.line) + (90.0 - C.prof(d.x, st.line)) * d.y, d.x)
	var via := Vector3(_caso(1.0), _caso(1.0), _caso(1.0)) * float(c.caso)
	var pts: Array[Vector3] = []
	var nn: Array[Vector3] = []
	var seg := 6
	for s in seg + 1:
		var q := L
		var t := float(s) / seg
		pts.append(p + q * float(c.su) * k * sin(PI * minf(1.0, t * 1.15)))
		nn.append(q)
		var dir: Vector3 = ((c.verso as Vector3) - p).normalized() if c.has("verso") else (c.dir as Vector3)
		if taglio == 5 and p.x < -0.35:
			dir = Vector3(-0.6, -0.8, 0.0)   # dall'altra parte della riga scendono
		elif not c.has("verso") and absf(p.x) > 0.62:
			dir += Vector3(0.0, -0.9, 0.0) * smoothstep(0.62, 0.9, absf(p.x))
		dir += via
		var tg := (dir - q * dir.dot(q)).normalized()
		L = (L + tg * float(c.l) * k / seg / maxf(0.8, p.length())).normalized()
		var dd := _dove(L)
		if dd.y < 0.0:
			p = L * (_punto(dd.x, 0.0).length() + 0.015)   # oltre l'attaccatura: solo la punta, sulla pelle
			if dd.y < -0.05:
				break
		else:
			p = _punto(dd.x, minf(dd.y, 1.0))
	_ciocca(pts, nn, float(c.w) * k, float(c.h) * k)


# spazzola e punte: dritte in fuori e in su
func _dritta(d: Vector2, k: float) -> void:
	var p := _punto(d.x, d.y)
	var q := p.normalized()
	var via := (q * 0.8 + Vector3.UP * 0.7 + Vector3(_caso(1.0), _caso(0.5), _caso(1.0)) * float(c.caso)).normalized()
	var lato := q.cross(via + Vector3(0.013, 0.0, 0.021)).normalized()
	var gira := rng.randf() * TAU
	var fronte := via.cross(lato).normalized().rotated(via, gira)
	var pts: Array[Vector3] = []
	var nn: Array[Vector3] = []
	for s in 4:
		var t := s / 3.0
		pts.append(p - q * 0.03 + via * float(c.l) * k * t + fronte * 0.03 * t * t)
		nn.append(fronte)
	_ciocca(pts, nn, float(c.w) * k, float(c.h) * k, true)


# caschetto, lunghi, frangia: scendono dalla cima fino a passare il bordo
func _giu(d: Vector2, k: float) -> void:
	var pts: Array[Vector3] = []
	var nn: Array[Vector3] = []
	var seg := 12
	var onda := rng.randf() * TAU
	var fine := maxf(d.y - float(c.l) * k, -0.03 - rng.randf() * 0.05)
	for s in seg + 1:
		var t := float(s) / seg
		var vv := lerpf(d.y, fine, t)
		var az := d.x + sin(onda + t * 3.0) * 2.2
		var p := _punto(az, maxf(vv, 0.0))
		if vv < 0.0:
			p.y += vv * 1.6
		var q := Vector3(p.x, p.y * (0.15 if st.has("hang") else 1.0) if p.y < 0.2 else p.y, p.z).normalized()
		pts.append(p + q * float(c.su) * sin(PI * lerpf(0.4, 1.0, t)))
		nn.append(q)
	_ciocca(pts, nn, float(c.w) * k, float(c.h) * k)


# ricciolo: un anello quasi chiuso che si alza
func _riccio(d: Vector2, k: float) -> void:
	var p := _punto(d.x, d.y)
	var q := (p.normalized() + Vector3(_caso(0.45), _caso(0.45), _caso(0.45))).normalized()
	var a := q.cross(Vector3(0.31, 0.9, 0.2)).normalized()
	var b := q.cross(a)
	var r := float(c.r) * k
	var a0 := rng.randf() * TAU
	var verso := 1.0 if rng.randf() < 0.5 else -1.0
	var pts: Array[Vector3] = []
	var nn: Array[Vector3] = []
	var seg := 9
	for s in seg + 1:
		var t := float(s) / seg
		var an := a0 + verso * t * 5.4
		var fuori := a * cos(an) + b * sin(an)
		pts.append(p + fuori * r * (1.0 - 0.35 * t) + q * (0.075 * t * k - 0.005))
		nn.append((q + fuori * 0.55).normalized())
	_ciocca(pts, nn, float(c.w) * k, float(c.h) * k)


# ---------------------------------------------------------------- cresta, trecce, coda, crocchia
func _cresta() -> void:
	for i in 230:
		var ph := lerpf(C.STRIP_FROM + 2.0, C.STRIP_TO - 2.0, (i + 0.5) / 230.0)
		var x := _caso(0.8)
		var w := deg_to_rad(x * float(C.STRIP_W))
		var L := Vector3(sin(w), sin(deg_to_rad(ph)) * cos(w), cos(deg_to_rad(ph)) * cos(w))
		var pr := pow(maxf(0.0, cos(x * PI / 2.0)), 0.55)
		var h: float = (0.08 + 0.3 * C._sm(34, 75, ph) * C._sm(200, 125, ph)) * pr
		var p := L * (float(C.base(L)) + h * 0.45)
		var via := (L + Vector3(_caso(0.12) + x * 0.15, 0.0, -0.25 + _caso(0.15))).normalized()
		var fronte := via.cross(Vector3(0, 0, 1) if absf(via.z) < 0.8 else Vector3.UP).normalized().rotated(via, rng.randf() * TAU)
		var pts: Array[Vector3] = []
		var nn: Array[Vector3] = []
		for s in 4:
			pts.append(p + via * (h * 0.62 + 0.09) * s / 3.0)
			nn.append(fronte)
		_ciocca(pts, nn, 0.055, 0.045, true)


func _trecce() -> void:
	var giri: int = c.n
	for i in giri:
		var az := -180.0 + 360.0 * (i + 0.5) / giri
		_treccia(az, float(c.r))


# treccina: tubo che segue la calotta e poi cade, coi nodi della treccia
func _treccia(az: float, r0: float) -> void:
	var anelli := 34
	var lati := 6
	var da := v.size()
	var tono := rng.randf()
	var fine := -0.02 - rng.randf() * 0.06
	var prima := Vector3.ZERO
	for s in anelli + 1:
		var t := float(s) / anelli
		var vv := lerpf(0.93, fine, t)
		var p := _punto(az, maxf(vv, 0.0))
		if vv < 0.0:
			p.y += vv * 1.6
		var q := Vector3(p.x, p.y * 0.2 if p.y < 0.2 else p.y, p.z).normalized()
		var dopo := _punto(az, maxf(vv - 0.02, 0.0)) - p
		var tg := dopo.normalized() if dopo.length() > 1e-4 else prima
		prima = tg
		var lato := tg.cross(q).normalized()
		# larga quanto lo spazio: in cima si stringono, in fondo restano tonde
		var spazio := Vector2(p.x, p.z).length() * PI / float(c.n) * 1.12
		var r := minf(r0, spazio) * (1.0 - 0.75 * smoothstep(0.93, 1.0, t))
		var nodo := t * 17.0
		var ziz := 1.0 if int(nodo) % 2 == 0 else -1.0
		var gonfio := sin(PI * fposmod(nodo, 1.0))
		var cen := p + q * r * 0.55 + lato * ziz * r * 0.22 * gonfio
		for j in lati:
			var an := TAU * j / lati
			var fuori := lato * cos(an) + q * sin(an)
			_vert(cen + fuori * r * (0.72 + 0.32 * gonfio), fuori, Vector2(float(j) / lati, 0.25 + 0.6 * gonfio), tono * 0.4 + 0.3)
	for s in anelli:
		for j in lati:
			var x := da + s * lati + j
			var y := da + s * lati + (j + 1) % lati
			_tri(x, y, y + lati)
			_tri(x, y + lati, x + lati)


func _coda() -> void:
	for i in 46:
		var a := TAU * i / 46.0 * 5.0 + _caso(0.2)
		var t0 := rng.randf_range(0.14, 0.62)
		var t1 := minf(1.02, t0 + rng.randf_range(0.35, 0.5))
		var pts: Array[Vector3] = []
		var nn: Array[Vector3] = []
		for s in 7:
			var x: Array = C.punto_coda(lerpf(t0, t1, s / 6.0), a)
			pts.append((x[0] as Vector3) + (x[1] as Vector3) * 0.015)
			nn.append(x[1])
		_ciocca(pts, nn, 0.06, 0.045)


func _crocchia() -> void:
	for i in 54:
		var a := TAU * i / 54.0 * 7.0 + _caso(0.2)
		var t0 := rng.randf_range(0.36, 0.72)
		var pts: Array[Vector3] = []
		var nn: Array[Vector3] = []
		for s in 7:
			var t := s / 6.0
			var x: Array = C.punto_crocchia(t0 + 0.2 * t, a + t * 1.9)   # avvolta attorno
			pts.append((x[0] as Vector3) + (x[1] as Vector3) * 0.01)
			nn.append(x[1])
		_ciocca(pts, nn, 0.055, 0.045)


# ---------------------------------------------------------------- geometria
# ciocca a punta lungo i punti: sezione a tetto (lato, colmo, lato); piena = larga alla radice (capelli dritti)
func _ciocca(p: Array[Vector3], q: Array[Vector3], w: float, h: float, piena := false) -> void:
	var m := p.size()
	if m < 3:
		return
	var da := v.size()
	var tono := rng.randf()
	for s in m:
		var t := float(s) / (m - 1)
		var tg := (p[mini(s + 1, m - 1)] - p[maxi(s - 1, 0)]).normalized()
		var lato := tg.cross(q[s]).normalized()
		var su := lato.cross(tg).normalized()
		# la radice nasce stretta e da sotto la calotta: niente estremità tagliate in vista
		var k := (1.0 - t * t) if piena else sin(PI * pow(t, 0.72))
		k = maxf(k, 0.02)
		var base := p[s] - (Vector3.ZERO if piena else su * 0.035 * maxf(0.0, 1.0 - t * 5.0))
		var giu := 0.0 if piena else SOTTO * k
		if piena:
			t = lerpf(0.32, 1.0, t)   # niente radice scura: spuntano già dalla calotta
		_vert(base - lato * w * k - su * giu, (su * 0.55 - lato).normalized(), Vector2(0.0, t), tono)
		_vert(base + su * h * k, su, Vector2(0.5, t), tono)
		_vert(base + lato * w * k - su * giu, (su * 0.55 + lato).normalized(), Vector2(1.0, t), tono)
	for s in m - 1:
		for j in 2:
			var x := da + s * 3 + j
			_tri(x, x + 1, x + 4)
			_tri(x, x + 4, x + 3)


func _vert(p: Vector3, q: Vector3, t: Vector2, tono: float) -> void:
	v.append(p)
	n.append(q)
	uv.append(t)
	col.append(Color(float(taglio) / 32.0, tono, clampf((p.y + 1.0) * 0.5, 0.0, 1.0)))


# triangolo col fronte (senso orario) dalla parte delle normali
func _tri(a: int, b: int, d: int) -> void:
	if (v[b] - v[a]).cross(v[d] - v[a]).dot(n[a] + n[b] + n[d]) > 0.0:
		ind.append_array([a, d, b])
	else:
		ind.append_array([a, b, d])
