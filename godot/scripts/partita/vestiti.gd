# PROVA (Luis 2026-12-28, "migliorare l'aspetto vero e proprio dei giocatori"): maglia e calzoncini come pezzi 3D
# staccati dal corpo invece che dipinti sulla pelle, su un corpo più asciutto. Spento di base: si accende con --vestiti.
# Si parte dalla mesh di Giocatore (posa di riposo a T, stesse ossa e stessi pesi: clip, IK e coreografie restano):
#   1. corpo più asciutto (asciuga): braccia, spalle, cosce;
#   2. la pelle coperta si toglie (non può bucare la stoffa e non costa), resta solo vicino agli orli;
#   3. la stoffa nasce dalla superficie del corpo suddivisa e levigata, cade dritta dal petto (non segue la vita né
#      gli addominali), maniche e gambe diventano tubi larghi con le pieghe;
#   4. orli tagliati netti e con lo spessore; colletto girocollo rialzato.
# Tutto si calcola una volta al caricamento: a schermo costa solo i triangoli in più.
# Lo shader (divisa.gdshader) riconosce la stoffa da CUSTOM2: y = 1 maglia, 2 calzoncini, 3 colletto; z = distanza
# dallo scollo (o dalla vita), w = distanza dall'orlo (m).
extends RefCounted

const MAGLIA := 1.0
const CALZONI := 2.0
const COLLETTO := 3.0

# ---- tagli (m, posa di riposo)
const MAGLIA_ORLO_Y := 0.925         # (0,885 nella prima prova: "un po' troppo lunga", Luis 2026-12-28)
const MANICA_X := 0.375
const COLLO_C := Vector2(0.0, -0.028)     # centro dello scollo (x, z)
const COLLO_R := Vector2(0.083, 0.088)    # semiassi
const COLLO_PIANO := Vector3(1.525, -0.11, 0.55)   # altezza dietro, z dietro, pendenza verso davanti
const CALZ_VITA_Y := 0.975                # la vita sta sotto la maglia
const CALZ_ORLO_Y := 0.625
# ---- stoffa
const LISCIA_PASSI := 14
const GIOCO_MAGLIA := 0.013               # stacco dal corpo levigato
const GIOCO_CALZ := 0.005
const CADUTA := 0.1                       # quanto la maglia rientra sotto il petto (m per m)
const ORLO_SVASO := 0.017
const MANICA_R := Vector2(0.066, 0.079)   # raggio della manica: alla spalla, in fondo
const GAMBA_SVASO := 0.075                # i calzoncini si allargano scendendo (m per m)
const PIEGHE_MAGLIA := 0.008
const PIEGHE_CALZ := 0.008
const MARGINE_PELLE := 0.05               # pelle che resta sotto la stoffa vicino agli orli
const PELLE_GIU := 0.022
const MARGINE_GAMBA := 0.11
const SPESSORE := 0.005
const INTERNO := 0.13                     # fin qui dall'orlo si vede l'interno della stoffa (facce al rovescio)
const COLLETTO_ALTO := 0.013

const ANG := 72
const RIGA := 0.01                        # passo delle tabelle dei raggi (m)
const BRACCIO := Vector2(1.4705, -0.069)  # asse del braccio (y, z)
const BUSTO_Z := -0.005
const GAMBA := Vector2(0.114, -0.04)      # asse della gamba (|x|, z)

static var _forzati := false
static var _mesh: ArrayMesh


static func attivi() -> bool:
	return _forzati or OS.get_cmdline_user_args().has("--vestiti")


static func forza(si: bool) -> void:
	_forzati = si


static func libera() -> void:
	_mesh = null


static func mesh(base: ArrayMesh) -> ArrayMesh:
	if _mesh == null:
		_mesh = costruisci(base)
	return _mesh


