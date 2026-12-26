shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled;
#include "res://shaders/common.gdshaderinc"

// Drzewa: trzy pietra korony wyrenderowanej w Blenderze (textures/crowns.webp, tools/blender/drzewa.py) na roznych wysokosciach. UV2.x = pietro. COLOR.rgb = odcien, COLOR.a = numer korony / 8.
// Gdy gracz wejdzie pod drzewo, CALA korona lagodnie sie rozjasnia: bez kropek i bez okregu wokol postaci.
uniform sampler2D crowns : filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec3 fade_pos = vec3(0.0);
uniform bool shadow = false;
uniform float shadow_len = 0.0;
varying float v_fade;
varying vec3 v_w;

void vertex() {
	vec3 o = MODEL_MATRIX[3].xyz;
	float size = length(MODEL_MATRIX[0].xyz);
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float sway = sin(TIME * 1.1 + o.x * 0.7) * 0.012 + sin(TIME * 2.3 + o.z) * 0.006;
	if (shadow) w = vec3(w.x + 0.62 * size * 0.9, 0.058, w.z + 0.50 * size * 0.9);
	else w.xz += vec2(sway, sway * 0.6) * w.y;
	v_w = w;
	v_fade = shadow ? 1.0 : mix(0.24, 1.0, smoothstep(size * 0.42, size * 0.80, distance(o.xz, fade_pos.xz)));
	float idx = floor(COLOR.a * 8.0 + 0.5);
	UV = (vec2(idx, UV2.x) + clamp(UV, 0.004, 0.996)) / vec2(8.0, 3.0);
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(w, 1.0);
}

void fragment() {
	vec4 t = texture(crowns, UV);
	if (shadow) {
		ALBEDO = vec3(0.02, 0.03, 0.05);
		ALPHA = t.a * 0.42 * (1.0 - 0.8 * smoothstep(0.1, 0.8, night));
	} else {
		vec3 col = t.rgb * COLOR.rgb * mix(vec3(0.50, 0.55, 0.66), vec3(1.0), sun_vis(v_w + vec3(0.0, 1.3, 0.0), vec3(0.0, 1.0, 0.0)));
		if (night > 0.001) col *= night_ambient(night) * 1.1 + light_rgb(v_w.xz) * lamps_on(night) * 0.55;
		ALBEDO = to_lin(col);
		ALPHA = smoothstep(0.12, 0.62, t.a) * v_fade;
	}
}
