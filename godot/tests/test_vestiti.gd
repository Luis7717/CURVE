# Maglia e calzoncini 3D (scripts/partita/vestiti.gd): accesi per tutti, ogni taglio valido, testa intera, pesi delle
# ossa giusti, orli dove devono e simmetrici, pezzi di stoffa pronti uguali a quelli che il codice farebbe adesso.
extends "test_base.gd"

const Vestiti := preload("res://scripts/partita/vestiti.gd")
const Giocatore := preload("res://scripts/giocatore.gd")


func _mesh_corpo() -> ArrayMesh:
	var m := (load(Giocatore.MODELLO_PATH) as PackedScene).instantiate()
	var mi := m.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D
	var sk := m.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	var out := Giocatore._mesh_con_riposo(mi.mesh, Giocatore._nomi_ossa(mi.skin, sk))
	m.free()
	return out


func test_accesi_e_un_taglio_per_ogni_stile() -> bool:
	check(Vestiti.attivi(), "divisa 3D accesa")
	eq(Vestiti.chiave(Vector4.ZERO, 0.0, 0.0), 0, "corte, girocollo, aderente, corti")
	eq(Vestiti.chiave(Vector4(2, 2, 3, 1), 1.0, 1.0), 35, "senza maniche, polo, larga, lunghi")
	for k in Vestiti.PEZZI:
		check(ResourceLoader.exists(Vestiti.percorso(k)), "pezzo %d pronto (tools/cuoci_figure.gd)" % k)
	return done()


# se questo fallisce: vestiti.gd (o proporzioni.gd) è cambiato, rilanciare tools/cuoci_figure.gd
func test_stoffa_pronta_uguale_al_codice() -> bool:
	var corpo := _mesh_corpo()
	for k in [0, 7, 10, 17, 18, 19]:
		var a: PackedVector3Array = Vestiti.cuci(corpo, k).surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		var b: PackedVector3Array = (load(Vestiti.percorso(k)) as ArrayMesh).surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		eq(a.size(), b.size(), "pezzo %d: vertici" % k)
		var d := 0.0
		for i in mini(a.size(), b.size()):
			d = maxf(d, a[i].distance_to(b[i]))
		check(d < 0.0005, "pezzo %d da rifare: scarto %.4f m" % [k, d])
	return done()


# Luis 2026-12-29: "i pantaloncini nella zona del cavallo deve essere più basso, è innaturale"
func test_cavallo_dei_calzoncini_basso() -> bool:
	for pezzo in [18, 19]:
		var y := Vestiti.cavallo(Vestiti.cuci(_mesh_corpo(), pezzo).surface_get_arrays(0)[Mesh.ARRAY_VERTEX])
		check(absf(y - Vestiti.CAVALLO_Y) < 0.015, "pezzo %d: cavallo a %.3f m" % [pezzo, y])
	return done()


func test_ogni_taglio_si_costruisce() -> bool:
	var corpo := _mesh_corpo()
	for k in Vestiti.TAGLI:
		var m := Vestiti.mesh(corpo, k)
		check(m != null and m.get_surface_count() == 1 and m.surface_get_array_len(0) > 5000, "taglio %d" % k)
		var box := m.get_aabb()
		check(box.position.is_finite() and box.size.y < 1.95 and box.size.x < 1.9, "taglio %d: misure %s" % [k, box.size])
	Vestiti.libera()
	return done()


func test_mesh_dei_vestiti() -> bool:
	var corpo := _mesh_corpo()
	var a := Vestiti.costruisci(corpo).surface_get_arrays(0)
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var w: PackedFloat32Array = a[Mesh.ARRAY_WEIGHTS]
	var c0: PackedFloat32Array = a[Mesh.ARRAY_CUSTOM0]
	var c2: PackedByteArray = a[Mesh.ARRAY_CUSTOM2]
	var per := w.size() / v.size()
	var orlo := 9.0
	var calz := 9.0
	var sin := 0.0
	var des := 0.0
	var conta := [0, 0, 0, 0]
	for i in v.size():
		if not v[i].is_finite():
			check(false, "vertice %d non valido" % i)
			return done()
		var s := 0.0
		for k in per:
			s += w[i * per + k]
		if absf(s - 1.0) > 0.02:
			check(false, "pesi del vertice %d: %f" % [i, s])
			return done()
		var tipo := int(c2.decode_half(i * 8 + 2) + 0.5)
		conta[tipo] += 1
		if tipo == 1:
			orlo = minf(orlo, v[i].y)
			sin = maxf(sin, v[i].x)
			des = maxf(des, -v[i].x)
		elif tipo == 2:
			calz = minf(calz, v[i].y)
	check(conta[1] > 500 and conta[2] > 300 and conta[3] > 50, "maglia, calzoncini e colletto %s" % [conta])
	near(orlo, Vestiti.MAGLIA_ORLO_Y, 0.01, "orlo della maglia")
	near(calz, Vestiti.CALZ_ORLO_Y, 0.01, "orlo dei calzoncini")
	near(sin, Vestiti.MANICA_X, 0.01, "manica sinistra")
	near(des, sin, 0.005, "maniche uguali")
	# la testa resta tutta (la prima versione perdeva il naso)
	eq(_testa(a, c0), _testa(corpo.surface_get_arrays(0), corpo.surface_get_arrays(0)[Mesh.ARRAY_CUSTOM0]), "triangoli della testa")
	return done()


func _testa(a: Array, c0: PackedFloat32Array) -> int:
	var idx: PackedInt32Array = a[Mesh.ARRAY_INDEX]
	var n := 0
	for t in range(0, idx.size(), 3):
		if c0[idx[t] * 4 + 3] > 0.5 and c0[idx[t + 1] * 4 + 3] > 0.5 and c0[idx[t + 2] * 4 + 3] > 0.5:
			n += 1
	return n