## corpo da calciatore: braccia e spalle meno gonfie, cosce e polpacci un filo più sottili (le ossa non si spostano)
static func asciuga(p: Vector3) -> Vector3:
	var ax := absf(p.x)
	var q := p
	if p.y > 1.4 and ax > 0.1:   # spalle meno alte e quadrate
		q.y -= 0.014 * smoothstep(0.1, 0.2, ax) * (1.0 - smoothstep(0.26, 0.36, ax)) * smoothstep(1.4, 1.5, p.y)
		p = q
	if p.y > 1.3 and ax > 0.2:
		var k := lerpf(0.87, 0.9, smoothstep(0.4, 0.5, ax))
		k = lerpf(k, 1.0, smoothstep(0.62, 0.68, ax))
		k = lerpf(1.0, k, smoothstep(0.2, 0.27, ax))
		q.y = BRACCIO.x + (p.y - BRACCIO.x) * k
		q.z = BRACCIO.y + (p.z - BRACCIO.y) * k
	elif p.y < 0.86 and p.y > 0.16:
		var k := lerpf(1.0, 0.94, smoothstep(0.86, 0.74, p.y) * smoothstep(0.16, 0.28, p.y))
		q.x = signf(p.x) * (GAMBA.x + (ax - GAMBA.x) * k)
		q.z = GAMBA.y + (p.z - GAMBA.y) * k
	return q


# distanze dai bordi della maglia: x = scollo, y = orlo o fine manica (> 0 dentro)
static func _bordi_maglia(p: Vector3) -> Vector2:
	var e := Vector2((p.x - COLLO_C.x) / COLLO_R.x, (p.z - COLLO_C.y) / COLLO_R.y)
	var collo := 0.2
	if p.y > 1.36:
		# dentro l'ellisse E sopra un piano inclinato (dietro alto, davanti più basso): scollo tondo, niente punta
		var piano := COLLO_PIANO.x - (p.z - COLLO_PIANO.y) * COLLO_PIANO.z - p.y
		var x := (e.length() - 1.0) * COLLO_R.x
		var h := maxf(0.02 - absf(x - piano), 0.0) / 0.02
		collo = maxf(x, piano) + h * h * 0.005
	return Vector2(collo, minf(p.y - MAGLIA_ORLO_Y, MANICA_X - absf(p.x)))


static func _bordi_calz(p: Vector3) -> Vector2:
	if p.y > 1.15:
		return Vector2(-1.0, -1.0)
	return Vector2(CALZ_VITA_Y - p.y, p.y - CALZ_ORLO_Y)


class Stoffa:
	var p := PackedVector3Array()
	var w: Array[PackedFloat32Array] = []   # pesi per osso, densi
	var b := PackedVector2Array()           # distanze dai bordi
	var t := PackedInt32Array()


static func costruisci(base: ArrayMesh) -> ArrayMesh:
	var a := base.surface_get_arrays(0)
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var nn: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
	var idx: PackedInt32Array = a[Mesh.ARRAY_INDEX]
	for i in v.size():
		v[i] = asciuga(v[i])
	var maglia := _pezzo(a, v, nn, true)
	var calz := _pezzo(a, v, nn, false)
	_drappeggia_maglia(maglia)
	_drappeggia_calzoni(calz)
	# pelle che resta
	var tieni := PackedInt32Array()
	var c0: PackedFloat32Array = a[Mesh.ARRAY_CUSTOM0]
	for t in range(0, idx.size(), 3):
		var coperto := true
		for k in 3:
			var p := v[idx[t + k]]
			var m := _bordi_maglia(p)
			var c := _bordi_calz(p)
			var in_maglia := m.x > 0.03 and m.y > MARGINE_PELLE and p.y > 0.8
			var in_calz := c.x > -0.02 and c.y > MARGINE_GAMBA
			if c0[idx[t + k] * 4 + 3] > 0.5 or not (in_maglia or in_calz):
				coperto = false
				break
		if not coperto:
			tieni.append_array([idx[t], idx[t + 1], idx[t + 2]])
	# la pelle rimasta sotto gli orli si ritira: i triangoli grandi del corpo non bucano la stoffa
	for i in v.size():
		if c0[i * 4 + 3] > 0.5:
			continue
		var m := _bordi_maglia(v[i])
		var c := _bordi_calz(v[i])
		var sotto := maxf(minf(m.x, m.y), minf(c.x + 0.05, c.y))
		v[i] -= nn[i] * PELLE_GIU * smoothstep(0.0, 0.06, sotto)
	a[Mesh.ARRAY_VERTEX] = v
	return _unisci(a, tieni, [[maglia, MAGLIA], [calz, CALZONI]])


