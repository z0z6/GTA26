shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled;
#include "res://shaders/common.gdshaderinc"

// Poswiata latarni: jasny punkt oprawy i miekka mgielka wokol. Kolor z instancji.
varying vec4 v_c;
void vertex() { v_c = COLOR; }
void fragment() {
	float r = length(UV - 0.5) * 2.0;
	float k = pow(max(0.0, 1.0 - r), 2.2) * 0.34 + smoothstep(0.16, 0.03, r) * 0.9;
	ALBEDO = v_c.rgb * k * lamps_on(night);
}
