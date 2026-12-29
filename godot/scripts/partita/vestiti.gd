# Luis 2026-12-28, "migliorare l'aspetto vero e proprio dei giocatori": maglia e calzoncini come pezzi 3D staccati dal
# corpo invece che dipinti sulla pelle, su un corpo più asciutto. Acceso per tutti (--senza-vestiti = com'era prima).
# Un taglio per ogni stile della divisa (chiave): maniche corte / lunghe / senza, girocollo / V / polo, larga /
# aderente, calzoncini corti / lunghi = 36. Costruire la stoffa costa mezzo secondo sul PC: i pezzi (18 maglie, 2
# calzoncini) sono già pronti in CARTELLA (tools/cuoci_figure.gd; tests/test_vestiti.gd dice se vanno rifatti); al
# caricamento si uniscono al corpo senza la pelle coperta.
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
const MANICA_X := 0.375                   # maniche corte, maglia larga
const MANICA_X_ADERENTE := 0.35
const MANICA_LUNGA := 0.655               # al polso
const MANICA_NIENTE := 0.172              # senza maniche: giro della spalla
const ASCELLA_Y := 1.32                   # il taglio delle maniche vale solo da qui in su, mai sui fianchi
const V_Y := 1.47                         # collo a V: altezza dello scollo davanti, quanto scende la punta, mezza larghezza
const V_FONDO := 0.062
const V_MEZZA := 0.05
const V_MORBIDO := 0.03
const COLLO_C := Vector2(0.0, -0.028)     # centro dello scollo (x, z)
const COLLO_R := Vector2(0.083, 0.088)    # semiassi
const COLLO_PIANO := Vector3(1.525, -0.11, 0.55)   # altezza dietro, z dietro, pendenza verso davanti
const CALZ_VITA_Y := 0.975                # la vita sta sotto la maglia
const CALZ_ORLO_Y := 0.625
const CALZ_LUNGHI_Y := 0.545
# cavallo basso come nei calzoncini veri, non all'inguine (Luis 2026-12-29, dalle foto: a metà tra l'orlo della maglia e
# quello dei calzoncini, interno gamba di 11-12 cm)
const CAVALLO_Y := 0.735
const CAVALLO_ALTO := 0.95                # da qui in su la stoffa resta dov'era
const CAVALLO_ORLO := 0.03                # vicino all'orlo pure
const CAVALLO_X := Vector2(0.04, 0.19)    # quanto pesa: tutto in mezzo alle gambe, niente sui fianchi
const CAVALLO_TESO := 14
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
const MARGINE_GAMBA := 0.085
const SPESSORE := 0.005
const INTERNO := 0.13                     # fin qui dall'orlo si vede l'interno della stoffa (facce al rovescio)
const COLLETTO_ALTO := 0.013

const ANG := 72
const RIGA := 0.01                        # passo delle tabelle dei raggi (m)
const BRACCIO := Vector2(1.4705, -0.069)  # asse del braccio (y, z)
const BUSTO_Z := -0.005
const GAMBA := Vector2(0.114, -0.04)      # asse della gamba (|x|, z)

const CARTELLA := "res://assets/models/divise"
const TAGLI := 36


class Taglio:
	var maniche := 0      # 0 corte, 1 lunghe, 2 senza
	var collo := 0        # 0 girocollo, 1 a V, 2 polo
	var larga := true
	var manica_x := MANICA_X
	var calz_y := CALZ_ORLO_Y
	var gioco := GIOCO_MAGLIA
	var caduta := CADUTA
	var svaso := ORLO_SVASO
	var manica_r := MANICA_R
	var pieghe := PIEGHE_MAGLIA


static var _spenti := false
static var _mesh := {}
static var _t := Taglio.new()   # taglio che si sta costruendo


## stile = Vector4 della divisa (Aspetto.stile_figura), larga = numero.w, lunghi = stile2.w (come divisa.gdshader)
static func chiave(stile: Vector4, larga: float, lunghi: float) -> int:
	return clampi(int(stile.x + 0.5), 0, 2) + 3 * clampi(int(stile.y + 0.5), 0, 2) + (9 if larga > 0.5 else 0) + (18 if lunghi > 0.5 else 0)


