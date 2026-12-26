shader_type spatial;
render_mode unshaded, blend_mul, depth_test_disabled, depth_draw_never, cull_disabled, fog_disabled;
// Zacienienie zakamarkow (ambient occlusion) z bufora glebi: styk auta z jezdnia, podnoze sciany, okap, attyka.
// Kamera patrzy prosto w dol, wiec glebia to po prostu wysokosc. Pary probek po obu stronach punktu znosza pochylenie dachu.
uniform sampler2D depth_tex : hint_depth_texture, repeat_disable, filter_nearest;
uniform float strength = 1.0;
uniform float tile_px = 100.0;       // ile pikseli obrazu 3D ma kafel na poziomie ziemi

void vertex() { POSITION = vec4(VERTEX.xy * 2.0, 0.0, 1.0); }

void fragment() {
	vec2 px = 1.0 / VIEWPORT_SIZE;
	mat4 ip = INV_PROJECTION_MATRIX;
	vec3 dz = vec3(ip[2][3] * 2.0, ip[3][3] - ip[2][3], ip[3][2]);         // glebia -> odleglosc od kamery jednym dzieleniem
	float z0 = dz.z / (texture(depth_tex, SCREEN_UV).r * dz.x + dz.y);
	float occ = 0.0;
	float ign = fract(52.9829189 * fract(dot(floor(FRAGCOORD.xy), vec2(0.06711056, 0.00583715))));     // rozproszenie probek zamiast powidokow
	for (int k = 0; k < 14; k++) {
		float ring = k < 6 ? 0.0 : 1.0;
		float r = ring < 0.5 ? 0.055 : 0.24;                       // w kaflach
		float a = (ring < 0.5 ? (float(k) + ign * 0.5) / 6.0 : (float(k) - 6.0 + ign * 0.5) / 8.0) * 3.14159265;
		if (k >= 6 && (k & 1) == 1) r *= 1.7;
		r *= 0.75 + 0.42 * fract(float(k) * 0.618) + 0.12 * ign;
		vec2 o = vec2(cos(a), sin(a)) * max(r * tile_px, 1.5) * px;
		float z1 = dz.z / (texture(depth_tex, SCREEN_UV + o).r * dz.x + dz.y);
		float z2 = dz.z / (texture(depth_tex, SCREEN_UV - o).r * dz.x + dz.y);
		float h1 = clamp(z1 - z0, -r * 1.3, r * 1.3);
		float h2 = clamp(z2 - z0, -r * 1.3, r * 1.3);
		float h = max(h1 + h2, 0.0);
		occ += h / sqrt(h * h + r * r) * (ring < 0.5 ? 0.075 : 0.085);
	}
	occ = occ * 1.25 * smoothstep(0.08, 0.42, occ);                              // pojedyncze trafienia (slup, dlon) nie licza sie: inaczej wokol latarni widac siatke
	float ao = 1.0 - clamp(occ, 0.0, 0.7) * strength;
	ALBEDO = mix(vec3(ao), vec3(1.0), (1.0 - ao) * vec3(0.0, 0.03, 0.10));
}
