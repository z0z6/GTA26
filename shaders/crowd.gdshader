shader_type spatial;
render_mode unshaded, depth_draw_opaque, cull_disabled;
#include "res://shaders/common.gdshaderinc"

// Tlum w MultiMesh: jak object.gdshader, ale animacja kazdej osoby jest w INSTANCE_CUSTOM (faza, zamach, rece w gorze, blysk).
// UV.x = id konczyny: 0 korpus, 1 noga L, 2 noga P, 3 reka L, 4 reka P.
// COLOR.a < 0.75 oznacza powierzchnie swiecaca w nocy (reflektory, lampy).
uniform vec4 tint : source_color = vec4(1.0);
uniform float gloss = 0.0;           // lakier samochodowy: polysk i odbicie nieba
varying vec3 v_l;
varying vec3 v_nrm;
varying vec3 v_w;
varying vec4 v_col;

void vertex() {
	float phase = INSTANCE_CUSTOM.x * 6.28318;
	float swing = INSTANCE_CUSTOM.y;
	float cheer = INSTANCE_CUSTOM.z;
	float bob = 0.02 * swing + 0.07 * cheer;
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
		if (limb > 2.5) a = mix(a, -2.7 + 0.35 * sin(phase * 2.0 + limb), cheer);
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
	VERTEX = v;
}

void fragment() {
	vec3 N = normalize(v_nrm);
	vec3 L = g_sun_dir;
	float vis = mix(gloss > 0.0 ? 0.12 : 0.42, 1.0, sun_vis(v_w, N));            // w cieniu ludzie i auta zostaja odrobine jasniejsi od ziemi, zeby bylo ich widac
	vec3 col = v_col.rgb * tint.rgb * day_light(N, vis) * 1.06;
	if (gloss > 0.0) {
		vec3 H = normalize(L + vec3(0.0, 1.0, 0.0));
		col *= 0.90 + 0.14 * vnoise(v_l.xz * 7.0) - 0.16 * (1.0 - smoothstep(0.08, 0.30, v_l.y));      // kurz i bloto przy progach
		col += vec3(0.50, 0.56, 0.62) * gloss * pow(max(dot(N, H), 0.0), 14.0) * 0.30 * vis;
		if (v_col.a > 0.80 && v_col.a < 0.95)                                                              // szyby: niebo i smuga swiatla
			col += vec3(0.20, 0.26, 0.31) * gloss * (0.35 + 0.65 * smoothstep(0.42, 0.5, vnoise(v_l.xz * vec2(1.4, 3.6) + 4.0)));
	} else {
		col *= 0.92 + 0.15 * vnoise(v_l.xz * 46.0 + v_l.y * 31.0);                                      // splot tkaniny, faktura
	}
	if (night > 0.001) {
		vec3 r = apply_night_obj(col, v_w.xz);
		if (v_col.a < 0.75) r = mix(r, v_col.rgb * 1.5 + vec3(0.2), lamps_on(night) * 0.9);   // reflektory, lampy
		col = r;
	}
	ALBEDO = to_lin(col);
}