static func taglio(k: int) -> Taglio:
	var t := Taglio.new()
	t.maniche = k % 3
	t.collo = (k / 3) % 3
	t.larga = (k / 9) % 2 == 1
	if k >= 18:
		t.calz_y = CALZ_LUNGHI_Y
	if not t.larga:
		t.gioco = 0.007
		t.caduta = 0.32
		t.svaso = 0.003
		t.manica_x = MANICA_X_ADERENTE
		t.manica_r = Vector2(0.061, 0.066)
		t.pieghe = 0.0035
	if t.maniche == 1:
		t.manica_x = MANICA_LUNGA
	elif t.maniche == 2:
		t.manica_x = MANICA_NIENTE
	return t


## file del pezzo di stoffa: 0..17 maglie (chiave senza calzoncini), 18 calzoncini corti, 19 lunghi
const PEZZI := 20


static func percorso(pezzo: int) -> String:
	return "%s/stoffa_%02d.res" % [CARTELLA, pezzo]


static func _stoffa(base: ArrayMesh, pezzo: int) -> Array:
	var m: ArrayMesh = load(percorso(pezzo)) if ResourceLoader.exists(percorso(pezzo)) else cuci(base, pezzo)
	return m.surface_get_arrays(0)


static func attivi() -> bool:
	return not (_spenti or OS.get_cmdline_user_args().has("--senza-vestiti"))


static func forza(si: bool) -> void:
	_spenti = not si


static func libera() -> void:
	_mesh.clear()


static func mesh(base: ArrayMesh, k: int) -> ArrayMesh:
	if not _mesh.has(k):
		_mesh[k] = costruisci(base, k)
	return _mesh[k]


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
	if p.y > 1.3:
		# dentro l'ellisse E sopra un piano inclinato (dietro alto, davanti più basso): scollo tondo, niente punta
		var piano := COLLO_PIANO.x - (p.z - COLLO_PIANO.y) * COLLO_PIANO.z - p.y
		var x := (e.length() - 1.0) * COLLO_R.x
		var h := maxf(0.02 - absf(x - piano), 0.0) / 0.02
		collo = maxf(x, piano) + h * h * 0.005
		if _t.collo == 1:   # a V: la punta scende sul petto, unita morbida allo scollo tondo
			var ax := absf(p.x)
			var d := (V_Y - V_FONDO + ax * V_FONDO / V_MEZZA - p.y) * V_MEZZA / Vector2(V_MEZZA, V_FONDO).length()
			d = maxf(d, maxf(ax - 0.07, -0.01 - p.z))
			var m := maxf(V_MORBIDO - absf(collo - d), 0.0) / V_MORBIDO
			collo = minf(collo, d) - m * m * V_MORBIDO * 0.25
	return Vector2(collo, minf(p.y - MAGLIA_ORLO_Y, maxf(_t.manica_x - absf(p.x), ASCELLA_Y - p.y)))


static func _bordi_calz(p: Vector3) -> Vector2:
	if p.y > 1.15:
		return Vector2(-1.0, -1.0)
	return Vector2(CALZ_VITA_Y - p.y, p.y - _t.calz_y)


class Stoffa:
	var p := PackedVector3Array()
	var w: Array[PackedFloat32Array] = []   # pesi per osso, densi
	var b := PackedVector2Array()           # distanze dai bordi
	var t := PackedInt32Array()


## un pezzo di stoffa (percorso) come mesh leggera: posizioni, normali, ossa, UV = distanze dai bordi, UV2.x = tipo
static func cuci(base: ArrayMesh, pezzo: int) -> ArrayMesh:
	_t = taglio(pezzo if pezzo < 18 else (9 if pezzo == 18 else 27))
	var a := base.surface_get_arrays(0)
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	for i in v.size():
		v[i] = asciuga(v[i])
	var s := _pezzo(a, v, a[Mesh.ARRAY_NORMAL], pezzo < 18)
	if pezzo < 18:
		_drappeggia_maglia(s, _braccio(v, a[Mesh.ARRAY_INDEX]))
	else:
		_drappeggia_calzoni(s)
	return _in_mesh(s, MAGLIA if pezzo < 18 else CALZONI, (a[Mesh.ARRAY_BONES] as PackedInt32Array).size() / v.size())


