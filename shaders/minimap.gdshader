shader_type canvas_item;
// Minimapa pieszego: kafle z okna terenu (world.gd) pokolorowane jak podglad mapy.
uniform sampler2D gridtex : filter_nearest;
uniform sampler2D covtex : filter_linear;
uniform vec2 win_o;
uniform vec2 center;
uniform float span = 60.0;
void fragment() {
	vec2 p = center + (UV - 0.5) * 2.0 * span - win_o;
	int v = int(texture(gridtex, (floor(p) + 0.5) / 160.0).r * 255.0 + 0.5);
	int c = v >> 4;
	int u = v & 15;
	vec3 col = vec3(0.19, 0.23, 0.17);
	if (u == 1) col = vec3(0.235, 0.25, 0.27);
	else if (u == 2) col = vec3(0.26, 0.28, 0.29);
	else if (u == 3) col = vec3(0.29, 0.275, 0.32);
	else if (u == 5) col = vec3(0.21, 0.29, 0.18);
	else if (u == 6) col = vec3(0.12, 0.23, 0.15);
	else if (u == 7) col = vec3(0.165, 0.365, 0.47);
	else if (u == 11) col = vec3(0.23, 0.29, 0.25);
	else if (u == 13) col = vec3(0.05, 0.06, 0.07);
	col = mix(col, vec3(0.55, 0.53, 0.475), smoothstep(0.35, 0.55, texture(covtex, p / 160.0).r));
	if (c == 8) col = vec3(0.62, 0.61, 0.6);
	else if (c == 9) col = vec3(0.96, 0.63, 0.31);
	else if (c == 10) col = vec3(0.92, 0.85, 0.52);
	COLOR = vec4(col, 1.0);
}
