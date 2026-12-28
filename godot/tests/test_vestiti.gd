# Maglia e calzoncini 3D (scripts/partita/vestiti.gd, prova con --vestiti): spenti di base, mesh valida, testa intera,
# pesi delle ossa giusti, orli dove devono e simmetrici.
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


func test_spenti_di_base() -> bool:
	check(not Vestiti.attivi(), "senza --vestiti il gioco resta com'era")
	return done()


func test_mesh_dei_vestiti() -> bool:
	var corpo := _mesh_corpo()
	var a := Vestiti.costruisci(corpo).surface_get_arrays(0)
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var w: PackedFloat32Array = a[Mesh.ARRAY_WEIGHTS]
	var c0: PackedFloat32Array = a[Mesh.ARRAY_CUSTOM0]
	var c2: PackedFloat32Array = a[Mesh.ARRAY_CUSTOM2]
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
		var tipo := int(c2[i * 4 + 1] + 0.5)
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
	check(_testa(a, c0) == _testa(corpo.surface_get_arrays(0), corpo.surface_get_arrays(0)[Mesh.ARRAY_CUSTOM0]), "triangoli della testa")
	return done()


func _testa(a: Array, c0: PackedFloat32Array) -> int:
	var idx: PackedInt32Array = a[Mesh.ARRAY_INDEX]
	var n := 0
	for t in range(0, idx.size(), 3):
		if c0[idx[t] * 4 + 3] > 0.5 and c0[idx[t + 1] * 4 + 3] > 0.5 and c0[idx[t + 2] * 4 + 3] > 0.5:
			n += 1
	return n
