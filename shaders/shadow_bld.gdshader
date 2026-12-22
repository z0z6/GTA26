shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_always, cull_disabled;
#include "res://shaders/common.gdshaderinc"
// Cienie budynkow. Kolejne wielokaty leza minimalnie nizej, wiec test glebi nie pozwala im sie na siebie nakladac.
void fragment() {
	ALBEDO = vec3(0.02, 0.03, 0.055);
	ALPHA = 0.46 * (1.0 - 0.85 * smoothstep(0.1, 0.8, night));
}
