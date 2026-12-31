// Ciocche 3D dei capelli da vicino (scripts/partita/ciocche.gd): solide, niente buchi né trasparenze.
// UV.x = da un lato all'altro della ciocca, UV.y = dalla radice alla punta; COLOR.g = tono della ciocca,
// COLOR.b = altezza sulla testa (per le punte colorate)
shader_type spatial;
#ifndef LIVELLO
#define LIVELLO 0   // 1 = versione leggera (scripts/partita/shader_livelli.gd)
#endif
render_mode diffuse_lambert, specular_disabled, cull_disabled;   // niente riflesso vero: sulle punte sottili erano puntini bianchi

instance uniform vec4 colore : source_color = vec4(0.11, 0.08, 0.06, 1.0);
instance uniform vec4 pelle : source_color = vec4(0.94, 0.79, 0.65, 1.0);
instance uniform vec4 punte : source_color = vec4(0.0);

const float RADICE = 0.62;     // quanto è scura la radice (ombra tra le ciocche)
const float PELI = 0.13;       // righe sottili lungo la ciocca

float hash12(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

#if LIVELLO > 0
void fragment() {
	vec2 u = clamp(UV, 0.0, 1.0);
	vec3 c = sqrt(colore.rgb) * mix(RADICE, 1.06, smoothstep(0.0, 0.55, u.y)) * (0.86 + 0.26 * clamp(COLOR.g, 0.0, 1.0));
	ALBEDO = c * c;
	ROUGHNESS = 1.0;
}
#else
void fragment() {
	// su una ciocca più sottile di un pixel i valori interpolati escono dal triangolo (col bordo morbido MSAA): senza
	// limiti il colore diventava enorme, puntini bianchi nei capelli da lontano
	vec2 u = clamp(UV, 0.0, 1.0);
	vec2 t = clamp(COLOR.gb, 0.0, 1.0);
	vec3 hs = sqrt(colore.rgb);
	if (punte.a > 0.5) {
		hs = mix(hs, sqrt(punte.rgb), smoothstep(0.62, 0.35, t.y));
	}
	float l = dot(hs, vec3(0.299, 0.587, 0.114));
	float fine = 1.0 - smoothstep(0.05, 0.25, fwidth(u.x) * 7.0);
	float riga = hash12(vec2(floor(u.x * 9.0), floor(t.x * 997.0))) - 0.5;
	float bordo = abs(u.x - 0.5) * 2.0;
	vec3 c = hs * mix(RADICE, 1.06, smoothstep(0.0, 0.55, u.y));
	c *= 0.86 + 0.26 * t.x;                 // ogni ciocca un po' diversa
	c *= 1.0 - 0.2 * bordo * bordo;             // più scura ai lati: si stacca da quella accanto
	c *= 1.0 + PELI * riga * 2.0 * fine;
	c += (0.045 + 0.05 * (1.0 - l)) * (1.0 - bordo) * smoothstep(0.15, 0.5, u.y) * hs;
	ALBEDO = c * c;
	ROUGHNESS = 1.0;
}
#endif
