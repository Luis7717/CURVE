// Ciocche dei capelli visti da vicino (Luis 2026-12-28, "migliorare volto e capelli": prima erano una calotta liscia col
// bordo a dentini): STRATI copie della calotta sempre più in fuori (scripts/partita/capelli.gd ciocche_per), ognuna
// tagliata dove le ciocche sono già finite. Insieme sembrano capelli con spessore e il contorno non è più una riga.
// COLOR.r = taglio / 32, COLOR.g = altezza dello strato (0..1]; CUSTOM0.xyz = punto della calotta (in raggi della testa)
shader_type spatial;
render_mode diffuse_lambert, specular_schlick_ggx, cull_back;

instance uniform vec4 colore : source_color = vec4(0.11, 0.08, 0.06, 1.0);
instance uniform vec4 pelle : source_color = vec4(0.94, 0.79, 0.65, 1.0);
instance uniform vec4 punte : source_color = vec4(0.0);

const float CORTE_K = 34.0;      // corti e spazzola: ciuffetti per raggio della testa
const float RICCI_K = 9.5;       // ricci e afro: riccioli per raggio
const vec2 PETTINATE_K = vec2(150.0, 5.0);   // pettinati: ciocche intorno alla testa, pezzi dalla cima al bordo
const float BORDO_V = 0.86;      // UV2.y dell'attaccatura

varying float taglio_v;
varying float alto;
varying vec3 radice;

void vertex() {
	taglio_v = floor(COLOR.r * 32.0 + 0.5);
	alto = COLOR.g;
	radice = CUSTOM0.xyz;
}

float hash13(vec3 p) {
	p = fract(p * 0.1031);
	p += dot(p, p.zyx + 31.32);
	return fract((p.x + p.y) * p.z);
}

void fragment() {
	float taglio = floor(taglio_v + 0.5);
	float v = UV2.y;
	float az = abs(-180.0 + 360.0 * (UV2.x - 0.01) / 0.76);
	bool ricci = taglio == 8.0 || taglio == 9.0;
	bool corti = taglio == 2.0 || taglio == 3.0 || taglio == 7.0;
	bool extra = UV2.x > 0.8;   // coda e crocchia (l'elastico è a v 0,06-0,14)
	bool trecce = taglio == 14.0;
	// verso l'attaccatura le ciocche si accorciano; nei tagli sfumati anche ai lati e dietro
	float bordo = smoothstep(BORDO_V, BORDO_V - (ricci ? 0.05 : 0.14), v);
	if (extra) {
		bordo = smoothstep(0.13, 0.24, v) * smoothstep(1.0, 0.85, v);
	} else if (taglio == 6.0) {
		bordo = smoothstep(BORDO_V, 0.6, v);   // cresta: più alta in cima
	} else if (!ricci && taglio != 10.0 && taglio != 11.0 && taglio != 15.0 && !trecce) {
		bordo *= 1.0 - smoothstep(40.0, 80.0, az) * smoothstep(0.4, 0.74, v);
	} else if (!ricci) {
		bordo = max(bordo, 0.35);
	}
	if (trecce) {
		float x = fract((UV2.x - 0.01) / 0.76 * 12.0) * 2.0 - 1.0;
		float y = max(0.0, (v - 0.74) / 0.12);
		bordo = sqrt(max(0.0, 1.0 - y * y - x * x * step(0.001, y)));
	}
	if (bordo < alto) {
		discard;   // qui nessuna ciocca arriva a questo strato: niente conti
	}
	float lungo;      // fin dove arriva la ciocca in questo punto (0..1)
	float tono;
	if (trecce) {
		// treccine: una ogni 30 gradi, tonde, con le maglie a V
		float x = fract((UV2.x - 0.01) / 0.76 * 12.0) * 2.0 - 1.0;
		float y = v * 17.0 + abs(x) * 0.8;
		tono = hash13(vec3(floor((UV2.x - 0.01) / 0.76 * 12.0), floor(y), floor(x + 1.0)));
		float maglia = abs(fract(y) - 0.5) * 2.0;
		lungo = sqrt(max(0.0, 1.0 - x * x * 1.35)) * (1.0 - 0.45 * maglia * maglia) * (0.85 + 0.15 * tono);
	} else if (ricci) {
		vec3 g = radice * RICCI_K;
		vec3 gi = floor(g);
		float d = 9.0;
		tono = 0.5;
		// solo le 8 celle più vicine (erano 27: da vicino costava il triplo)
		vec3 lato = sign(fract(g) - 0.5);
		for (int z = 0; z <= 1; z++) {
			for (int y = 0; y <= 1; y++) {
				for (int x = 0; x <= 1; x++) {
					vec3 o = gi + vec3(float(x), float(y), float(z)) * lato;
					vec3 c = o + 0.2 + 0.6 * vec3(hash13(o), hash13(o + 19.0), hash13(o + 47.0)) - g;
					float q = dot(c, c);
					if (q < d) {
						d = q;
						tono = hash13(o + 5.0);
					}
				}
			}
		}
		// ricciolo tondo, con dentro il giro del capello
		float r = sqrt(d);
		lungo = (0.55 + 0.45 * tono) * sqrt(max(0.0, 1.0 - r * r * 1.7));
		lungo -= 0.16 * (0.5 + 0.5 * sin(r * 22.0 + tono * 20.0 + radice.y * 30.0));
	} else if (corti) {
		// ciuffetti dritti, appena piegati in avanti e in basso salendo
		vec3 g = (radice + vec3(0.0, 0.05, -0.05) * alto) * CORTE_K;
		vec3 gi = floor(g);
		tono = hash13(gi);
		// (centro spostato a caso: niente quadretti in fila)
		vec3 sp = (vec3(tono, hash13(gi + 7.0), hash13(gi + 13.0)) - 0.5) * 0.5;
		float r = length(fract(g) - 0.5 - sp) * 1.35;
		lungo = (0.45 + 0.55 * tono) * (1.0 - r * r);
	} else {
		// pettinati: ciocche lunghe che vanno dalla cima al bordo, un po' ondulate
		float x = UV2.x * PETTINATE_K.x * (extra ? 1.7 : 1.0) + 0.9 * sin(v * 9.0 + UV2.x * 40.0);
		float cx = floor(x);
		float y = v * PETTINATE_K.y + hash13(vec3(cx, 1.0, 1.0)) * 5.0;
		tono = hash13(vec3(cx, floor(y), 2.0));
		float dentro = abs(fract(x) - 0.5) * 2.0;
		float punta = fract(y);
		lungo = (0.4 + 0.6 * tono) * (1.0 - dentro * dentro) * smoothstep(1.0, 0.7, punta) * smoothstep(-0.1, 0.25, punta);
	}
	if (lungo * bordo < alto) {
		discard;
	}
	vec3 hs = sqrt(colore.rgb);
	if (punte.a > 0.5) {
		hs = mix(hs, sqrt(punte.rgb), smoothstep(0.5, 0.88, v));
	}
	float l = dot(hs, vec3(0.299, 0.587, 0.114));
	// in fondo ombra, in punta luce
	vec3 c = hs * mix(0.72, 1.16, alto) * (0.88 + 0.24 * tono);
	c += vec3(0.05, 0.045, 0.04) * alto * (1.0 - l);
	c *= 1.0 - 0.14 * smoothstep(0.1, BORDO_V, v);
	ALBEDO = c * c;
	ROUGHNESS = 0.62;
	SPECULAR = 0.3;
}
