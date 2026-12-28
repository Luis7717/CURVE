// Capelli del giocatore (mesh di scripts/partita/capelli.gd, porting di src/hair3d.js), un materiale per tutti.
// La tinta è quella del web (paintHairTex): assets/textures/capelli_tinta.png (tools/make-godot-tex.mjs) dice per ogni
// pixel quanto c'è di tre colori, R = capelli, G = lucentezza, B = pelle (il resto è nero), e qui si mescolano col
// colore dei capelli e della pelle del giocatore (per istanza). Le miscele si fanno in sRGB come il canvas del web.
// UV2 = uv della zona della tinta del web (0..1): l'elastico di coda e chignon sta in una fascia fissa.
// Luce come la pelle del web (Lambert, opaco): niente trasparenze.
shader_type spatial;
render_mode diffuse_lambert, specular_schlick_ggx;

instance uniform vec4 colore : source_color = vec4(0.11, 0.08, 0.06, 1.0);
instance uniform vec4 pelle : source_color = vec4(0.94, 0.79, 0.65, 1.0);
instance uniform vec4 punte : source_color = vec4(0.0);   // sfumati (2026-11-22): colore delle punte se a = 1
uniform sampler2D tinta : hint_default_white, filter_linear_mipmap, repeat_disable;

const vec2 EXTRA_U = vec2(0.81, 1.01);    // pezzi in più (TEX_EXTRA del web, col margine)
const float RISVOLTO_V = 0.9;             // risvolto interno (TEX_UNDER del web e oltre)
const float VOLUME_CIMA = 0.1;            // più chiari in cima...
const float VOLUME_BORDO = 0.16;          // ... più scuri verso il bordo (sRGB)
const float VOLUME_TAGLIO = 0.22;         // più scuri visti di taglio (contorno meno "di plastica")
const vec2 ELASTICO_V = vec2(0.06, 0.14); // TEX_TIE del web
// capelli più veri (Luis 2026-12-03, confronto con foto vere di tagli da Wikimedia Commons): nelle foto i capelli corti
// stanno attaccati alla testa e ai lati sfumano fino alla pelle (fade), l'attaccatura è fatta di peli e non è una riga
// netta, ci sono ciocche sottili di colore un po' diverso, i ricci sono grumi con ombre in mezzo.
const float CIOCCHE = 220.0;      // ciocche intorno alla testa (UV2.x da 0 a 1)
const float CIOCCHE_VAR = 0.22;   // differenza di colore tra le ciocche
const float BORDO_ROTTO = 0.1;   // attaccatura: fascia (in UV2.y) dove i capelli si diradano peli per peli
const float CIOCCHE_BORDO = 700.0; // ... e quanto sono fitti lì (2026-12-28: con 220 il bordo era a dentini)
const float PUNTA_CUNEO = 0.9;    // ciocche a punta: quanto prima finiscono ai lati della ciocca
const float FADE_DA = 0.42;       // tagli corti: ai lati e dietro i capelli si diradano da qui (UV2.y) al bordo...
const float FADE_LATI = 40.0;     // ... da questo angolo dal davanti (gradi; davanti l'attaccatura resta) ...
const float FADE_PIENO = 80.0;    // ... piena da questo
const float RICCI_K = 64.0;       // ricci: grumi intorno alla testa
const float RICCI_OMBRA = 0.3;    // ricci: ombra tra un grumo e l'altro

varying float taglio_v;

void vertex() {
	taglio_v = floor(COLOR.r * 32.0 + 0.5);
}