# ---------------------------------------------------------------- dalla pelle alla stoffa
static func _pezzo(a: Array, v: PackedVector3Array, _n: PackedVector3Array, e_maglia: bool) -> Stoffa:
	var idx: PackedInt32Array = a[Mesh.ARRAY_INDEX]
	var bi: PackedInt32Array = a[Mesh.ARRAY_BONES]
	var bw: PackedFloat32Array = a[Mesh.ARRAY_WEIGHTS]
	var per := bi.size() / v.size()
	var nossa := 0
	for x in bi:
		nossa = maxi(nossa, x + 1)
	var s := Stoffa.new()
	var mappa := {}
	var c0: PackedFloat32Array = a[Mesh.ARRAY_CUSTOM0]
	var bordi := func(p: Vector3) -> Vector2: return _bordi_maglia(p) if e_maglia else _bordi_calz(p)
	for t in range(0, idx.size(), 3):
		if c0[idx[t] * 4 + 3] + c0[idx[t + 1] * 4 + 3] + c0[idx[t + 2] * 4 + 3] > 2.5:
			continue   # testa
		var dentro := false
		for k in 3:
			var bb: Vector2 = bordi.call(v[idx[t + k]])
			if minf(bb.x, bb.y) > -0.16:   # un margine fuori: la levigatura non accorcia gli orli
				dentro = true
		if not dentro:
			continue
		for k in 3:
			var i := idx[t + k]
			var c := Vector3i((v[i] * 10000.0).round())
			if not mappa.has(c):
				mappa[c] = s.p.size()
				s.p.append(v[i])
				var pesi := PackedFloat32Array()
				pesi.resize(nossa)
				for j in per:
					pesi[bi[i * per + j]] += bw[i * per + j]
				s.w.append(pesi)
			s.t.append(mappa[c])
	_suddividi(s)
	var pelle := s.p.duplicate()
	var np := _normali(s)
	_leviga(s, LISCIA_PASSI)
	# vicino a scollo e orli la stoffa sta sempre fuori dalla pelle (lì sotto la pelle c'è ancora)
	for i in s.p.size():
		var bb: Vector2 = bordi.call(s.p[i])
		var k := 1.0 - smoothstep(0.03, 0.09, bb.x if e_maglia else bb.y)
		var fuori := (s.p[i] - pelle[i]).dot(np[i])
		s.p[i] += np[i] * maxf(0.0, 0.004 - fuori) * k
	_leviga_poco(s, 2)
	for i in s.p.size():
		s.b.append(bordi.call(s.p[i]))
	_taglia(s)
	return s


static func _suddividi(s: Stoffa) -> void:
	var meta := {}
	var t2 := PackedInt32Array()
	for t in range(0, s.t.size(), 3):
		var m: Array[int] = []
		for k in 3:
			var x := s.t[t + k]
			var y := s.t[t + (k + 1) % 3]
			var c := Vector2i(mini(x, y), maxi(x, y))
			if not meta.has(c):
				meta[c] = s.p.size()
				s.p.append((s.p[x] + s.p[y]) * 0.5)
				s.w.append(_mescola(s.w[x], s.w[y], 0.5))
			m.append(meta[c])
		t2.append_array([s.t[t], m[0], m[2], m[0], s.t[t + 1], m[1], m[2], m[1], s.t[t + 2], m[0], m[1], m[2]])
	s.t = t2


static func _mescola(x: PackedFloat32Array, y: PackedFloat32Array, k: float) -> PackedFloat32Array:
	var o := x.duplicate()
	for i in o.size():
		o[i] = lerpf(x[i], y[i], k)
	return o


static func _vicini(s: Stoffa) -> Array[PackedInt32Array]:
	var vic: Array[PackedInt32Array] = []
	for i in s.p.size():
		vic.append(PackedInt32Array())
	for t in range(0, s.t.size(), 3):
		for k in 3:
			var x := s.t[t + k]
			var y := s.t[t + (k + 1) % 3]
			if not vic[x].has(y):
				vic[x].append(y)
			if not vic[y].has(x):
				vic[y].append(x)
	return vic


static func _leviga_poco(s: Stoffa, passi: int) -> void:
	var vic := _vicini(s)
	for passo in passi:
		var q := s.p.duplicate()
		for i in q.size():
			var m := Vector3.ZERO
			for j in vic[i]:
				m += s.p[j]
			q[i] = s.p[i].lerp(m / maxf(1.0, vic[i].size()), 0.5)
		s.p = q


