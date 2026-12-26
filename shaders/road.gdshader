shader_type spatial;
render_mode unshaded, depth_draw_opaque, cull_disabled;
#include "res://shaders/common.gdshaderinc"

// Drogi z wektorow OSM. COLOR.a = rodzaj: 0 chodnik/pobocze, 0.34 jezdnia, 0.67 oznakowanie, 1.0 droga gruntowa lub alejka.
// UV = (wzdluz, w poprzek), UV2 = (polowa szerokosci, podtyp).
uniform sampler2D gridtex : filter_nearest, repeat_disable;
uniform sampler2D covtex : filter_linear, repeat_disable;
uniform vec2 win_o = vec2(0.0);
uniform float wetness : hint_range(0.0, 1.0) = 0.6;
varying vec3 v_w;
varying float v_kind;

void vertex() {
	v_w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_kind = COLOR.a;
}

void fragment() {
	vec2 p = v_w.xz;
	vec2 dx = dFdx(p);
	vec2 dy = dFdy(p);
	vec2 ux = dFdx(UV);
	vec2 uy = dFdy(UV);
	float hw = UV2.x;
	float v = UV.y;
	float av = abs(v);
	bool disc = UV.x == 0.0 && UV.y == 0.0;
	vec3 col;
	float road = 0.0;
	float macro = 0.92 + 0.16 * fbm(p * 0.21 + 2.0);
	if (v_kind < 0.2) {
		if (UV2.y > 0.5) {                                  // chodnik: plyty 50 x 50 cm wzdluz ulicy, krawezniki i obrzeza
			const float K = 0.54;
			col = disc ? surf_at(L_SLABS, p * K, dx * K, dy * K) : surf_at(L_SLABS, UV * K + h21(floor(p / 40.0)), ux * K, uy * K);
			col *= macro * 1.02;
			if (!disc) {
				float inner = av - (hw - 0.42);
				float kerb = 1.0 - smoothstep(0.034, 0.040, inner);
				float jt = smoothstep(0.0, 0.012, abs(fract(UV.x / 0.23) - 0.5) * 0.23);
				vec3 kc = surf_at(L_PLASTER, UV * 1.1, ux * 1.1, uy * 1.1) * vec3(1.42, 1.40, 1.34) * mix(0.62, 1.0, jt);
				col = mix(col, kc, kerb);
				col *= 1.0 - 0.5 * (1.0 - smoothstep(0.0, 0.014, abs(inner - 0.040)));
				float ob = hw - av;
				col = mix(col, kc * 0.86, 1.0 - smoothstep(0.016, 0.020, ob));
			}
		} else {                                            // pobocze: ubity zwir przy jezdni, dalej trawa
			vec3 g = surf_free(L_GRASS, p, 2.0, dx, dy) * vec3(1.05, 1.0, 0.82);
			vec3 k = surf_free(L_GRAVEL, p, 1.0, dx, dy);
			float t = disc ? 0.25 : clamp((av - (hw - 0.22)) / 0.22, 0.0, 1.0);
			col = mix(k, g, smoothstep(0.30, 0.62, t + (vnoise(p * 6.0) - 0.5) * 0.7)) * macro;
		}
		road = 0.35;
	} else if (v_kind < 0.5) {
		float k = UV2.y;
		col = surf_free(L_ASPHALT, p, 2.0, dx, dy) * macro;
		col *= vec3(0.98, 1.02, 1.07) * (k < 2.5 ? 1.12 : (k < 5.5 ? 1.34 : 1.5));     // boczne ulice maja starszy, wyplowialy asfalt
		col = mix(col, col * vec3(1.02, 1.0, 0.97), step(2.5, k));
		if (!disc) {
			// laty po robotach: prostokaty nowszego asfaltu z zalana krawedzia
			float ci = floor(UV.x / 3.1);
			vec2 rn = vec2(h21(vec2(ci, 7.0 + floor(hw * 31.0))), h21(vec2(ci, 19.0)));
			if (rn.x < (k < 2.5 ? 0.08 : 0.17)) {
				vec2 c = vec2((ci + 0.5) * 3.1 + (rn.y - 0.5) * 1.2, (fract(rn.x * 91.0) - 0.5) * hw);
				vec2 hs = vec2(0.18 + 0.5 * fract(rn.x * 53.0), 0.10 + 0.22 * fract(rn.y * 17.0));
				vec2 q = abs(UV - c) - hs;
				float sd = max(q.x, q.y) + (vnoise(p * 9.0) - 0.5) * 0.02;
				col = mix(col, surf_at(L_ASPHALT, p * 0.5 + 0.3, dx * 0.5, dy * 0.5) * 1.06, 1.0 - smoothstep(-0.004, 0.004, sd));
				col *= 1.0 - 0.45 * (1.0 - smoothstep(0.004, 0.016, abs(sd)));
			}
			float lane = abs(av - hw * 0.5);
			float tr = exp(-pow((lane - 0.17) / 0.055, 2.0));
			col *= 1.0 - (k < 5.5 ? 0.11 : 0.04) * tr;                         // koleiny wypolerowane kolami
			col *= 1.0 - 0.09 * exp(-pow(lane / 0.045, 2.0));                  // kapiacy olej na srodku pasa
			float dust = smoothstep(hw - 0.17, hw, av + (vnoise(p * 4.0) - 0.5) * 0.10);
			col = mix(col, surf_free(L_GRAVEL, p, 1.0, dx, dy) * 0.82, dust * 0.42);
			col *= 1.0 - 0.30 * (1.0 - smoothstep(0.0, 0.03, hw - av));
		}
		float cr = surf_at(L_UTIL, p * 0.25, dx * 0.25, dy * 0.25).b;
		col *= 1.0 - 0.62 * cr * smoothstep(0.42, 0.60, vnoise(p * 0.23 + 50.0)) * step(0.5, k + 0.2);
		road = 1.0;
	} else if (v_kind < 0.8) {                              // farba: starta tam, gdzie wystaje kruszywo
		vec3 as_ = surf_free(L_ASPHALT, p, 2.0, dx, dy);
		float wear = smoothstep(0.30, 0.62, vnoise(p * 7.0) * 0.55 + vnoise(p * 1.1) * 0.35 + (0.30 - as_.g) * 0.9);
		col = mix(as_ * 1.05, vec3(0.80, 0.79, 0.74) * (0.82 + as_.g * 0.5), 0.48 + 0.47 * wear);
		road = 0.8;
	} else if (UV2.y < 7.5) {                               // polna droga: dwie koleiny i pas trawy
		col = surf_free(L_GRAVEL, p, 1.0, dx, dy) * vec3(0.96, 0.92, 0.84);
		if (!disc) {
			float rut = exp(-pow((av - 0.17) / 0.07, 2.0));
			col *= 1.0 - 0.20 * rut;
			float gr = max(1.0 - smoothstep(0.03, 0.10, av), smoothstep(hw - 0.10, hw, av));
			col = mix(col, surf_free(L_GRASS, p, 2.0, dx, dy), gr * smoothstep(0.30, 0.55, vnoise(p * 3.0) + 0.15));
		}
		col *= macro;
	} else {                                                // alejka z kostki
		const float K = 1.08;
		col = surf_at(L_KOSTKA, p * K + 0.4, dx * K, dy * K) * macro * vec3(1.08, 1.0, 0.93);
	}
	vec2 sdir = normalize(vec2(0.6, 0.45));
	float sh = 0.0;
	for (int i = 1; i <= 3; i++) sh += texture(covtex, (p - sdir * float(i) * 0.22 - win_o) / G_WIN).r;
	col *= 1.0 - (g_sun_on > 0.5 ? 0.10 : 0.26) * clamp(sh / 3.0, 0.0, 1.0);
	ALBEDO = to_lin(wet_surface(col * sun_ground(p), p, road, wetness, TIME));
}