## corpo vestito: la pelle che resta scoperta più i due pezzi di stoffa
static func costruisci(base: ArrayMesh, chiave_taglio := 9) -> ArrayMesh:
	var pezzi := [_stoffa(base, chiave_taglio % 18), _stoffa(base, 18 + chiave_taglio / 18)]
	_t = taglio(chiave_taglio)
	var a := base.surface_get_arrays(0)
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var nn: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
	var idx: PackedInt32Array = a[Mesh.ARRAY_INDEX]
	for i in v.size():
		v[i] = asciuga(v[i])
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
		if _t.maniche == 2:   # canotta: l'ascella più sottile, a braccio giù la piega non copre il bordo della stoffa
			var ax := absf(v[i].x)
			var kk := smoothstep(1.45, 1.4, v[i].y) * smoothstep(1.28, 1.33, v[i].y) * smoothstep(0.13, 0.17, ax) * smoothstep(0.29, 0.23, ax)
			v[i].z = lerpf(v[i].z, BRACCIO.y, 0.26 * kk)
		v[i] -= nn[i] * PELLE_GIU * smoothstep(0.0, 0.02 if _t.maniche == 2 and v[i].y > 1.2 else 0.06, sotto)
	a[Mesh.ARRAY_VERTEX] = v
	return _unisci(a, tieni, pezzi)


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


# asse e raggio del braccio lungo |x| (y, z, raggio), un valore ogni 2 cm da 0,2: per le maniche lunghe
static func _braccio(v: PackedVector3Array, idx: PackedInt32Array) -> PackedVector3Array:
	var lo: Array[Vector2] = []
	var hi: Array[Vector2] = []
	for i in 26:
		lo.append(Vector2.INF)
		hi.append(-Vector2.INF)
	for t in range(0, idx.size(), 3):
		var a := v[idx[t]]
		var b := v[idx[t + 1]]
		var c := v[idx[t + 2]]
		if minf(a.x, minf(b.x, c.x)) < 0.15 or a.y < 1.3:
			continue
		for i in 7:
			for j in 7 - i:
				var p := a + (b - a) * (i / 6.0) + (c - a) * (j / 6.0)
				var k := roundi((p.x - 0.2) / 0.02)
				if k >= 0 and k < 26:
					lo[k] = lo[k].min(Vector2(p.y, p.z))
					hi[k] = hi[k].max(Vector2(p.y, p.z))
	var o := PackedVector3Array()
	for k in 26:
		var m := (lo[k] + hi[k]) * 0.5
		var d := (hi[k] - lo[k]) * 0.5
		o.append(Vector3(m.x, m.y, maxf(d.x, d.y)))
	for giro in 3:
		var q := o.duplicate()
		for k in range(1, 25):
			q[k] = (o[k - 1] + o[k] * 2.0 + o[k + 1]) * 0.25
		o = q
	return o


