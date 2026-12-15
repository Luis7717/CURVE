# Video e diario degli ultimi secondi per il Report della pausa (Luis 2026-12-13: "metto in pausa, scrivo report,
# salva gli ultimi 10 secondi con video e tutte le informazioni che ti servono, quindi tocchi"). Mentre si gioca
# (attivo() vero) tiene sempre gli ultimi DURATA secondi veri di:
# - video: una copia piccola dello schermo (LARGO px, SubViewport che disegna la texture della finestra, coi tocchi
#   disegnati sopra), FPS fotogrammi al secondo letti dalla GPU senza aspettarla (texture_get_data_async) e compressi
#   in JPEG da un thread; salva_avi() li scrive in un AVI MJPEG (si apre col PC: VLC, lettore di Windows);
# - tocchi (giù, trascina, su: posizione in punti, dito), eventi del motore e comandi dati al motore.
# righe() = il diario da mettere nel .txt del report. Niente di tutto questo cambia la partita.
class_name ReportVideo
extends Node

const DURATA := 10.0           # secondi veri tenuti
const FPS := 12.0              # fotogrammi del video al secondo
const LARGO := 288             # larghezza del video (px); l'altezza segue lo schermo
const QUALITA := 0.7           # JPEG
const TOCCO_R := 9.0           # raggio del tocco disegnato nel video (px del video)
const TRASCINA_OGNI := 0.08    # un trascinamento nel diario al massimo ogni tanti secondi (per dito)

var attivo := Callable()       # -> bool: si registra (partita in corso, non in pausa)
var stato := Callable()        # -> String: una riga sullo stato della partita (tempo, punteggio, pallone)
var fotogrammi: Array = []     # [{t, jpg: PackedByteArray}] dal più vecchio
var diario: Array = []         # [{t, testo}] tocchi, eventi, comandi
var dita := {}                 # dito -> posizione (punti) dei tocchi tenuti giù
var _trascina_t := {}          # dito -> ultimo trascinamento scritto nel diario

var _sv: SubViewport = null
var _segni: Control = null
var _dim := Vector2i.ZERO
var _scala := 1.0              # px del video per punto dello schermo
var _t := 0.0                  # secondi veri dall'inizio
var _prossimo := 0.0
var _chiesto := false          # la SubViewport disegna in questo fotogramma: leggerla al prossimo
var _t_chiesto := 0.0
var _letture := 0              # letture dalla GPU in corso
var _mutex := Mutex.new()
var _pronti: Array = []        # JPEG fatti dai thread, da mettere in fila
var _spento := false
var _uscito := false           # fuori dall'albero: niente compiti nuovi
var compiti: Array[int] = []   # compiti di WorkerThreadPool non ancora aspettati
var _ultimo_us := 0            # orologio vero all'ultimo fotogramma giocato (0 = in pausa)
var _costo_us := 0             # tempo del registratore sul fotogramma (per sapere quanto pesa sul telefono)
var _costo_n := 0


func _ready() -> void:
	if DisplayServer.get_name() == "headless" or RenderingServer.get_rendering_device() == null:
		_spento = true # niente GPU (prove senza schermo): solo il diario
		return
	var vis := get_viewport().get_visible_rect().size
	_scala = float(LARGO) / maxf(vis.x, 1.0)
	_dim = Vector2i(LARGO, int(round(vis.y * _scala / 2.0)) * 2)
	_sv = SubViewport.new()
	_sv.size = _dim
	_sv.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_sv.transparent_bg = false
	_sv.disable_3d = true
	add_child(_sv)
	var schermo := TextureRect.new()
	schermo.texture = get_viewport().get_texture()
	schermo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	schermo.stretch_mode = TextureRect.STRETCH_SCALE
	schermo.size = Vector2(_dim)
	_sv.add_child(schermo)
	_segni = Control.new()
	_segni.size = Vector2(_dim)
	_segni.draw.connect(_disegna_dita)
	_sv.add_child(_segni)


func _process(_delta: float) -> void:
	var t0 := Time.get_ticks_usec()
	var gioca := not attivo.is_valid() or bool(attivo.call())
	# secondi veri giocati: il rallenty del gioco non li cambia, la pausa (mentre si scrive il report) non conta
	if gioca and _ultimo_us > 0:
		_t += minf((t0 - _ultimo_us) / 1000000.0, 0.25)
	_ultimo_us = t0 if gioca else 0
	_metti_pronti()
	if not gioca:
		_chiesto = false
		return
	_passo()
	_costo_us += Time.get_ticks_usec() - t0
	_costo_n += 1


