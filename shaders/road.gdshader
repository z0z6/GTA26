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
	float grain = h21(floor(p * 26.0)) - 0.5;
	vec3 col;
	float road = 0.0;
	if (v_kind < 0.2) {
		if (UV2.y > 0.5) {                                 // chodnik z kostki i kraweznik
			vec2 f = fract(p * 2.4);
			float line = min(step(f.x, 0.06) + step(f.y, 0.06), 1.0);
			col = vec3(0.70, 0.68, 0.63) * (0.94 + 0.08 * h21(floor(p * 2.4))) - vec3(0.06) * line;
		} else {                                           // pobocze: zwir i trawa
			col = mix(vec3(0.55, 0.52, 0.42), vec3(0.42, 0.52, 0.28), smoothstep(0.35, 0.65, fbm(p * 2.2)));
			col += grain * 0.06;
		}
		road = 0.35;
	} else if (v_kind < 0.5) {
		float k = UV2.y;
		vec3 base = k < 2.5 ? vec3(0.27, 0.28, 0.30) : (k < 5.5 ? vec3(0.32, 0.33, 0.35) : vec3(0.40, 0.40, 0.41));
		col = base * (0.88 + 0.22 * fbm(p * 1.5)) + grain * 0.035;
		float patch_ = smoothstep(0.66, 0.70, vnoise(p * 0.55 + 40.0)) * smoothstep(0.4, 0.6, vnoise(p * 3.0));
		col = mix(col, col * 0.78, patch_);                // laty po dziurach
		float crack = smoothstep(0.018, 0.0, abs(fbm(p * 1.1 + 9.0) - 0.5));
		col *= 1.0 - 0.25 * crack * step(1.5, k);
		road = 1.0;
	} else if (v_kind < 0.8) {
		col = vec3(0.90, 0.89, 0.84) * (0.86 + 0.16 * vnoise(p * 9.0));
		road = 0.6;
	} else if (UV2.y < 7.5) {
		col = mix(vec3(0.60, 0.52, 0.38), vec3(0.50, 0.46, 0.33), fbm(p * 1.8)) + grain * 0.06;
	} else {
		vec2 f = fract(p * 3.2);
		col = vec3(0.72, 0.68, 0.62) * (0.93 + 0.09 * h21(floor(p * 3.2))) - vec3(0.05) * min(step(f.x, 0.07) + step(f.y, 0.07), 1.0);
	}
	vec2 sdir = normalize(vec2(0.6, 0.45));
	float sh = 0.0;
	for (int i = 1; i <= 3; i++) sh += texture(covtex, (p - sdir * float(i) * 0.5 - win_o) / G_WIN).r;
	col *= 1.0 - 0.34 * clamp(sh / 3.0, 0.0, 1.0);
	ALBEDO = to_lin(wet_surface(col, p, road, wetness, TIME));
}
