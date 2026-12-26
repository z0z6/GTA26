shader_type spatial;
render_mode unshaded, depth_draw_opaque, cull_disabled;
#include "res://shaders/common.gdshaderinc"

uniform sampler2D gridtex : filter_nearest, repeat_disable;  // R8: klasa << 4 | podloze (okno wokol kamery)
uniform sampler2D covtex : filter_linear, repeat_disable;    // R8: pokrycie budynkami
uniform vec2 win_o = vec2(0.0);                              // lewy gorny rog okna (kafle swiata)
varying vec3 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

int cls_at(ivec2 t) {
	ivec2 q = clamp(t - ivec2(win_o), ivec2(0), ivec2(int(G_WIN) - 1));
	return int(texelFetch(gridtex, q, 0).r * 255.0 + 0.5) & 15;
}
bool is_road(int c) { return c == 8 || c == 9 || c == 10; }

// Pola: podluzne dzialki, kazda z wlasna uprawa i kierunkiem orki, rozdzielone miedzami.
vec3 fields(vec2 p, vec2 dx, vec2 dy) {
	vec2 w = p + (vec2(vnoise(p * 0.035), vnoise(p * 0.035 + 9.0)) - 0.5) * 9.0;
	vec2 cell = floor(w / 118.0);
	float ang = h21(cell + 5.0) * 3.14159;
	vec2 u = vec2(cos(ang), sin(ang));
	mat2 rot = mat2(vec2(u.x, -u.y), vec2(u.y, u.x));
	vec2 q = rot * w;
	float strip = 9.0 + 10.0 * h21(cell + 17.0);
	float id = floor(q.y / strip);
	float row = floor(q.x / 71.0 + h21(vec2(id, 3.0)));
	float r = h21(vec2(id * 1.7 + cell.x * 7.0, row * 3.1 + cell.y * 5.0));
	vec2 fp = rot * p; vec2 fx = rot * dx; vec2 fy = rot * dy;
	const float K = 0.5;
	vec3 c;
	if (r < 0.30) c = surf_at(L_CROP, fp * K, fx * K, fy * K) * mix(vec3(0.94, 0.98, 0.9), vec3(1.12, 1.08, 1.0), fract(r * 37.0));
	else if (r < 0.55) c = surf_at(L_STUBBLE, fp * K, fx * K, fy * K) * mix(vec3(0.86), vec3(1.05, 1.02, 0.96), fract(r * 53.0));
	else if (r < 0.80) c = surf_at(L_PLOUGH, fp * K, fx * K, fy * K) * mix(vec3(0.95), vec3(1.3, 1.24, 1.16), fract(r * 71.0));
	else c = surf_free(L_GRASS, p, 2.0, dx, dy) * vec3(1.05, 1.02, 0.84);
	c *= 0.88 + 0.24 * fbm(p * 0.11);
	// miedza: trawa miedzy dzialkami i na granicach kompleksow
	float e = min(abs(fract(q.y / strip + 0.5) - 0.5) * strip, abs(fract(q.x / 71.0 + h21(vec2(id, 3.0)) + 0.5) - 0.5) * 71.0);
	vec2 cf = abs(fract(w / 118.0 + 0.5) - 0.5) * 118.0;
	e = min(e, min(cf.x, cf.y) - 0.35);
	float balk = 1.0 - smoothstep(0.10, 0.34, e + (vnoise(p * 5.0) - 0.5) * 0.22);
	return mix(c, surf_free(L_GRASS, p, 2.0, dx, dy) * vec3(0.92, 0.9, 0.72), balk);
}

vec3 water(vec2 p, vec2 dx, vec2 dy) {
	vec2 a = surf_at(L_UTIL, p * 0.31 + vec2(TIME * 0.011, TIME * 0.007), dx * 0.31, dy * 0.31).rg;
	vec2 b = surf_at(L_UTIL, p.yx * 0.83 - vec2(TIME * 0.017, TIME * 0.012), dx.yx * 0.83, dy.yx * 0.83).rg;
	vec2 n = (a + b - 1.0) * 1.35;
	float deep = fbm(p * 0.22 + 3.0);
	vec3 c = mix(vec3(0.155, 0.215, 0.185), vec3(0.105, 0.165, 0.165), deep);
	vec3 N = normalize(vec3(-n.x, 1.0, -n.y));
	vec3 H = normalize(vec3(-0.5, 0.78, -0.4) + vec3(0.0, 1.0, 0.0));
	c += vec3(0.36, 0.47, 0.56) * clamp(0.32 + dot(n, vec2(-0.7, -0.6)), 0.0, 1.0) * 0.55;       // niebo w falach
	c += vec3(1.0, 0.96, 0.86) * pow(max(dot(N, H), 0.0), 90.0) * 0.16;                            // blysk slonca
	return c;
}