func _passo() -> void:
	if _spento:
		return
	if _chiesto: # disegnata nel fotogramma prima: lettura senza fermare il gioco
		_chiesto = false
		_leggi()
	if _t >= _prossimo and _letture < 3:
		_prossimo = _t + 1.0 / FPS
		_segni.queue_redraw()
		_sv.render_target_update_mode = SubViewport.UPDATE_ONCE
		_chiesto = true
		_t_chiesto = _t


func _input(event: InputEvent) -> void:
	if attivo.is_valid() and not bool(attivo.call()):
		return
	if event is InputEventScreenTouch:
		var e := event as InputEventScreenTouch
		if e.pressed:
			dita[e.index] = e.position
		else:
			dita.erase(e.index)
			_trascina_t.erase(e.index)
		scrivi("tocco %s dito %d a (%.0f, %.0f)" % ["giù" if e.pressed else "su", e.index, e.position.x, e.position.y])
	elif event is InputEventScreenDrag:
		var d := event as InputEventScreenDrag
		dita[d.index] = d.position
		if _t - float(_trascina_t.get(d.index, -1.0)) >= TRASCINA_OGNI:
			_trascina_t[d.index] = _t
			scrivi("trascina dito %d a (%.0f, %.0f)" % [d.index, d.position.x, d.position.y])


func scrivi(testo: String) -> void:
	diario.append({"t": _t, "testo": testo})
	while not diario.is_empty() and _t - float(diario[0].t) > DURATA:
		diario.pop_front()


## evento del motore (gioco.gd _eventi): tipo e i campi semplici
func evento(e: Dictionary, tempo_partita: float) -> void:
	scrivi("evento %s · %s · %s" % [e.get("type", "?"), _minuto(tempo_partita), _semplici(e, ["type"])])


## comando dato al motore (registrazione.gd)
func comando(nome: String, args: Array) -> void:
	scrivi("comando %s %s" % [nome, _semplici(args)])


## diario degli ultimi secondi, con l'ora rispetto ad adesso (−3.20 s = 3,2 s prima della pausa)
func righe() -> String:
	var out := PackedStringArray()
	out.append("Ultimi %.0f secondi veri (tempi rispetto alla pausa):" % DURATA)
	if stato.is_valid():
		out.append("Alla pausa: " + String(stato.call()))
	for r: Dictionary in diario:
		if _t - float(r.t) > DURATA:
			continue
		out.append("%6.2f s  %s" % [float(r.t) - _t, r.testo])
	out.append("Video: %d fotogrammi, %d×%d, %d al secondo; registratore %.2f ms per fotogramma" % [fotogrammi.size(),
		_dim.x, _dim.y, int(FPS), _costo_us / 1000.0 / maxf(_costo_n, 1)])
	return "\n".join(out)


## scrive il video degli ultimi secondi (AVI MJPEG): false se non c'è niente da scrivere
func salva_avi(percorso: String) -> bool:
	_metti_pronti()
	if fotogrammi.is_empty():
		return false
	var jpgs: Array = []
	for f: Dictionary in fotogrammi:
		jpgs.append(f.jpg)
	var file := FileAccess.open(percorso, FileAccess.WRITE)
	if file == null:
		return false
	file.store_buffer(Avi.mjpeg(jpgs, _dim.x, _dim.y, FPS))
	file.close()
	return true


# ---------------------------------------------------------------- lettura dalla GPU e JPEG
func _leggi() -> void:
	var rd := RenderingServer.get_rendering_device()
	var tex := RenderingServer.texture_get_rd_texture(_sv.get_texture().get_rid())
	if not tex.is_valid():
		return
	var t := _t_chiesto
	_letture += 1
	var err := rd.texture_get_data_async(tex, 0, func(dati: PackedByteArray) -> void:
		_letture -= 1
		_comprimi(dati, t))
	if err != OK:
		_letture -= 1


