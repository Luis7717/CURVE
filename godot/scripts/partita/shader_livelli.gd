# Versioni più leggere degli shader dei giocatori (Luis 2026-12-31, "Giocatori invisibili" su un Android con Adreno 722).
# Il compilatore di alcuni telefoni rifiuta divisa.gdshader (log: "Couldn't create Vulkan graphics pipelines", errore
# -13) e Godot in quel caso salta il disegno: niente giocatori. Lo stesso file si compila a LIVELLI con #define LIVELLO:
#   0 = com'è sempre stato; 1 = senza la divisa dipinta (ci sono i vestiti 3D) e col viso calcolato una volta sola;
#   2 = viso e occhi semplici, niente tabelle né luce propria; 3 = solo i colori delle zone.
# Quale usare lo decide prova_shader.gd guardando se il giocatore si vede davvero.
extends RefCounted

const FILE := "user://shader_livelli.json"
const MASSIMO := {"divisa": 3, "capelli": 1, "ciocche": 1}
const PERCORSI := {"divisa": "res://shaders/divisa.gdshader", "capelli": "res://shaders/capelli.gdshader",
	"ciocche": "res://shaders/capelli_ciocche.gdshader"}

static var livelli := {"divisa": 0, "capelli": 0, "ciocche": 0}


static func shader(nome: String) -> Shader:
	return variante(nome, int(livelli[nome]))


static func variante(nome: String, livello: int) -> Shader:
	var base: Shader = load(PERCORSI[nome])
	if livello <= 0:
		return base
	var s := Shader.new()
	s.code = "#define LIVELLO %d\n%s" % [mini(livello, MASSIMO[nome]), base.code]
	return s


## telefono + versione: se cambia uno dei due la prova si rifà
static func chiave() -> String:
	return "|".join(PackedStringArray([str(ProjectSettings.get_setting("application/config/version", "")),
		RenderingServer.get_video_adapter_name(), RenderingServer.get_video_adapter_api_version(), OS.get_version()]))


## {"livelli": {...}, "finita": bool, "in_prova": nome} dell'ultima prova su questo telefono, {} se non c'è
static func leggi(percorso := FILE, k := chiave()) -> Dictionary:
	if not FileAccess.file_exists(percorso):
		return {}
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(percorso))
	if not d is Dictionary or str(d.get("chiave", "")) != k or not d.get("livelli") is Dictionary:
		return {}
	var out := {"livelli": {}, "finita": bool(d.get("finita", false)), "in_prova": str(d.get("in_prova", ""))}
	for nome: String in MASSIMO:
		out.livelli[nome] = clampi(int(d.livelli.get(nome, 0)), 0, MASSIMO[nome])
	return out


static func scrivi(finita: bool, in_prova := "", percorso := FILE, k := chiave()) -> void:
	var f := FileAccess.open(percorso, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify({"chiave": k, "livelli": livelli, "finita": finita, "in_prova": in_prova}))
		f.close()


## da dove ricominciare: prova interrotta = il gioco si è chiuso compilando quello shader, si parte dal livello dopo
static func riprendi(d: Dictionary) -> void:
	for nome: String in MASSIMO:
		livelli[nome] = int(d.livelli[nome])
	var rotto := str(d.in_prova)
	if not bool(d.finita) and MASSIMO.has(rotto):
		livelli[rotto] = mini(int(livelli[rotto]) + 1, MASSIMO[rotto])