float hash12(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

// tagli corti con la sfumatura ai lati (corti, spazzola, ciuffo, riga, punte, coda, chignon, indietro)
bool con_fade(float t) {
	return t == 2.0 || t == 3.0 || t == 4.0 || t == 5.0 || t == 7.0 || t == 12.0 || t == 13.0 || t == 16.0;
}

void fragment() {
	// il varying arriva interpolato (1,9999 invece di 2 su qualche pixel): si arrotonda, se no a puntini il taglio
	// non viene riconosciuto e la sfumatura si spegne
	float taglio = floor(taglio_v + 0.5);
	bool calotta = UV2.x < EXTRA_U.x;
	float dettaglio = 1.0 - smoothstep(0.0015, 0.006, length(fwidth(UV2)));   // da lontano niente peli (sfarfallio)
	// ciocche: ognuna ha la sua lunghezza (punte a pettine all'attaccatura, non una riga netta)
	float ciocca = floor(UV2.x * CIOCCHE);
	float lungo = hash12(vec2(ciocca, 3.0)) * 0.7 + hash12(vec2(ciocca, floor(UV2.y * 14.0))) * 0.3;
	float pelo = floor(UV2.x * CIOCCHE_BORDO);
	float lungo_b = hash12(vec2(pelo, 3.0)) * 0.7 + lungo * 0.3;
	float fade = 0.0;   // quanto la sfumatura ai lati ha già portato i capelli verso la pelle (0..1)
	if (calotta) {
		float v = UV2.y;
		if (con_fade(taglio)) {
			float az = abs(-180.0 + 360.0 * (UV2.x - 0.01) / 0.76);
			fade = smoothstep(FADE_LATI, FADE_PIENO, az) * smoothstep(FADE_DA, 0.86, min(v, 0.86));
		}
		float dirada = smoothstep(0.86 - BORDO_ROTTO, 0.86, min(v, 0.86));
		if (taglio == 14.0 && v > 0.74) {   // ogni treccina finisce tonda
			float x = fract((UV2.x - 0.01) / 0.76 * 12.0) * 2.0 - 1.0;
			float y = (v - 0.74) / 0.12;
			if (x * x + y * y > 1.0) {
				discard;
			}
		}
		if (v > RISVOLTO_V && (taglio == 10.0 || taglio == 11.0 || taglio == 14.0)) {
			discard;   // capelli che cadono: il risvolto restava come un filo scuro staccato davanti al viso
		}
		if (v > RISVOLTO_V) {
			dirada = con_fade(taglio) ? 1.0 : 0.0;   // nei tagli sfumati il risvolto non chiude la sfumatura
		}
		// punta della ciocca a cuneo: ai lati della ciocca finisce prima (niente denti quadrati)
		float punta = abs(fract(UV2.x * CIOCCHE_BORDO) - 0.5) * PUNTA_CUNEO * dirada;
		bool spesso = taglio == 8.0 || taglio == 9.0;   // ricci e afro: calotta spessa, dai buchi si vedrebbe lo sfondo
		if (!spesso && dirada > 0.0 && lungo_b - punta < dirada * mix(0.5, 1.0, dettaglio)) {
			discard;
		}
	}
	vec3 k = texture(tinta, UV).rgb;
	vec3 hs = sqrt(colore.rgb);   // sRGB (circa)
	if (punte.a > 0.5) {
		// sfumato: verso il bordo della calotta (UV2.y in giù) e lungo coda e trecce il colore passa a quello delle punte
		float verso = UV2.x < EXTRA_U.x ? smoothstep(0.5, 0.88, UV2.y) : smoothstep(0.45, 0.98, UV2.y);
		hs = mix(hs, sqrt(punte.rgb), verso);
	}
	vec3 ss = sqrt(pelle.rgb);
	float l = dot(hs, vec3(0.299, 0.587, 0.114));
	vec3 lampo = l > 0.6 ? vec3(1.0) : vec3(1.0, 0.945, 0.863);   // #fff1dc
	vec3 shine = mix(hs, lampo, 0.16 + 0.22 * (1.0 - l));
	vec3 c = k.r * hs + k.g * shine + k.b * ss;
	// risvolto sotto il bordo: nel web è scuro, ma qui dal davanti se ne vedeva un filo (riga scura all'attaccatura):
	// prende il colore del bordo della calotta
	if (UV2.x < EXTRA_U.x && UV2.y > RISVOLTO_V) {
		c = hs * 0.86;
	}
	if (UV2.x > EXTRA_U.x && UV2.y > ELASTICO_V.x && UV2.y < ELASTICO_V.y) {
		c = l < 0.25 ? vec3(0.722, 0.196, 0.227) : vec3(0.149, 0.149, 0.173);   // #b8323a / #26262c
	}
	// volume (2026-11-26, "capelli a casco"): la calotta si scurisce verso il bordo e la nuca e prende luce in cima,
	// i bordi visti di taglio si ammorbidiscono verso il colore dei capelli in ombra. Forma e frangia non cambiano.
	if (calotta) {
		c *= mix(1.0 + VOLUME_CIMA, 1.0 - VOLUME_BORDO, smoothstep(0.1, 0.86, UV2.y));
	}
	if (calotta) {
		// ciocche di colore un po' diverso, punte più chiare
		float cv = hash12(vec2(ciocca, 7.0)) - 0.5;
		c *= 1.0 + CIOCCHE_VAR * cv * mix(0.4, 1.0, dettaglio);
		// ricci (8) e afro (9): grumi tondi con l'ombra in mezzo (celle con un punto a caso ciascuna)
		if (taglio == 8.0 || taglio == 9.0) {
			vec2 g = vec2(UV2.x * RICCI_K, UV2.y * RICCI_K * 0.32);
			vec2 gi = floor(g);
			float d = 9.0;
			for (int y = -1; y <= 1; y++) {
				for (int x = -1; x <= 1; x++) {
					vec2 o = vec2(float(x), float(y));
					vec2 r = o + vec2(hash12(gi + o), hash12(gi + o + 17.0)) - fract(g);
					d = min(d, dot(r, r));
				}
			}
			c *= 1.0 - RICCI_OMBRA * smoothstep(0.15, 0.7, d);
		}
	}
	if (fade > 0.0) {
		// sfumatura (fade): i capelli si accorciano, si vede la pelle con i peli corti
		// sfumatura liscia come nelle foto, appena rigata dalle ciocche (niente puntini: da vicino sembravano sabbia)
		float corto = clamp(fade * (0.9 + 0.2 * hash12(vec2(ciocca, 11.0))), 0.0, 1.0);
		vec3 rasato = mix(ss * 0.93, hs, 0.28);   // pelle con i peli rasati
		c = mix(c, rasato, corto);
	}
	float taglio_luce = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.5);
	c *= 1.0 - VOLUME_TAGLIO * taglio_luce;
	ALBEDO = c * c;
	ROUGHNESS = 0.78;
	SPECULAR = 0.25;
}