static func _drappeggia_maglia(s: Stoffa, braccio: PackedVector3Array) -> void:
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
			x[k] = maxf(x[k], corpo[i][k] - (0.008 if _t.larga else 0.004)) + _t.gioco
			if i < corpo.size() - 1:
				x[k] = maxf(x[k], r[i + 1][k] - _t.caduta * RIGA)
		r[i] = _liscia_giro(x, 1)
	var n := _normali(s)
	for i in s.p.size():
		var p := s.p[i]
		var ax := absf(p.x)
		var su := p + n[i] * _t.gioco * smoothstep(-0.01, 0.05, s.b[i].x)   # spalle: vicino allo scollo aderente
		# busto
		var d := Vector2(p.x, p.z) - asse
		var ang := d.angle()
		var giu := smoothstep(1.3, MAGLIA_ORLO_Y, p.y)
		var rr := _leggi(r, y0, p.y, ang) + _t.svaso * giu * giu
		rr += _t.pieghe * giu * (sin(ang * 7.0 + sin(p.y * 9.0) * 1.3) + 0.6 * sin(ang * 11.0 - p.y * 14.0))
		var q := asse + Vector2.from_angle(ang) * rr
		var busto := Vector3(q.x, p.y, q.y)
		p = su.lerp(busto, smoothstep(1.42, 1.32, p.y) * (1.0 - smoothstep(0.16, 0.2, ax) * smoothstep(1.3, 1.36, p.y)))
		# maniche: tubo largo
		if ax > 0.17 and p.y > 1.3 and _t.maniche != 2:
			var u := smoothstep(0.2, minf(_t.manica_x, MANICA_X), ax)
			var e := Vector2(p.y - BRACCIO.x, p.z - BRACCIO.y)
			var ea := e.angle()
			var er := lerpf(_t.manica_r.x, _t.manica_r.y, u)
			var asse_b := BRACCIO
			if _t.maniche == 1:   # lunga: segue il braccio, comoda, chiusa al polso
				var fk := clampf((ax - 0.2) / 0.02, 0.0, 24.99)
				var bb := braccio[int(fk)].lerp(braccio[int(fk) + 1], fk - int(fk))
				var lu := smoothstep(0.24, 0.36, ax)
				asse_b = BRACCIO.lerp(Vector2(bb.x, bb.y), lu)
				e = Vector2(p.y, p.z) - asse_b
				ea = e.angle()
				var agio := (0.013 if _t.larga else 0.006) * smoothstep(_t.manica_x, _t.manica_x - 0.07, ax) + 0.005
				er = lerpf(er, bb.z + agio, lu)
				er += _t.pieghe * 0.7 * sin(ax * 95.0 + sin(ea) * 1.5) * lu * smoothstep(_t.manica_x - 0.02, _t.manica_x - 0.08, ax)
			else:
				er += _t.pieghe * u * sin(ea * 4.0 + ax * 30.0)
			var tubo := asse_b + Vector2.from_angle(ea) * maxf(er, 0.0)
			var k := smoothstep(0.2, 0.3, ax)
			p.y = lerpf(p.y, tubo.x, k)
			p.z = lerpf(p.z, tubo.y, k)
		s.p[i] = p


static func _drappeggia_calzoni(s: Stoffa) -> void:
	var y0 := _t.calz_y - 0.03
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
			var giu := smoothstep(0.84, _t.calz_y, p.y)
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


	_abbassa_cavallo(s)
	# sotto la maglia si stringono: non spuntano dall'orlo quando la gamba si alza
	for i in s.p.size():
		var n := Vector2(s.p[i].x, s.p[i].z - BUSTO_Z)
		n = n.normalized() * minf(0.024, n.length()) * smoothstep(MAGLIA_ORLO_Y - 0.015, MAGLIA_ORLO_Y + 0.025, s.p[i].y)
		s.p[i] -= Vector3(n.x, 0.0, n.y)


# punto più basso della stoffa tra le due gambe
static func cavallo(punti: PackedVector3Array) -> float:
	var y := INF
	for p in punti:
		if absf(p.x) < 0.003:
			y = minf(y, p.y)
	return y


# la stoffa in mezzo alle gambe scende e fa da ponte; orlo e fianchi restano fermi
static func _abbassa_cavallo(s: Stoffa) -> void:
	var da := cavallo(s.p)
	var orlo := _t.calz_y + CAVALLO_ORLO
	if da == INF or da <= CAVALLO_Y:
		return
	var prima := s.p.duplicate()
	var ossa := s.w.duplicate()
	var peso := PackedFloat32Array()
	peso.resize(s.p.size())
	for i in s.p.size():
		var p := s.p[i]
		if p.y <= orlo or p.y >= CAVALLO_ALTO:
			continue
		peso[i] = 1.0 - smoothstep(CAVALLO_X.x, CAVALLO_X.y, absf(p.x))
		var y := remap(p.y, orlo, da, orlo, CAVALLO_Y) if p.y < da else remap(p.y, da, CAVALLO_ALTO, CAVALLO_Y, CAVALLO_ALTO)
		s.p[i].y = lerpf(p.y, y, peso[i])
		peso[i] *= smoothstep(orlo, orlo + 0.03, s.p[i].y)
	# il ponte si tende piatto (solo di lato e in profondità: l'altezza resta)
	var vic := _vicini(s)
	for passo in CAVALLO_TESO:
		var q := s.p.duplicate()
		for i in q.size():
			if peso[i] <= 0.0 or vic[i].is_empty():
				continue
			var m := Vector3.ZERO
			for j in vic[i]:
				m += s.p[j]
			m /= vic[i].size()
			# riempie gli avvallamenti, mai verso la coscia (la pelle bucherebbe)
			m.z = maxf(m.z, s.p[i].z) if s.p[i].z > GAMBA.y else minf(m.z, s.p[i].z)
			q[i] = s.p[i].lerp(Vector3(m.x, s.p[i].y, m.z), 0.6 * peso[i])
		s.p = q
	# scesa sulla coscia, la stoffa segue la coscia (coi pesi di chi stava lì), non più il bacino: a gamba alzata bucava
	for i in s.p.size():
		var p := s.p[i]
		var k := smoothstep(0.015, 0.06, absf(p.x))
		if k <= 0.0 or prima[i].y - p.y < 0.004:
			continue
		var qui := i
		var d := INF
		for j in prima.size():
			var dj := prima[j].distance_squared_to(p)
			if dj < d and prima[j].x * p.x > 0.0:
				d = dj
				qui = j
		s.w[i] = _mescola(ossa[i], ossa[qui], k)