static func _leviga(s: Stoffa, passi: int) -> void:
	_leviga_poco(s, passi)
	var vic := _vicini(s)
	for passo in 3:   # anche i pesi: la stoffa si piega più dolce della pelle
		var w2: Array[PackedFloat32Array] = []
		for i in s.w.size():
			var o := s.w[i].duplicate()
			for j in vic[i]:
				var wj := s.w[j]
				for k in o.size():
					o[k] += wj[k]
			for k in o.size():
				o[k] /= 1.0 + vic[i].size()
			w2.append(o)
		s.w = w2


# taglia i triangoli dove una delle due distanze passa per zero
static func _taglia(s: Stoffa) -> void:
	for asse in 2:
		var nuovi := {}
		var t2 := PackedInt32Array()
		for t in range(0, s.t.size(), 3):
			var poli := PackedInt32Array()
			for k in 3:
				var x := s.t[t + k]
				var y := s.t[t + (k + 1) % 3]
				var dx := s.b[x][asse]
				var dy := s.b[y][asse]
				if dx >= 0.0:
					poli.append(x)
				if (dx >= 0.0) != (dy >= 0.0):
					var c := Vector2i(mini(x, y), maxi(x, y))
					if not nuovi.has(c):
						var k2 := s.b[c.x][asse] / (s.b[c.x][asse] - s.b[c.y][asse])
						nuovi[c] = s.p.size()
						s.p.append(s.p[c.x].lerp(s.p[c.y], k2))
						s.w.append(_mescola(s.w[c.x], s.w[c.y], k2))
						var bb := s.b[c.x].lerp(s.b[c.y], k2)
						bb[asse] = 0.0
						s.b.append(bb)
					poli.append(nuovi[c])
			for k in range(1, poli.size() - 1):
				t2.append_array([poli[0], poli[k], poli[k + 1]])
		s.t = t2


# ---------------------------------------------------------------- caduta della stoffa
# raggio del corpo per direzione e altezza attorno a un asse verticale (campioni sui triangoli)
static func _raggi(s: Stoffa, asse: Vector2, y0: float, y1: float, lato: float) -> Array[PackedFloat32Array]:
	var righe := int(ceil((y1 - y0) / RIGA)) + 1
	var r: Array[PackedFloat32Array] = []
	for i in righe:
		var x := PackedFloat32Array()
		x.resize(ANG)
		r.append(x)
	const N := 8
	for t in range(0, s.t.size(), 3):
		var pa := s.p[s.t[t]]
		var pb := s.p[s.t[t + 1]]
		var pc := s.p[s.t[t + 2]]
		if minf(pa.y, minf(pb.y, pc.y)) > y1 or maxf(pa.y, maxf(pb.y, pc.y)) < y0:
			continue
		if lato != 0.0 and (pa.x + pb.x + pc.x) * lato < 0.0:
			continue
		for i in N + 1:
			for j in N + 1 - i:
				var p := pa + (pb - pa) * (float(i) / N) + (pc - pa) * (float(j) / N)
				if lato == 0.0 and absf(p.x) > 0.2:
					continue   # busto: le braccia no
				var riga := roundi((p.y - y0) / RIGA)
				if riga < 0 or riga >= righe:
					continue
				var d := Vector2(p.x, p.z) - asse
				var k := posmod(roundi(d.angle() / TAU * ANG), ANG)
				r[riga][k] = maxf(r[riga][k], d.length())
	return r


static func _liscia_giro(x: PackedFloat32Array, passi: int) -> PackedFloat32Array:
	for p in passi:
		var o := x.duplicate()
		for k in ANG:
			o[k] = (x[posmod(k - 1, ANG)] + x[k] * 2.0 + x[(k + 1) % ANG]) * 0.25
		x = o
	return x


static func _leggi(r: Array[PackedFloat32Array], y0: float, y: float, ang: float) -> float:
	var fy := clampf((y - y0) / RIGA, 0.0, r.size() - 1.001)
	var fa := fposmod(ang / TAU * ANG, ANG)
	var i := int(fy)
	var k := int(fa) % ANG
	var k2 := (k + 1) % ANG
	var u := fa - floorf(fa)
	return lerpf(lerpf(r[i][k], r[i][k2], u), lerpf(r[i + 1][k], r[i + 1][k2], u), fy - i)


