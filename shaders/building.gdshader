shader_type spatial;
render_mode unshaded, depth_draw_opaque, cull_disabled;
#include "res://shaders/common.gdshaderinc"

// COLOR.rgb = kolor bazowy (sRGB), COLOR.a = rodzaj powierzchni:
//   0.0 sciana, 0.34 dach plaski, 0.67 dach spadzisty, 1.0 szczyt (trojkat sciany)
// UV  = sciana: (odleglosc wzdluz sciany, wysokosc); dach: (x,z) w chunku lub (wzdluz kalenicy, po spadku)
// UV2 = (wysokosc sciany lub dlugosc spadku, styl budynku)
uniform sampler2DArray roofn : filter_linear_mipmap_anisotropic, repeat_enable;   // wypuklosc dachow z Blendera: 0 dachowka, 1 blacha, 2 papa
varying vec3 v_nrm;
varying vec4 v_col;
varying vec2 v_uv;
varying vec2 v_uv2;
varying vec3 v_w;

void vertex() {
	v_nrm = NORMAL;
	v_col = COLOR;
	v_uv = UV;
	v_uv2 = UV2;
	v_w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

float box_mask(vec2 f, vec2 lo, vec2 hi, float aa) {
	vec2 a = smoothstep(lo - aa, lo + aa, f);
	vec2 b = 1.0 - smoothstep(hi - aa, hi + aa, f);
	return a.x * a.y * b.x * b.y;
}

// Normalna z tekstury na polaci: t = kierunek u, up = w gore polaci.
vec3 bump(vec3 n, vec3 t, vec3 up, vec2 uv, float layer, float k) {
	vec3 b = texture(roofn, vec3(uv, layer)).rgb * 2.0 - 1.0;
	return normalize(t * b.x * k + up * b.y * k + n * max(b.z, 0.2));
}

void fragment() {
	float kind = v_col.a;
	vec3 base = v_col.rgb;
	vec3 N = normalize(v_nrm);
	vec3 col = base;
	vec3 NB = N;           // normalna z faktura dachu
	float spec = 0.0;
	float glow = 0.0;      // swiatlo okien w nocy
	vec3 glow_col = vec3(1.0, 0.82, 0.45);

	if (kind < 0.2) {
		float u = v_uv.x;
		float v = v_uv.y;
		float H = max(v_uv2.x, 0.1);
		int style = int(v_uv2.y + 0.5);
		float fh = 0.6713;
		col = base * texture(surf, vec3(v_uv * 1.08, float(L_PLASTER))).rgb * 2.1;
		col *= 0.93 + 0.10 * vnoise(vec2(u * 2.2, v * 0.6));       // zacieki
		col *= 0.80 + 0.20 * smoothstep(0.0, 0.5, v);              // brud przy ziemi
		col = mix(col, col * 1.12, smoothstep(H - 0.09, H - 0.05, v)); // gzyms

		float sp = 0.62;
		if (style == 0) sp = 0.78;
		if (style == 3) sp = 0.95;
		if (style == 4) sp = 1.6;
		if (style == 1) sp = 1.2;
		float fi = floor(v / fh);
		float fy = fract(v / fh);
		float cu = u / sp;
		float cell = floor(cu);
		float fx = fract(cu);
		float rnd = h21(vec2(cell, fi) + vec2(floor(u * 0.0), 3.0));

		if (style == 3 || style == 2) {
			float seam = step(fract(u / 1.2), 0.025) + step(fy, 0.04);
			col *= 1.0 - 0.10 * min(seam, 1.0);
		}
		bool has_win = (style != 1) && (v < H - 0.12);
		if (style == 4) has_win = has_win && fi >= 1.0 && fy > 0.2;
		if (has_win) {
			vec2 lo = vec2(0.24, 0.30);
			vec2 hi = vec2(0.76, 0.80);
			if (style == 3) { lo = vec2(0.16, 0.34); hi = vec2(0.84, 0.74); }
			if (style == 0) { lo = vec2(0.30, 0.32); hi = vec2(0.70, 0.80); }
			if (style == 4) { lo = vec2(0.10, 0.30); hi = vec2(0.90, 0.70); }
			if (fi < 0.5 && (style == 2 || style == 5)) {          // parter: sklepy i drzwi
				lo = vec2(0.12, 0.10); hi = vec2(0.88, 0.80);
				if (mod(cell, 3.0) < 0.5) { lo = vec2(0.30, 0.0); hi = vec2(0.70, 0.78); }
			}
			vec2 f = vec2(fx, fy);
			float frame = box_mask(f, lo - 0.045, hi + 0.045, 0.012);
			float glass = box_mask(f, lo, hi, 0.012);
			vec3 frame_col = base * 0.55 + 0.35;
			col = mix(col, frame_col, frame * 0.9);
			float sky = (f.y - lo.y) / (hi.y - lo.y);
			vec3 gl = mix(vec3(0.32, 0.44, 0.56), vec3(0.72, 0.83, 0.92), clamp(sky, 0.0, 1.0));
			if (rnd > 0.78) gl = mix(gl, vec3(0.86, 0.80, 0.66), 0.7);   // firanki
			bool lit = h21(vec2(cell * 1.7, fi * 2.3 + 9.0)) > 0.52;
			if (night > 0.01 && lit) {
				glow = glass * lamps_on(night);
				gl = mix(gl, glow_col, lamps_on(night));
			}
			if (style == 2 || style == 5) {
				// parapet i balkon co drugi cell na wyzszych pietrach
				float balc = step(0.5, h21(vec2(cell, 5.0))) * step(1.0, fi);
				float rail = box_mask(f, vec2(lo.x - 0.12, 0.05), vec2(hi.x + 0.12, 0.20), 0.01) * balc;
				col = mix(col, base * 0.62, rail * 0.85);
			}
			col = mix(col, gl, glass);
		}
		if (style == 4) {
			float rib = 0.93 + 0.07 * sin(u * 40.0);
			col *= rib;
		}
	} else if (kind < 0.40) {
		// dach plaski: papa w pasach, kaluze i osad
		if (N.y > 0.9) NB = bump(N, vec3(1.0, 0.0, 0.0), vec3(0.0, 0.0, -1.0), v_uv * 0.54, 2.0, 0.8);
		float big = fbm(v_uv * 0.33 + 4.0);
		col = base * texture(surf, vec3(v_uv * 0.54, float(L_FELT))).rgb * 2.05 * (0.82 + 0.32 * big);
		col = mix(col, col * vec3(0.90, 0.94, 0.80), smoothstep(0.55, 0.8, fbm(v_uv * 0.8 + 15.0)) * 0.6);
	} else if (kind < 0.5) {
		spec = 0.35;
		// panele fotowoltaiczne
		vec2 q = v_uv * vec2(4.3, 2.55);
		vec2 f = fract(q);
		float fr = step(0.03, f.x) * step(f.x, 0.97) * step(0.02, f.y) * step(f.y, 0.98);
		vec2 g = fract(q * vec2(6.0, 10.0));
		float ln = step(0.05, g.x) * step(0.05, g.y);
		col = mix(vec3(0.62, 0.64, 0.66), mix(vec3(0.16, 0.20, 0.28), vec3(0.055, 0.085, 0.16), ln), fr);
		col += vec3(0.10, 0.13, 0.17) * smoothstep(0.35, 0.9, vnoise(v_w.xz * 0.5 + 2.0)) * fr;
	} else if (kind < 0.85) {
		// dach spadzisty: dachowka albo blacha trapezowa, patyna sciekajaca po polaci
		bool sheet = kind > 0.71;
		vec2 tuv = sheet ? vec2(v_uv.x, -v_uv.y) * 1.08 : vec2(v_uv.x, -v_uv.y) * 0.844;
		col = base * texture(surf, vec3(tuv, float(sheet ? L_SHEET : L_TILE))).rgb * 2.1;
		float len = max(v_uv2.y, 0.2);
		vec3 up = normalize(vec3(0.0, 1.0, 0.0) - N * N.y + vec3(1e-5));
		vec3 tn = cross(up, N);
		tn *= sign(dot(dFdx(v_w) * dFdx(v_uv.x) + dFdy(v_w) * dFdy(v_uv.x), tn) + 1e-9);
		if (v_uv2.y > 0.05) NB = bump(N, tn, up, tuv, sheet ? 1.0 : 0.0, sheet ? 0.9 : 0.75);
		spec = sheet ? 0.30 : 0.07;
		col *= 0.86 + 0.22 * fbm(vec2(v_uv.x * 2.6, v_uv.y * 0.7) + base.rg * 40.0);
		col = mix(col, col * vec3(0.80, 0.86, 0.68), smoothstep(0.5, 0.8, fbm(v_uv * 1.1 + base.gb * 30.0)) * 0.55);
		col = mix(col, base * 1.12, smoothstep(len - 0.055, len - 0.035, v_uv.y) * 0.8);       // gasior
		col *= 1.0 - 0.45 * smoothstep(0.03, 0.0, abs(v_uv.y - len + 0.06));
		col = mix(col, vec3(0.42, 0.43, 0.44), 1.0 - smoothstep(0.022, 0.028, v_uv.y));        // rynna
	} else {
		col = base * (0.94 + 0.1 * vnoise(v_uv * 5.0));
	}

	float vis = sun_vis(v_w, N);
	col *= day_light(NB, vis);
	if (spec > 0.0) col += SUN_COL * spec * vis * pow(max(dot(NB, normalize(g_sun_dir + vec3(0.0, 1.0, 0.0))), 0.0), 26.0) * (1.0 - night);
	// swiatla ulicy (latarnie, reflektory) oswietlaja dolne partie scian, nie dachy ani gorne pietra
	float reach = (kind < 0.2) ? (1.0 - 0.7 * smoothstep(0.0, 3.5, v_w.y)) : 0.2;
	col = apply_night_bld(col, v_w.xz, glow, reach);
	ALBEDO = to_lin(col);
}