# ---------------------------------------------------------------- mesh finale
static func _in_mesh(s: Stoffa, tipo: float, per: int) -> ArrayMesh:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var bordi := PackedVector2Array()
	var tipi := PackedVector2Array()
	var bi := PackedInt32Array()
	var bw := PackedFloat32Array()
	var idx := PackedInt32Array()
	var metti := func(p: Vector3, nr: Vector3, w: PackedFloat32Array, t: float, b: Vector2) -> int:
		v.append(p)
		n.append(nr)
		bordi.append(b)
		tipi.append(Vector2(t, 0.0))
		var ordine: Array = range(w.size())
		ordine.sort_custom(func(x: int, y: int) -> bool: return w[x] > w[y])
		var tot := 0.0
		for k in per:
			tot += w[ordine[k]]
		for k in per:
			bi.append(ordine[k])
			bw.append(w[ordine[k]] / tot)
		return v.size() - 1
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
		if maxf(s.b[s.t[t]].y, maxf(s.b[s.t[t + 1]].y, s.b[s.t[t + 2]].y)) > (0.25 if tipo == CALZONI else (0.2 if _t.maniche == 2 else INTERNO)):
			continue
		for k: int in [0, 2, 1]:
			var i := s.t[t + k]
			if not rovescio.has(i):
				rovescio[i] = metti.call(s.p[i] - ns[i] * SPESSORE, -ns[i], s.w[i], tipo, Vector2(s.b[i].x, s.b[i].y + 1.0))
			idx.append(rovescio[i])
	_orli(s, ns, lati, tipo, metti, idx)
	var o := []
	o.resize(Mesh.ARRAY_MAX)
	o[Mesh.ARRAY_VERTEX] = v
	o[Mesh.ARRAY_NORMAL] = n
	o[Mesh.ARRAY_TEX_UV] = bordi
	o[Mesh.ARRAY_TEX_UV2] = tipi
	o[Mesh.ARRAY_BONES] = bi
	o[Mesh.ARRAY_WEIGHTS] = bw
	o[Mesh.ARRAY_INDEX] = idx
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, o, [], {}, Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS if per == 8 else 0)
	return m


