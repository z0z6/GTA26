// Wspolne funkcje: szum, oswietlenie nocne (mapa swiatel z scripts/lightmap.gd), korekta gamma.
global uniform float g_night;                 // 0 = dzien, ~0.5 = zmierzch, 1 = noc
global uniform sampler2D g_lightmap : filter_linear, repeat_disable;
global uniform vec2 g_lm_origin;              // lewy gorny rog mapy swiatel (kafle swiata)
#define night g_night
const float G_WIN = 160.0;                    // okno terenu (= WIN w scripts/world.gd)
const float LM_SIZE = 64.0;                   // rozmiar mapy swiatel w kaflach (= SIZE_TILES w lightmap.gd)

float h21(vec2 p) {
	p = mod(p, 719.0);                          // mapa ma 4700 kafli: bez tego szum gubi precyzje
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}
float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = h21(i);
	float b = h21(i + vec2(1.0, 0.0));
	float c = h21(i + vec2(0.0, 1.0));
	float d = h21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}
float fbm(vec2 p) {
	float v = 0.0;
	float a = 0.5;
	for (int i = 0; i < 4; i++) {
		v += a * vnoise(p);
		p *= 2.03;
		a *= 0.5;
	}
	return v;
}

// Kolorowe swiatlo w punkcie swiata (kolor * jasnosc), z mapy swiatel. Poza mapa = 0.
vec3 light_rgb(vec2 p) {
	vec2 uv = (p - g_lm_origin) / LM_SIZE;
	vec2 e = min(uv, 1.0 - uv);
	float edge = smoothstep(0.0, 0.03, min(e.x, e.y));
	vec3 l = texture(g_lightmap, uv).rgb * 2.0 * edge;
	float m = max(l.r, max(l.g, l.b));                      // zlewajace sie latarnie nie przeswietlaja (kompresja jasnosci, barwa zostaje)
	return l * (1.12 * (1.0 - exp(-1.15 * m)) / max(m, 0.001));
}

// Swiatlo otoczenia: dzien (1) -> cieply, przygaszony zmierzch -> ciemna granatowo-czarna noc.
// To tutaj reguluje sie "nastroj" nocy.
const vec3 AMB_DUSK = vec3(0.48, 0.41, 0.34);
const vec3 AMB_NIGHT = vec3(0.150, 0.168, 0.245);
vec3 night_ambient(float k) {
	vec3 a = mix(AMB_DUSK, AMB_NIGHT, smoothstep(0.5, 1.0, k));
	return mix(vec3(1.0), a, smoothstep(0.0, 0.5, k));
}
// Latarnie, reflektory i okna zapalaja sie stopniowo od zmierzchu.
float lamps_on(float k) { return smoothstep(0.15, 0.65, k); }

vec3 apply_night(vec3 col, vec2 p) {
	if (night <= 0.001) return col;
	return col * (night_ambient(night) + light_rgb(p) * lamps_on(night));
}
// Koncowa korekta obrazu, wspolna dla calego swiata: lekki kontrast i nasycenie jak na zdjeciu.
vec3 to_lin(vec3 c) {
	c = mix(c, c * c * (3.0 - 2.0 * min(c, vec3(1.0))), 0.20 * (1.0 - night));
	return max(mix(vec3(dot(c, vec3(0.3, 0.59, 0.11))), c, 1.08), vec3(0.0));
}

// ---------------------------------------------------------------- slonce i niebo (mapa slonca: scripts/sunmap.gd)
global uniform sampler2D g_sun_tex : filter_nearest, repeat_disable;
global uniform float g_sun_on;                // 0 bez mapy cieni, 1 mala mapa, 2 pelna jakosc
global uniform vec3 g_sun_dir;
global uniform vec3 g_sun_o;
global uniform vec3 g_sun_u;
global uniform vec3 g_sun_v;
global uniform vec2 g_sun_px;
global uniform float g_sun_range;
const vec3 SUN_COL = vec3(0.76, 0.69, 0.57);
const vec3 SKY_COL = vec3(0.40, 0.455, 0.545);