func _comprimi(dati: PackedByteArray, t: float) -> void:
	var w := _dim.x
	var h := _dim.y
	if _uscito:
		return
	compiti.append(WorkerThreadPool.add_task(func() -> void:
		var img: Image = null
		if dati.size() == w * h * 4:
			img = Image.create_from_data(w, h, false, Image.FORMAT_RGBA8, dati)
		elif dati.size() == w * h * 8: # schermo HDR (16 bit per canale)
			img = Image.create_from_data(w, h, false, Image.FORMAT_RGBAH, dati)
		if img == null:
			return
		img.convert(Image.FORMAT_RGB8)
		var jpg := img.save_jpg_to_buffer(QUALITA)
		_mutex.lock()
		_pronti.append({"t": t, "jpg": jpg})
		_mutex.unlock()))


## compiti dei thread finiti: vanno sempre aspettati (WorkerThreadPool tiene le loro risorse finché non si fa;
## senza, 12 al secondo, la memoria cresceva per tutta la partita e su iPhone il gioco si chiudeva, Luis 2026-12-15)
func _chiudi_compiti(tutti := false) -> void:
	var resto: Array[int] = []
	for id: int in compiti:
		if tutti or WorkerThreadPool.is_task_completed(id):
			WorkerThreadPool.wait_for_task_completion(id)
		else:
			resto.append(id)
	compiti = resto


func _exit_tree() -> void:
	# niente thread che scrive in un nodo già liberato
	_uscito = true
	_chiudi_compiti(true)


func _metti_pronti() -> void:
	_chiudi_compiti()
	_mutex.lock()
	var nuovi := _pronti
	_pronti = []
	_mutex.unlock()
	if not nuovi.is_empty():
		fotogrammi.append_array(nuovi)
		fotogrammi.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a.t) < float(b.t))
	while not fotogrammi.is_empty() and _t - float(fotogrammi[0].t) > DURATA:
		fotogrammi.pop_front()


func _disegna_dita() -> void:
	for p: Vector2 in dita.values():
		var q := p * _scala
		_segni.draw_circle(q, TOCCO_R, Color(1, 1, 1, 0.45))
		_segni.draw_arc(q, TOCCO_R, 0.0, TAU, 20, Color(0, 0, 0, 0.8), 1.5)


# ---------------------------------------------------------------- testo
## una riga sullo stato della partita: tempo, punteggio, fase, pallone, controllato
static func stato_partita(m: Object, me: int, velocita: float) -> String:
	var b: Variant = m.ball
	var pal := "?"
	if b != null:
		pal = "pallone (%.1f, %.1f, h %.1f)" % [b.x, b.y, b.h]
		if b.owner != null:
			pal += " di " + _semplici(b.owner)
	var c: Variant = m.ctrl[me]
	var testa := "%s · %d-%d · fase %s · io squadra %d · %s · controllato %s · velocità %.2f" % [_minuto(float(m.time)),
		m.score[0], m.score[1], m.phase, me, pal, _semplici(c) if c != null else "nessuno", velocita]
	return testa + "\n" + "\n".join(posizioni(m))


## dove sono tutti alla pausa (Luis 2026-12-14, report di fuorigioco): linea del fuorigioco di ogni squadra, poi un
## giocatore per riga con posizione, velocità, meta dell'IA e stato (la squadra 0 attacca verso +y)
static func posizioni(m: Object) -> PackedStringArray:
	var righe := PackedStringArray()
	if m.has_method("offsideY"):
		righe.append("  linea del fuorigioco: per la squadra 0 y %.1f · per la squadra 1 y %.1f" % [m.offsideY(0), m.offsideY(1)])
	# squadre: modulo e stili; giocatori: compito e istruzioni del posto (Luis 2026-12-14: "devi sapere se il giocatore
	# fa un movimento sensato per le istruzioni oppure no")
	var sq: Variant = m.get("teams")
	if sq is Array:
		for t in (sq as Array).size():
			var d: Variant = sq[t]
			if d is Dictionary:
				righe.append("  squadra %d: modulo %s · attacco %s · difesa %s" % [t, d.get("formation", "-"),
					d.get("stileAtt", "-"), d.get("stileDif", "-")])
	var gio: Variant = m.get("players")
	if not gio is Array:
		return righe
	for p: Variant in gio:
		if p == null:
			continue
		var istr: Variant = p.src.get("istr") if p.get("src") is Dictionary else null
		righe.append("  %s %s · (%.1f, %.1f) v (%.1f, %.1f) · meta (%.1f, %.1f) · %s%s" % [_semplici(p), p.get("ruolo"),
			p.x, p.y, p.vx, p.vy, p.tx, p.ty, p.state,
			(" · istruzioni " + _semplici(istr)) if istr is Dictionary and not (istr as Dictionary).is_empty() else ""])
	return righe


