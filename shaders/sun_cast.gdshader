shader_type spatial;
render_mode unshaded, depth_draw_opaque, cull_disabled;
// Mapa slonca (scripts/sunmap.gd): zapisuje, jak blisko slonca jest powierzchnia. Glebia 16-bitowa w kanalach R i G.
// Osobny material, bo mapa nie moze byc czytana w trakcie jej rysowania.
// mode: 0 bryla, 1 postac (phase, swing), 2 tlum (INSTANCE_CUSTOM), 3 korona drzewa z przezroczystoscia
uniform int mode = 0;
uniform float phase = 0.0;
uniform float swing = 0.0;
uniform sampler2D crowns : filter_linear_mipmap, repeat_disable;
global uniform vec3 g_sun_dir;
global uniform vec3 g_sun_o;
global uniform float g_sun_range;
varying vec3 v_w;

void vertex() {
	vec3 v = VERTEX;
	if ((mode == 1 || mode == 2) && UV.x > 0.5) {
		float ph = mode == 1 ? phase : INSTANCE_CUSTOM.x * 6.28318;
		float s = sin(ph) * (mode == 1 ? swing : INSTANCE_CUSTOM.y);
		float cheer = mode == 1 ? 0.0 : INSTANCE_CUSTOM.z;
		float limb = UV.x;
		float py = limb < 2.5 ? 0.30 : 0.50;
		float a = s * (limb < 1.5 ? 1.0 : (limb < 2.5 ? -1.0 : (limb < 3.5 ? -0.8 : 0.8)));
		if (limb > 2.5) a = mix(a, -2.7 + 0.35 * sin(ph * 2.0 + limb), cheer);
		vec3 q = v - vec3(0.0, py, 0.0);
		v = vec3(q.x, q.y * cos(a) - q.z * sin(a) + py, q.y * sin(a) + q.z * cos(a));
	}
	if (mode == 3) {
		float idx = floor(COLOR.a * 8.0 + 0.5);
		UV = (vec2(idx, UV2.x) + clamp(UV, 0.004, 0.996)) / vec2(8.0, 3.0);
	}
	VERTEX = v;
	v_w = (MODEL_MATRIX * vec4(v, 1.0)).xyz;
}

void fragment() {
	if (mode == 3 && texture(crowns, UV).a < 0.45) discard;
	float d = clamp(dot(v_w - g_sun_o, g_sun_dir) / g_sun_range + 0.5, 0.0, 1.0) * 255.0;
	ALBEDO = vec3(floor(d) / 255.0, fract(d), 1.0);
}