static func _normali(s: Stoffa) -> PackedVector3Array:
	var n := PackedVector3Array()
	n.resize(s.p.size())
	for t in range(0, s.t.size(), 3):
		var f := (s.p[s.t[t + 2]] - s.p[s.t[t]]).cross(s.p[s.t[t + 1]] - s.p[s.t[t]])   # fronte in senso orario
		for k in 3:
			n[s.t[t + k]] += f
	for i in n.size():
		n[i] = n[i].normalized()
	return n


static func _drappeggia_maglia(s: Stoffa) -> void:
	var y0 := MAGLIA_ORLO_Y - 0.03
	var y1 := 1.42
	var asse := Vector2(0.0, BUSTO_Z)
	var corpo := _raggi(s, asse, y0, y1, 0.0)
	var r: Array[PackedFloat32Array] = []
	r.resize(corpo.size())
	for i in range(corpo.size() - 1, -1, -1):
		var x := _liscia_giro(corpo[i], 14)
		for k in ANG:
			# tesa sui pettorali: segue la media, non ogni muscolo (la pelle sotto non c'è)
			x[k] = maxf(x[k], corpo[i][k] - 0.008) + GIOCO_MAGLIA
			if i < corpo.size() - 1:
				x[k] = maxf(x[k], r[i + 1][k] - CADUTA * RIGA)
		r[i] = _liscia_giro(x, 1)
	var n := _normali(s)
	for i in s.p.size():
		var p := s.p[i]
		var ax := absf(p.x)
		var su := p + n[i] * GIOCO_MAGLIA * smoothstep(-0.01, 0.05, s.b[i].x)   # spalle: vicino allo scollo aderente
		# busto
		var d := Vector2(p.x, p.z) - asse
		var ang := d.angle()
		var giu := smoothstep(1.3, MAGLIA_ORLO_Y, p.y)
		var rr := _leggi(r, y0, p.y, ang) + ORLO_SVASO * giu * giu
		rr += PIEGHE_MAGLIA * giu * (sin(ang * 7.0 + sin(p.y * 9.0) * 1.3) + 0.6 * sin(ang * 11.0 - p.y * 14.0))
		var q := asse + Vector2.from_angle(ang) * rr
		var busto := Vector3(q.x, p.y, q.y)
		p = su.lerp(busto, smoothstep(1.42, 1.32, p.y) * (1.0 - smoothstep(0.16, 0.2, ax) * smoothstep(1.3, 1.36, p.y)))
		# maniche: tubo largo
		if ax > 0.17 and p.y > 1.3:
			var u := smoothstep(0.2, MANICA_X, ax)
			var e := Vector2(p.y - BRACCIO.x, p.z - BRACCIO.y)
			var ea := e.angle()
			var er := lerpf(MANICA_R.x, MANICA_R.y, u)
			er += PIEGHE_MAGLIA * u * sin(ea * 4.0 + ax * 30.0)
			var tubo := BRACCIO + Vector2.from_angle(ea) * maxf(er, 0.0)
			var k := smoothstep(0.2, 0.3, ax)
			p.y = lerpf(p.y, tubo.x, k)
			p.z = lerpf(p.z, tubo.y, k)
		s.p[i] = p


static func _drappeggia_calzoni(s: Stoffa) -> void:
	var y0 := CALZ_ORLO_Y - 0.03
	var y1 := 0.9
	for lato: float in [-1.0, 1.0]:
		var asse := Vector2(GAMBA.x * lato, GAMBA.y)
		var corpo := _raggi(s, asse, y0, y1, lato)
		var r: Array[PackedFloat32Array] = []
		r.resize(corpo.size())
		for i in range(corpo.size() - 1, -1, -1):
			var x := _liscia_giro(corpo[i], 2)
			for k in ANG:
				x[k] = maxf(x[k], corpo[i][k]) + GIOCO_CALZ
				if i < corpo.size() - 1:
					x[k] = maxf(x[k], r[i + 1][k] + GAMBA_SVASO * RIGA)
			r[i] = _liscia_giro(x, 1)
		for i in s.p.size():
			var p := s.p[i]
			if p.x * lato < 0.0 or p.y > y1 or absf(p.x) < 0.004:
				continue
			var d := Vector2(p.x, p.z) - asse
			var ang := d.angle()
			var giu := smoothstep(0.84, CALZ_ORLO_Y, p.y)
			var rr := _leggi(r, y0, p.y, ang)
			rr += PIEGHE_CALZ * giu * (sin(ang * 5.0 * lato + p.y * 12.0) + 0.5 * sin(ang * 8.0 + 1.0))
			var q := asse + Vector2.from_angle(ang) * rr
			q.x = lato * maxf(q.x * lato, 0.004 + 0.01 * giu)   # le due gambe non si attraversano
			var k := smoothstep(0.88, 0.8, p.y)
			var n := Vector2(p.x, p.z).normalized() * GIOCO_CALZ
			s.p[i] = Vector3(lerpf(p.x + n.x, q.x, k), p.y, lerpf(p.z + n.y, q.y, k))
			s.p[i].x = lato * maxf(s.p[i].x * lato, 0.0)
	for i in s.p.size():   # bacino
		if s.p[i].y > y1:
			var n := Vector2(s.p[i].x, s.p[i].z - BUSTO_Z).normalized() * GIOCO_CALZ
			s.p[i] += Vector3(n.x, 0.0, n.y)


	# sotto la maglia si stringono: non spuntano dall'orlo quando la gamba si alza
	for i in s.p.size():
		var n := Vector2(s.p[i].x, s.p[i].z - BUSTO_Z)
		n = n.normalized() * minf(0.024, n.length()) * smoothstep(MAGLIA_ORLO_Y - 0.015, MAGLIA_ORLO_Y + 0.025, s.p[i].y)
		s.p[i] -= Vector3(n.x, 0.0, n.y)


