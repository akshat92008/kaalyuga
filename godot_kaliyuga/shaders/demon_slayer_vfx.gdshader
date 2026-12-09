shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_mix;

// Demon Slayer / Ufotable Smooth Brushstroke Breathing VFX Shader (v3)
// Smooth interpolated value noise replaces blocky grid cells for silky ink & flame licks.

uniform vec4 core_color : source_color = vec4(1.0, 0.98, 0.90, 1.0);
uniform vec4 mid_color : source_color = vec4(1.0, 0.36, 0.06, 1.0);
uniform vec4 ink_color : source_color = vec4(0.05, 0.025, 0.08, 1.0);
uniform float ribbon_alpha : hint_range(0.0, 1.0) = 1.0;
uniform float style_mode : hint_range(0.0, 3.0) = 0.0;

float hash21(vec2 p) {
	p = fract(p * vec2(127.1, 311.7));
	p += dot(p, p + 34.45);
	return fract(p.x * p.y);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

void fragment() {
	float r = UV.x;
	float t = UV.y;

	float brush = vnoise(vec2(t * 16.0, r * 7.0));
	float streak = vnoise(vec2(t * 28.0 - r * 3.0, r * 14.0));
	vec3 col = mid_color.rgb * 1.28;
	float mask = smoothstep(0.02, 0.14, t);

	if (style_mode < 0.5) {
		// 0: PARASHU / HINOKAMI SUN-FLAME (curved smooth flame tongues + golden core wisps)
		float flame_tongue = sin(t * 22.0 + brush * 2.4) * 0.12 + (brush - 0.5) * 0.12;
		float outer_cut = smoothstep(0.99, 0.94, r - flame_tongue * 0.25);
		float inner_cut = smoothstep(0.08, 0.15, r + flame_tongue * 0.35);
		mask *= outer_cut * inner_cut;
		float spine = smoothstep(0.20, 0.72, t) * smoothstep(0.46, 0.64, r) * (1.0 - smoothstep(0.84, 0.95, r));
		float wisp = smoothstep(0.58, 0.72, streak) * smoothstep(0.18, 0.35, r) * (1.0 - smoothstep(0.50, 0.68, r));
		col = mix(mid_color.rgb * 1.38, core_color.rgb * 2.05, spine);
		col = mix(col, core_color.rgb * 1.68, wisp * 0.65);
		float ink_edge = smoothstep(0.92, 0.95, r) * (1.0 - smoothstep(0.985, 1.0, r)) * smoothstep(0.08, 0.26, t);
		col = mix(col, ink_color.rgb, ink_edge * 0.90);
	} else if (style_mode < 1.5) {
		// 1: KHADGA / HOKUSAI WATER (flowing Ukiyo-e bands + smooth curling foam)
		float curl_wave = fract(r * 6.5 + sin(t * 13.0) * 0.24 + (brush - 0.5) * 0.12);
		float ridge_band = smoothstep(0.18, 0.28, curl_wave) * (1.0 - smoothstep(0.74, 0.84, curl_wave));
		float foam = smoothstep(0.62, 0.74, streak) * smoothstep(0.55, 0.92, r);
		mask *= smoothstep(0.06, 0.12, r + (brush - 0.5) * 0.06);
		vec3 deep_indigo = mix(mid_color.rgb * 0.62, vec3(0.04, 0.24, 0.72), 0.55);
		float spine = smoothstep(0.24, 0.76, t) * smoothstep(0.52, 0.70, r) * (1.0 - smoothstep(0.88, 0.97, r));
		col = mix(deep_indigo * 1.25, mid_color.rgb * 1.42, ridge_band);
		col = mix(col, core_color.rgb * 1.95, max(spine, foam * 0.82));
		float ink_edge = smoothstep(0.935, 0.96, r) * (1.0 - smoothstep(0.988, 1.0, r));
		col = mix(col, ink_color.rgb, ink_edge * 0.88);
	} else if (style_mode < 2.5) {
		// 2: VAYU / WIND BREATHING (razor wind-claw slits + emerald gale)
		float claw_slit = smoothstep(0.20, 0.30, fract(r * 4.5 + t * 1.6));
		mask *= claw_slit * smoothstep(0.06, 0.12, r + (brush - 0.5) * 0.06);
		float spine = smoothstep(0.28, 0.74, t) * smoothstep(0.50, 0.70, r);
		col = mix(mid_color.rgb * 1.32, core_color.rgb * 1.95, spine);
		float ink_edge = smoothstep(0.94, 0.965, r) * (1.0 - smoothstep(0.99, 1.0, r));
		col = mix(col, ink_color.rgb, ink_edge * 0.84);
	} else {
		// 3: VAJRA SHULA / THUNDERCLAP (crisp jagged Z-bolt lightning core & plasma aura)
		float zig = abs(fract(t * 7.0) - 0.5) * 2.0;
		float plasma_edge = smoothstep(0.08, 0.24, r) * (1.0 - smoothstep(0.84, 0.98, r));
		float core_bolt = smoothstep(0.32, 0.46, r - (zig - 0.5) * 0.24) * (1.0 - smoothstep(0.56, 0.70, r - (zig - 0.5) * 0.24));
		float spark_fleck = smoothstep(0.68, 0.80, streak);
		mask *= clamp(plasma_edge + core_bolt, 0.0, 1.0);
		col = mix(mid_color.rgb * 1.45, core_color.rgb * 2.15, clamp(core_bolt + spark_fleck * 0.45, 0.0, 1.0));
	}

	float alpha = mask * smoothstep(0.0, 0.16, t) * ribbon_alpha;
	if (alpha < 0.06) {
		discard;
	}
	ALBEDO = col;
	ALPHA = alpha;
}
