shader_type spatial;
render_mode unshaded, depth_draw_opaque, cull_disabled;
#include "res://shaders/common.gdshaderinc"

// Obiekty z kolorami wierzcholkow: postacie (animacja konczyn), pojazdy, drzewa, przedmioty.
// UV.x = id konczyny: 0 korpus, 1 noga L, 2 noga P, 3 reka L, 4 reka P.
// COLOR.a < 0.75 oznacza powierzchnie swiecaca w nocy (reflektory, lampy).
uniform float phase = 0.0;
uniform float swing = 0.0;
uniform float bob = 0.0;
uniform float flash = 0.0;
uniform vec4 tint : source_color = vec4(1.0);
uniform float gloss = 0.0;           // lakier samochodowy: polysk i odbicie nieba
uniform sampler2D odbicia : filter_linear_mipmap, repeat_disable, hint_default_black;   // niebo w lakierze (tools/blender/odbicia.py): lakier, szyba, chrom
varying vec3 v_curv;
varying vec3 v_l;
varying vec3 v_nrm;
varying vec3 v_w;
varying vec4 v_col;

void vertex() {
	vec3 v = VERTEX;
	vec3 n = NORMAL;
	float limb = UV.x;
	if (limb > 0.5) {
		float s = sin(phase) * swing;
		float sgn = 1.0;
		float py = 0.30;
		if (limb < 1.5) { sgn = 1.0; py = 0.30; }
		else if (limb < 2.5) { sgn = -1.0; py = 0.30; }
		else if (limb < 3.5) { sgn = -0.8; py = 0.50; }
		else { sgn = 0.8; py = 0.50; }
		float a = s * sgn;
		float c = cos(a);
		float sn = sin(a);
		vec3 q = v - vec3(0.0, py, 0.0);
		v = vec3(q.x, q.y * c - q.z * sn, q.y * sn + q.z * c) + vec3(0.0, py, 0.0);
		n = vec3(n.x, n.y * c - n.z * sn, n.y * sn + n.z * c);
	}
	v.y += bob * abs(sin(phase));
	v_nrm = (MODEL_NORMAL_MATRIX * n);
	v_w = (MODEL_MATRIX * vec4(v, 1.0)).xyz;
	v_col = COLOR;
	v_l = VERTEX;
	v_curv = mat3(MODEL_MATRIX) * vec3(VERTEX.x, 0.0, VERTEX.z * 0.55);          // blachy sa lekko wypukle, nie plaskie
	VERTEX = v;
}

void fragment() {
	vec3 N = normalize(v_nrm);
	if (gloss > 0.0) N = normalize(N + v_curv * 0.45);
	vec3 L = g_sun_dir;
	float vis = mix(gloss > 0.0 ? 0.12 : 0.42, 1.0, sun_vis(v_w, N));            // w cieniu ludzie i auta zostaja odrobine jasniejsi od ziemi, zeby bylo ich widac
	vec3 col = v_col.rgb * tint.rgb * day_light(N, vis) * 1.06;
	if (gloss > 0.0) {
		col *= 0.93 + 0.10 * vnoise(v_l.xz * 7.0) - 0.16 * (1.0 - smoothstep(0.08, 0.30, v_l.y));      // kurz i bloto przy progach
		float day = (1.0 - 0.9 * smoothstep(0.1, 0.8, night)) * mix(0.45, 1.0, vis);
		vec2 m = N.xz + v_curv.xz * 0.35 + 0.10 * sin(v_w.xz * 0.45);                                   // chmury przesuwaja sie po masce w czasie jazdy
		m *= min(1.0, 0.97 / max(length(m), 0.001));
		vec2 muv = m * 0.4775 + 0.5;
		vec3 H = normalize(L + vec3(0.0, 1.0, 0.0));
		float hl = pow(max(dot(N, H), 0.0), 60.0) * vis;
		if (v_col.a > 0.80 && v_col.a < 0.95) {                                                            // szyba
			col = col * 0.55 + texture(odbicia, vec2((1.0 + muv.x) / 3.0, muv.y)).rgb * 0.62 * day + vec3(0.9, 0.86, 0.75) * hl * 0.55 * day;
		} else if (v_col.a >= 0.95) {                                                                       // lakier bezbarwny na kolorze
			float dark = smoothstep(0.02, 0.14, max(v_col.r, max(v_col.g, v_col.b)));                      // opony i zderzaki sa matowe
			col += (texture(odbicia, vec2(muv.x / 3.0, muv.y)).rgb * 0.30 + vec3(1.0, 0.95, 0.84) * hl * 0.42) * day * gloss * dark;
		}
	} else {
		col *= 0.92 + 0.15 * vnoise(v_l.xz * 46.0 + v_l.y * 31.0);                                      // splot tkaniny, faktura
	}
	col = mix(col, vec3(1.0), flash);
	if (night > 0.001) {
		vec3 r = apply_night_obj(col, v_w.xz);
		if (v_col.a < 0.75) r = mix(r, v_col.rgb * 1.5 + vec3(0.2), lamps_on(night) * 0.9);   // reflektory, lampy
		col = r;
	}
	ALBEDO = to_lin(col);
}