# ---------------------------------------------------------------- mesh finale
static func _unisci(a: Array, tieni: PackedInt32Array, pezzi: Array) -> ArrayMesh:
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var n: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
	var tg: PackedFloat32Array = a[Mesh.ARRAY_TANGENT]
	var uv: PackedVector2Array = a[Mesh.ARRAY_TEX_UV]
	var bi: PackedInt32Array = a[Mesh.ARRAY_BONES]
	var bw: PackedFloat32Array = a[Mesh.ARRAY_WEIGHTS]
	var c0: PackedFloat32Array = a[Mesh.ARRAY_CUSTOM0]
	var c1: PackedFloat32Array = a[Mesh.ARRAY_CUSTOM1]
	var valle: PackedFloat32Array = a[Mesh.ARRAY_CUSTOM2]
	var per := bi.size() / v.size()
	var c2 := PackedFloat32Array()
	for x in valle:
		c2.append_array([x, 0.0, 0.0, 0.0])
	var idx := tieni.duplicate()
	var metti := func(p: Vector3, nr: Vector3, w: PackedFloat32Array, tipo: float, b: Vector2) -> int:
		v.append(p)
		n.append(nr)
		tg.append_array([nr.x, nr.y, nr.z, 1.0])
		uv.append(Vector2(0.1, 0.1))
		c0.append_array([p.x, p.y, p.z, 0.0])
		c1.append_array([nr.x, nr.y, nr.z, 0.0])
		c2.append_array([0.0, tipo, b.x, b.y])
		var ordine: Array = range(w.size())
		ordine.sort_custom(func(x: int, y: int) -> bool: return w[x] > w[y])
		var tot := 0.0
		for k in per:
			tot += w[ordine[k]]
		for k in per:
			bi.append(ordine[k])
			bw.append(w[ordine[k]] / tot)
		return v.size() - 1
	for pz: Array in pezzi:
		var s: Stoffa = pz[0]
		var tipo: float = pz[1]
		var ns := _normali(s)
		var id := {}
		var lati := {}
		for t in range(0, s.t.size(), 3):
			for k in 3:
				var i := s.t[t + k]
				if not id.has(i):
					id[i] = metti.call(s.p[i], ns[i], s.w[i], tipo, Vector2(s.b[i].x, minf(s.b[i].y, 0.5)))
				idx.append(id[i])
				var j := s.t[t + (k + 1) % 3]
				if lati.has(Vector2i(j, i)):
					lati.erase(Vector2i(j, i))
				else:
					lati[Vector2i(i, j)] = true
		# interno di maniche, gambe e fondo della maglia: si vede quando la gamba o il braccio si alza
		var rovescio := {}
		for t in range(0, s.t.size(), 3):
			if maxf(s.b[s.t[t]].y, maxf(s.b[s.t[t + 1]].y, s.b[s.t[t + 2]].y)) > (0.25 if tipo == CALZONI else INTERNO):
				continue
			for k: int in [0, 2, 1]:
				var i := s.t[t + k]
				if not rovescio.has(i):
					rovescio[i] = metti.call(s.p[i] - ns[i] * SPESSORE, -ns[i], s.w[i], tipo, Vector2(s.b[i].x, s.b[i].y + 1.0))
				idx.append(rovescio[i])
		_orli(s, ns, lati, tipo, metti, idx)
	a[Mesh.ARRAY_VERTEX] = v
	a[Mesh.ARRAY_NORMAL] = n
	a[Mesh.ARRAY_TANGENT] = tg
	a[Mesh.ARRAY_TEX_UV] = uv
	a[Mesh.ARRAY_BONES] = bi
	a[Mesh.ARRAY_WEIGHTS] = bw
	a[Mesh.ARRAY_CUSTOM0] = c0
	a[Mesh.ARRAY_CUSTOM1] = c1
	a[Mesh.ARRAY_CUSTOM2] = c2
	a[Mesh.ARRAY_INDEX] = idx
	for k in [Mesh.ARRAY_COLOR, Mesh.ARRAY_TEX_UV2, Mesh.ARRAY_CUSTOM3]:
		a[k] = null
	var flags := 0
	for sh in [Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT, Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT, Mesh.ARRAY_FORMAT_CUSTOM2_SHIFT]:
		flags |= Mesh.ARRAY_CUSTOM_RGBA_FLOAT << sh
	if per == 8:
		flags |= Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS
	# versioni semplificate per chi è lontano (le sceglie Godot secondo la grandezza a schermo): in campo i giocatori
	# sono quasi sempre piccoli
	var im := ImporterMesh.new()
	im.add_surface(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, null, "", flags)
	im.generate_lods(60.0, 25.0, [])
	return im.get_mesh()


