# Arredo dello stadio (scripts/stadio/arredo.gd): sta tutto fuori dal campo e dietro i cartelloni, lascia libere le
# scalette dai tifosi, prende i colori delle squadre e non copre la telecamera quando questa sta dietro la linea.
extends "test_base.gd"

const Stadio := preload("res://scripts/stadio.gd")
const Arredo := preload("res://scripts/stadio/arredo.gd")
const Coord := preload("res://scripts/coord.gd")


func _stadio() -> Node3D:
	var s: Node3D = Stadio.new()
	s._ready()
	return s


func test_arredo_dietro_i_cartelloni() -> bool:
	var s := _stadio()
	var vertici := 0
	var dentro := 0
	for mi: MeshInstance3D in s.arredo.get_children():
		check(mi.mesh != null, "mesh costruita")
		for v: Vector3 in mi.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
			vertici += 1
			if not v.is_finite():
				failures.append("vertice non finito")
			if absf(v.x) < Coord.HW + Stadio.CARTELLONI_X and absf(v.z) < Coord.HL + Stadio.CARTELLONI_Y:
				dentro += 1
	eq(dentro, 0, "niente davanti ai cartelloni")
	check(vertici < 150000, "leggero (%d vertici)" % vertici)
	note("%d vertici" % vertici)
	s.free()
	return done()


# (senza schermo il MultiMesh non ridà le posizioni dei tifosi: si controlla che la zona vietata ai tifosi, usata da
# pubblico.gd, copra tutta la mesh delle scalette, senza svuotare le tribune)
func test_scalette_senza_tifosi() -> bool:
	var s := _stadio()
	for t: Dictionary in s._tribune:
		var a0: Vector3 = t.a0
		var lungo: float = a0.distance_to(t.b0)
		var dir: Vector3 = (t.b0 - a0) / lungo
		var ar := Arredo.new()
		ar._scalette(t)
		var fuori := 0
		for v in ar._pos:
			if not Arredo.sulla_scaletta((v - a0).dot(dir), lungo):
				fuori += 1
		check(ar._pos.size() > 0, "scalette costruite")
		eq(fuori, 0, "scaletta fuori dalla zona senza tifosi")
		ar.free()
		var vietati := 0
		for i in 1000:
			if Arredo.sulla_scaletta(lungo * i / 1000.0, lungo):
				vietati += 1
		check(vietati > 50 and vietati < 150, "tribuna quasi piena (%d per mille senza posti)" % vietati)
	s.free()
	return done()


func test_colori_delle_squadre_su_striscioni_e_panchine() -> bool:
	var s := _stadio()
	var casa := Color("#ff8800")
	var ospiti := Color("#00aa44")
	s.squadre(["A", "B"], [[casa, Color.BLACK], [ospiti, Color.WHITE]])
	for i in 2:
		var c: PackedColorArray = s.arredo._striscioni[i].mesh.surface_get_arrays(0)[Mesh.ARRAY_COLOR]
		check(_ha(c, casa if i == 0 else ospiti), "striscione %d" % i)
	var p: PackedColorArray = s.arredo._panche.mesh.surface_get_arrays(0)[Mesh.ARRAY_COLOR]
	check(_ha(p, casa) and _ha(p, ospiti), "tute delle due panchine")
	s.free()
	return done()


static func _ha(colori: PackedColorArray, c: Color) -> bool:
	for x in colori:
		if absf(x.r - c.r) + absf(x.g - c.g) + absf(x.b - c.b) < 0.03:
			return true
	return false


func test_persone_nascoste_con_la_telecamera_dietro_la_linea() -> bool:
	var dietro := Coord.a_godot(0.0, -Coord.HL - 10.0, 3.0)
	check(Arredo.cam_dietro(dietro, "y", -1.0), "parata: dietro la propria porta")
	check(not Arredo.cam_dietro(dietro, "y", 1.0), "l'altra porta resta piena")
	check(not Arredo.cam_dietro(Coord.a_godot(0, 0, 20), "x", 1.0), "dal campo si vede tutto")
	var s := _stadio()
	s.set_pubblico(0.0)
	check(not s.arredo._panche.visible, "qualità minima: niente persone")
	s.set_pubblico(1.0)
	check(s.arredo._panche.visible, "tornano")
	s.free()
	return done()