static func _unisci(a: Array, tieni: PackedInt32Array, pezzi: Array) -> ArrayMesh:
	var per: int = (a[Mesh.ARRAY_BONES] as PackedInt32Array).size() / (a[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
	var valle: PackedFloat32Array = a[Mesh.ARRAY_CUSTOM2]
	var c2 := PackedFloat32Array()
	c2.resize(valle.size() * 4)
	for i in valle.size():
		c2[i * 4] = valle[i]
	a[Mesh.ARRAY_CUSTOM2] = c2
	a[Mesh.ARRAY_INDEX] = tieni
	_compatta(a, per)
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var n: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
	var tg: PackedFloat32Array = a[Mesh.ARRAY_TANGENT]
	var uv: PackedVector2Array = a[Mesh.ARRAY_TEX_UV]
	var bi: PackedInt32Array = a[Mesh.ARRAY_BONES]
	var bw: PackedFloat32Array = a[Mesh.ARRAY_WEIGHTS]
	var c0: PackedFloat32Array = a[Mesh.ARRAY_CUSTOM0]
	var c1: PackedByteArray = a[Mesh.ARRAY_CUSTOM1]
	var b2: PackedByteArray = a[Mesh.ARRAY_CUSTOM2]
	var idx: PackedInt32Array = a[Mesh.ARRAY_INDEX]
	for s: Array in pezzi:
		var pv: PackedVector3Array = s[Mesh.ARRAY_VERTEX]
		var pn: PackedVector3Array = s[Mesh.ARRAY_NORMAL]
		var bordi: PackedVector2Array = s[Mesh.ARRAY_TEX_UV]
		var tipi: PackedVector2Array = s[Mesh.ARRAY_TEX_UV2]
		var da := v.size()
		var tot := da + pv.size()
		tg.resize(tot * 4)
		uv.resize(tot)
		c0.resize(tot * 4)
		c1.resize(tot * 4)
		b2.resize(tot * 8)
		for k in pv.size():
			var i := da + k
			var p := pv[k]
			var nr := pn[k]
			tg[i * 4] = nr.x
			tg[i * 4 + 1] = nr.y
			tg[i * 4 + 2] = nr.z
			tg[i * 4 + 3] = 1.0
			uv[i] = Vector2(0.1, 0.1)
			c0[i * 4] = p.x
			c0[i * 4 + 1] = p.y
			c0[i * 4 + 2] = p.z
			c0[i * 4 + 3] = 0.0
			c1.encode_s8(i * 4, roundi(nr.x * 127.0))
			c1.encode_s8(i * 4 + 1, roundi(nr.y * 127.0))
			c1.encode_s8(i * 4 + 2, roundi(nr.z * 127.0))
			c1[i * 4 + 3] = 0
			b2.encode_half(i * 8, 0.0)
			b2.encode_half(i * 8 + 2, tipi[k].x)
			b2.encode_half(i * 8 + 4, bordi[k].x)
			b2.encode_half(i * 8 + 6, bordi[k].y)
		v.append_array(pv)
		n.append_array(pn)
		bi.append_array(s[Mesh.ARRAY_BONES])
		bw.append_array(s[Mesh.ARRAY_WEIGHTS])
		var pi: PackedInt32Array = s[Mesh.ARRAY_INDEX]
		for k in pi.size():
			pi[k] += da
		idx.append_array(pi)
	a[Mesh.ARRAY_VERTEX] = v
	a[Mesh.ARRAY_NORMAL] = n
	a[Mesh.ARRAY_TANGENT] = tg
	a[Mesh.ARRAY_TEX_UV] = uv
	a[Mesh.ARRAY_BONES] = bi
	a[Mesh.ARRAY_WEIGHTS] = bw
	a[Mesh.ARRAY_CUSTOM0] = c0
	a[Mesh.ARRAY_CUSTOM1] = c1
	a[Mesh.ARRAY_CUSTOM2] = b2
	a[Mesh.ARRAY_INDEX] = idx
	for k in [Mesh.ARRAY_COLOR, Mesh.ARRAY_TEX_UV2, Mesh.ARRAY_CUSTOM3]:
		a[k] = null
	var flags := 0
	flags |= Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT
	flags |= Mesh.ARRAY_CUSTOM_RGBA8_SNORM << Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT
	flags |= Mesh.ARRAY_CUSTOM_RGBA_HALF << Mesh.ARRAY_FORMAT_CUSTOM2_SHIFT
	if per == 8:
		flags |= Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS
	# versioni semplificate per chi è lontano (le sceglie Godot secondo la grandezza a schermo): in campo i giocatori
	# sono quasi sempre piccoli
	var im := ImporterMesh.new()
	im.add_surface(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, null, "", flags)
	im.generate_lods(60.0, 25.0, [])
	return im.get_mesh()


# via i vertici che nessun triangolo usa più (la pelle coperta); normali di riposo a 8 bit e distanze a 16: la metà del
# peso, la posizione di riposo resta intera (ci si dipinge il viso)
static func _compatta(a: Array, per: int) -> void:
	var idx: PackedInt32Array = a[Mesh.ARRAY_INDEX]
	var quanti := (a[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
	var nuovo := PackedInt32Array()
	nuovo.resize(quanti)
	nuovo.fill(-1)
	var ordine := PackedInt32Array()
	for t in idx.size():
		var i := idx[t]
		if nuovo[i] < 0:
			nuovo[i] = ordine.size()
			ordine.append(i)
		idx[t] = nuovo[i]
	a[Mesh.ARRAY_INDEX] = idx
	for q: Array in [[Mesh.ARRAY_VERTEX, 1], [Mesh.ARRAY_NORMAL, 1], [Mesh.ARRAY_TEX_UV, 1], [Mesh.ARRAY_TANGENT, 4], [Mesh.ARRAY_BONES, per],
			[Mesh.ARRAY_WEIGHTS, per], [Mesh.ARRAY_CUSTOM0, 4], [Mesh.ARRAY_CUSTOM1, 4], [Mesh.ARRAY_CUSTOM2, 4]]:
		var da: Variant = a[q[0]]
		var passo: int = q[1]
		var o: Variant = da.duplicate()
		o.resize(ordine.size() * passo)
		for k in ordine.size():
			for j in passo:
				o[k * passo + j] = da[ordine[k] * passo + j]
		a[q[0]] = o
	var c1: PackedFloat32Array = a[Mesh.ARRAY_CUSTOM1]
	var b1 := PackedByteArray()
	b1.resize(c1.size())
	for k in c1.size():
		b1.encode_s8(k, roundi(clampf(c1[k], -1.0, 1.0) * 127.0))
	a[Mesh.ARRAY_CUSTOM1] = b1
	var c2: PackedFloat32Array = a[Mesh.ARRAY_CUSTOM2]
	var b2 := PackedByteArray()
	b2.resize(c2.size() * 2)
	for k in c2.size():
		b2.encode_half(k * 2, c2[k])
	a[Mesh.ARRAY_CUSTOM2] = b2


# spessore degli orli: una striscia che gira verso il corpo e una che risale dentro; lo scollo ha il colletto rialzato
static func _orli(s: Stoffa, ns: PackedVector3Array, lati: Dictionary, tipo: float, metti: Callable, idx: PackedInt32Array) -> void:
	var anelli := {}
	var anello := func(i: int) -> Array:
		if anelli.has(i):
			return anelli[i]
		var p := s.p[i]
		var n := ns[i]
		var collo := tipo == MAGLIA and s.b[i].x < 0.001 and p.y > 1.3
		var punti: Array[Vector3] = [p]
		if collo:
			var fuori := Vector3(p.x - COLLO_C.x, 0.0, p.z - COLLO_C.y).normalized()
			punti = [p + fuori * 0.007 - n * 0.003, p + fuori * 0.005 + n * 0.004, p + Vector3.UP * COLLETTO_ALTO * 0.6 + n * 0.003,
				p + Vector3.UP * COLLETTO_ALTO - fuori * 0.007, p + Vector3.UP * COLLETTO_ALTO * 0.3 - fuori * 0.011,
				p - Vector3.UP * 0.012 - fuori * 0.008]
			if _t.collo == 2:   # polo: colletto rialzato e ripiegato, con le due punte e aperto davanti
				var ax := absf(p.x)
				var davanti := smoothstep(0.0, 0.035, p.z)
				var alto := lerpf(0.034, 0.026, davanti) * lerpf(1.0, smoothstep(0.002, 0.014, ax), davanti)
				var punta := 0.004 + 0.032 * davanti * smoothstep(0.004, 0.02, ax) * smoothstep(0.07, 0.03, ax)
				var su := Vector3.UP
				punti = [p + fuori * 0.006 + n * 0.002 - su * punta, p + fuori * 0.010 + n * 0.007 - su * punta,
					p + fuori * 0.010 + n * 0.004 + su * alto * 0.5, p + su * alto, p + su * alto * 0.8 - fuori * 0.006,
					p - su * 0.012 - fuori * 0.007]
		else:
			var dentro := Vector3.UP
			if tipo == MAGLIA and p.y > 1.2:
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