# spessore degli orli: una striscia che gira verso il corpo e una che risale dentro; lo scollo ha il colletto rialzato
static func _orli(s: Stoffa, ns: PackedVector3Array, lati: Dictionary, tipo: float, metti: Callable, idx: PackedInt32Array) -> void:
	var anelli := {}
	var anello := func(i: int) -> Array:
		if anelli.has(i):
			return anelli[i]
		var p := s.p[i]
		var n := ns[i]
		var collo := tipo == MAGLIA and s.b[i].x < 0.001 and p.y > 1.36
		var punti: Array[Vector3] = [p]
		if collo:
			var fuori := Vector3(p.x - COLLO_C.x, 0.0, p.z - COLLO_C.y).normalized()
			punti = [p + fuori * 0.007 - n * 0.003, p + fuori * 0.005 + n * 0.004, p + Vector3.UP * COLLETTO_ALTO * 0.6 + n * 0.003,
				p + Vector3.UP * COLLETTO_ALTO - fuori * 0.007, p + Vector3.UP * COLLETTO_ALTO * 0.3 - fuori * 0.011,
				p - Vector3.UP * 0.012 - fuori * 0.008]
		else:
			var dentro := Vector3.UP
			if tipo == MAGLIA and p.y > 1.3:
				dentro = Vector3(-signf(p.x), 0.0, 0.0)
			var piatto := (n - dentro * n.dot(dentro)).normalized()
			punti = [p, p - piatto * SPESSORE]
		var o := []
		for k in punti.size():
			var avanti := punti[mini(k + 1, punti.size() - 1)] - punti[maxi(k - 1, 0)]
			o.append([punti[k], avanti])
		var ids := []
		for x: Array in o:
			var av: Vector3 = x[1]
			var giro := Vector3(p.x, 0.0, p.z) if collo else n
			var nr := (giro - av * giro.dot(av) / maxf(av.length_squared(), 1e-9)).normalized()
			if collo and ids.size() >= 4:
				nr = -Vector3(p.x - COLLO_C.x, 0.0, p.z - COLLO_C.y).normalized()
			elif ids.size() == 3:
				nr = (Vector3.UP * 0.7 + nr * 0.3).normalized() if collo else -n
			elif not collo:
				nr = n
			ids.append(metti.call(x[0], nr, s.w[i], COLLETTO if collo else tipo, s.b[i]))
		anelli[i] = ids
		return ids
	for l: Vector2i in lati:
		var x: Array = anello.call(l.x)
		var y: Array = anello.call(l.y)
		for k in mini(x.size(), y.size()) - 1:
			idx.append_array([y[k], x[k], x[k + 1], y[k], x[k + 1], y[k + 1]])