static func _minuto(t: float) -> String:
	return "%d:%02d" % [int(t) / 60, int(t) % 60]


## i valori semplici (numeri, testi, vettori) di un evento o degli argomenti di un comando; i giocatori col loro indice
static func _semplici(v: Variant, salta: Array = []) -> String:
	if v is Dictionary:
		var parti := PackedStringArray()
		for k: Variant in v:
			if not salta.has(k):
				parti.append("%s=%s" % [k, _semplici(v[k])])
		return "{" + ", ".join(parti) + "}"
	if v is Array:
		var parti := PackedStringArray()
		for x: Variant in v:
			parti.append(_semplici(x))
		return "[" + ", ".join(parti) + "]"
	if v is float:
		return "%.2f" % v
	if v is Object:
		if not is_instance_valid(v):
			return "oggetto"
		var i: Variant = v.get("i")
		if i == null:
			return "oggetto"
		return "%s (n.%s, squadra %s)" % [v.get("name"), i, v.get("team")]
	return str(v)


## file AVI con fotogrammi JPEG (Motion JPEG): intestazione, fotogrammi, indice
class Avi:
	static func mjpeg(jpgs: Array, w: int, h: int, fps: float) -> PackedByteArray:
		var movi := StreamPeerBuffer.new()
		var idx := StreamPeerBuffer.new()
		var piu_grande := 0
		for j: PackedByteArray in jpgs:
			var off := 4 + movi.get_position()
			movi.put_data("00dc".to_ascii_buffer())
			movi.put_32(j.size())
			movi.put_data(j)
			if j.size() % 2 == 1:
				movi.put_8(0)
			idx.put_data("00dc".to_ascii_buffer())
			idx.put_32(0x10)
			idx.put_32(off)
			idx.put_32(j.size())
			piu_grande = maxi(piu_grande, j.size())
		var n := jpgs.size()
		var avih := StreamPeerBuffer.new()
		for x: int in [int(round(1000000.0 / fps)), piu_grande * int(ceil(fps)), 0, 0x10, n, 0, 1, piu_grande, w, h, 0, 0, 0, 0]:
			avih.put_32(x)
		var strh := StreamPeerBuffer.new()
		strh.put_data("vidsMJPG".to_ascii_buffer())
		strh.put_32(0)
		strh.put_16(0)
		strh.put_16(0)
		for x: int in [0, 1000, int(round(fps * 1000.0)), 0, n, piu_grande, -1, 0]:
			strh.put_32(x)
		for x: int in [0, 0, w, h]:
			strh.put_16(x)
		var strf := StreamPeerBuffer.new()
		strf.put_32(40)
		strf.put_32(w)
		strf.put_32(h)
		strf.put_16(1)
		strf.put_16(24)
		strf.put_data("MJPG".to_ascii_buffer())
		for x: int in [w * h * 3, 0, 0, 0, 0]:
			strf.put_32(x)
		var strl := _lista("strl", _pezzo("strh", strh.data_array) + _pezzo("strf", strf.data_array))
		var hdrl := _lista("hdrl", _pezzo("avih", avih.data_array) + strl)
		var corpo := "AVI ".to_ascii_buffer() + hdrl + _lista("movi", movi.data_array) + _pezzo("idx1", idx.data_array)
		return _pezzo("RIFF", corpo)

	static func _pezzo(fcc: String, dati: PackedByteArray) -> PackedByteArray:
		var b := StreamPeerBuffer.new()
		b.put_data(fcc.to_ascii_buffer())
		b.put_32(dati.size())
		b.put_data(dati)
		if dati.size() % 2 == 1:
			b.put_8(0)
		return b.data_array

	static func _lista(tipo: String, dati: PackedByteArray) -> PackedByteArray:
		return _pezzo("LIST", tipo.to_ascii_buffer() + dati)