vec3 class_color(int c, vec2 p, vec2 dx, vec2 dy) {
	float macro = 0.90 + 0.20 * fbm(p * 0.17 + 7.0);
	if (c == 1) {
		const float KS = 0.54;
		vec3 r = surf_at(L_SLABS, p * KS, dx * KS, dy * KS) * vec3(1.05, 1.03, 0.99);
		return r * macro * (0.94 + 0.12 * vnoise(p * 1.3));
	}
	if (c == 2) {
		float m = smoothstep(0.40, 0.56, fbm(p * 0.45 + 13.0) + 0.05);
		vec3 g = surf_free(L_GRASS, p, 2.0, dx, dy);
		vec3 e = surf_free(L_GRAVEL, p, 1.0, dx, dy) * vec3(0.95, 0.93, 0.88);
		return mix(e, g, m) * macro;
	}
	if (c == 3) { const float K = 0.5; return surf_at(L_CONCRETE, p * K, dx * K, dy * K) * macro * 0.98; }
	if (c == 4) return fields(p, dx, dy);
	if (c == 5) {
		vec3 g = surf_free(L_GRASS, p, 2.0, dx, dy);
		float dry = smoothstep(0.52, 0.80, fbm(p * 0.24 + 31.0));
		return mix(g, g * vec3(1.28, 1.10, 0.86), dry * 0.8) * macro;
	}
	if (c == 6) return surf_free(L_FOREST, p, 2.0, dx, dy) * macro * mix(vec3(0.88, 0.94, 0.84), vec3(1.04, 1.02, 0.96), vnoise(p * 0.3));
	if (c == 7) return water(p, dx, dy);
	if (c == 11) { const float K = 0.3375; return surf_at(L_GRAVES, p * K, dx * K, dy * K) * macro; }
	if (c == 13) return vec3(0.03);
	return vec3(0.6, 0.58, 0.5);
}

void fragment() {
	vec2 p = wpos.xz;
	vec2 dx = dFdx(p);
	vec2 dy = dFdy(p);
	vec2 warp = (vec2(vnoise(p * 2.6), vnoise(p * 2.6 + 7.1)) - 0.5) * 0.22 + (vec2(vnoise(p * 11.0), vnoise(p * 11.0 + 3.1)) - 0.5) * 0.07;
	vec2 pw = p + warp;
	ivec2 t0 = ivec2(floor(pw));
	float w[16];
	for (int i = 0; i < 16; i++) w[i] = 0.0;
	for (int dy = -1; dy <= 1; dy++) {
		for (int dx = -1; dx <= 1; dx++) {
			ivec2 t = t0 + ivec2(dx, dy);
			int c = cls_at(t);
			vec2 d = pw - (vec2(t) + 0.5);
			float k = exp(-dot(d, d) * 1.75);
			float bias = is_road(c) ? 1.25 : 1.0;
			w[c] += k * bias;
		}
	}
	int c1 = 0; int c2 = 0;
	float w1 = -1.0; float w2 = -1.0;
	for (int i = 0; i < 16; i++) {
		if (w[i] > w1) { w2 = w1; c2 = c1; w1 = w[i]; c1 = i; }
		else if (w[i] > w2) { w2 = w[i]; c2 = i; }
	}
	float d = max(w1 - w2, 0.0);
	vec3 col1 = class_color(c1, p, dx, dy);
	vec3 col = col1;
	if (w2 > 0.0 && d < 0.42) {
		// przejscie: kepki trawy i kamyki zachodza na siebie, zamiast prostej linii
		vec3 col2 = class_color(c2, p, dx, dy);
		float bump = (dot(col1, vec3(0.6, 0.9, 0.3)) - dot(col2, vec3(0.6, 0.9, 0.3))) * 0.16;
		col = mix(col2, col1, 0.5 + 0.5 * smoothstep(0.0, 0.10, d + bump));
		if ((c1 == 7) != (c2 == 7)) {
			float shore = 1.0 - smoothstep(0.0, 0.42, d);
			vec3 mud = surf_free(L_GRAVEL, p, 1.0, dx, dy) * vec3(0.52, 0.50, 0.44);
			col = mix(col, mud, shore * (c1 == 7 ? 0.55 : 0.85));
		} else {
			col *= 1.0 - 0.14 * (1.0 - smoothstep(0.0, 0.14, d));
		}
	}

	// przyciemnienie przy scianach (wlasciwe cienie rysuje shadow_bld.gdshader)
	vec2 sdir = normalize(vec2(0.6, 0.45));
	float sh = 0.0;
	for (int i = 1; i <= 3; i++) {
		vec2 q = (p - sdir * float(i) * 0.22 - win_o) / G_WIN;
		sh += texture(covtex, q).r;
	}
	sh /= 3.0;
	col *= 1.0 - (g_sun_on > 0.5 ? 0.10 : 0.26) * clamp(sh, 0.0, 1.0);

	ALBEDO = to_lin(apply_night(col * sun_ground(p), p));
}