float sun_lit(ivec2 t, float d) {
	vec2 c = texelFetch(g_sun_tex, t, 0).rg;
	return step((floor(c.r * 255.0 + 0.5) + c.g) / 255.0, d);    // zaokraglenie: bufor ma 8 albo 10 bitow na kanal
}
// Ile slonca dociera do punktu swiata p o normalnej n: 1 = pelne slonce, 0 = cien. Krawedz jest miekka (sredni filtr z 9 albo 4 pol).
float sun_vis(vec3 p, vec3 n) {
	if (g_sun_on < 0.5) return 1.0;
	vec3 q = p + n * 0.022 + g_sun_dir * 0.018 - g_sun_o;
	vec2 uv = vec2(dot(q, g_sun_u), dot(q, g_sun_v)) + 0.5;
	if (min(min(uv.x, uv.y), min(1.0 - uv.x, 1.0 - uv.y)) < 0.004) return 1.0;
	float d = dot(q, g_sun_dir) / g_sun_range + 0.5;
	vec2 st = uv * g_sun_px - 0.5;
	ivec2 b = ivec2(floor(st));
	vec2 f = fract(st);
	float s = 0.0;
	if (g_sun_on > 1.5) {
		vec4 wx = vec4(1.0 - f.x, 1.0, 1.0, f.x);
		vec4 wy = vec4(1.0 - f.y, 1.0, 1.0, f.y);
		for (int j = 0; j < 4; j++)
			for (int i = 0; i < 4; i++)
				s += sun_lit(b + ivec2(i - 1, j - 1), d) * wx[i] * wy[j];
		s /= 9.0;
	} else {
		s = mix(mix(sun_lit(b, d), sun_lit(b + ivec2(1, 0), d), f.x), mix(sun_lit(b + ivec2(0, 1), d), sun_lit(b + ivec2(1, 1), d), f.x), f.y);
	}
	return mix(1.0, s, 1.0 - smoothstep(0.1, 0.78, night));
}
// Cieple slonce i chlodne niebo. Plaski teren w sloncu wychodzi ok. 1.0, w cieniu niebieskawe 0.4.
vec3 day_light(vec3 n, float vis) {
	float ndl = clamp(dot(n, g_sun_dir), 0.0, 1.0) / max(g_sun_dir.y, 0.5);
	float low = 1.0 - smoothstep(0.5, 0.8, g_sun_dir.y);
	vec3 sun = SUN_COL * mix(vec3(1.0), vec3(1.08, 0.94, 0.76), low);
	vec3 day = sun * min(ndl, 1.45) * vis + SKY_COL * (0.66 + 0.34 * n.y);
	return night < 0.05 ? day : mix(day, vec3(0.74 + 0.30 * n.y - 0.10 * (n.x + n.z)), smoothstep(0.3, 0.85, night));      // noca nie ma slonca: miekkie swiatlo z gory
}
vec3 sun_ground(vec2 p) { return day_light(vec3(0.0, 1.0, 0.0), sun_vis(vec3(p.x, 0.02, p.y), vec3(0.0, 1.0, 0.0))); }

// reach = jak mocno swiatla z poziomu ulicy docieraja do tej powierzchni (1 = parter, 0.2 = dach).
vec3 apply_night_bld(vec3 col, vec2 p, float glow, float reach) {
	if (night <= 0.001) return col;
	vec3 r = col * (night_ambient(night) * 1.15 + light_rgb(p) * lamps_on(night) * reach);
	return mix(r, vec3(1.0, 0.84, 0.48), clamp(glow, 0.0, 1.0) * 0.85);
}
// Obiekty (postacie, auta) sa odrobine jasniejsze od terenu, zeby byly czytelne w ciemnosci.
vec3 apply_night_obj(vec3 col, vec2 p) {
	if (night <= 0.001) return col;
	return col * (night_ambient(night) * 1.45 + light_rgb(p) * lamps_on(night));
}

// Mokra nawierzchnia: przyciemnienie, kaluze i odbicia swiatel. wet_amt 0..1.
vec3 wet_surface(vec3 col, vec2 p, float road, float wet_amt, float time) {
	float wetness = wet_amt * smoothstep(-0.2, 0.7, night);
	if (wetness < 0.01) return apply_night(col, p);
	float puddle = smoothstep(0.50, 0.64, fbm(p * 0.28 + vec2(17.0, 5.0)));
	float wet = road * mix(0.55, 1.0, puddle) * wetness;
	col *= 1.0 - 0.26 * wet;
	col = apply_night(col, p);
	float reach = mix(0.5, 0.9, puddle);
	vec3 refl = light_rgb(p);
	for (int i = 1; i <= 3; i++) {
		float o = float(i) * reach;
		refl += (light_rgb(p + vec2(0.0, o)) + light_rgb(p - vec2(0.0, o))) * (1.0 - float(i) * 0.25);
	}
	refl *= 0.25;
	float glint = 0.85 + 0.30 * vnoise(vec2(p.x * 9.0, p.y * 2.5 + time * 0.25));
	col += refl * wet * mix(0.30, 0.75, puddle) * glint * lamps_on(night) * vec3(1.0, 0.96, 0.88);
	col += vec3(0.05, 0.06, 0.08) * wet * puddle * (1.0 - 0.6 * night);
	return col;
}

// ---------------------------------------------------------------- tekstury powierzchni (textures/surfaces.webp)
uniform sampler2DArray surf : filter_linear_mipmap_anisotropic, repeat_enable;
const int L_ASPHALT = 0; const int L_SLABS = 1; const int L_KOSTKA = 2; const int L_CONCRETE = 3;
const int L_GRASS = 4; const int L_FOREST = 5; const int L_PLOUGH = 6; const int L_CROP = 7;
const int L_STUBBLE = 8; const int L_GRAVEL = 9; const int L_TILE = 10; const int L_FELT = 11;
const int L_SHEET = 12; const int L_PLASTER = 13; const int L_GRAVES = 14; const int L_UTIL = 15;

// uv w powtorzeniach tekstury; dx, dy = pochodne pozycji swiata (stale w calej galezi, wiec bez artefaktow na granicach)
vec3 surf_at(int layer, vec2 uv, vec2 dx, vec2 dy) {
	return textureGrad(surf, vec3(uv, float(layer)), dx, dy).rgb;
}
// Ta sama powierzchnia w dwoch ulozeniach mieszanych szumem: nie widac powtarzania.
vec3 surf_free(int layer, vec2 p, float span, vec2 dx, vec2 dy) {
	float k = 1.0 / span;
	vec3 a = surf_at(layer, p * k, dx * k, dy * k);
	mat2 r = mat2(vec2(0.53, 0.848), vec2(-0.848, 0.53));
	float k2 = k * 0.83;
	vec3 b = surf_at(layer, r * p * k2 + 0.37, r * dx * k2, r * dy * k2);
	float m = smoothstep(0.38, 0.62, vnoise(p * 0.42 + 11.0) + (a.g - b.g) * 0.35);
	return mix(a, b, m);
}
