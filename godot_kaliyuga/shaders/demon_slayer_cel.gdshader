shader_type spatial;
render_mode cull_back, depth_draw_opaque;

// Exact Port of Vercel Next.js `lib/game/demonSlayerShader.ts` + `hadesSpriteBaker.ts`
// - Preserves authentic character hues (zero fake purple/pink hue overrides)
// - Applies exact `pow(c, 0.76) * brightness_lift` + red-restrained saturation boost + crevice ink preserve
// - Uses 4-band `[44, 134, 218, 255]` (`0.17, 0.53, 0.85, 1.0`) stepped toon ramp
// - Adds self-lit `emissiveMap` base warmth (0.24), `#160d24` deep shadow tint, sharp Fresnel rim & floor under-glow

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap;
uniform vec4 tint_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform vec4 shadow_tint : source_color = vec4(0.086, 0.051, 0.141, 1.0); // #160d24
uniform vec4 rim_color : source_color = vec4(1.0, 0.894, 0.722, 1.0); // #ffe4b8
uniform vec4 under_glow_color : source_color = vec4(0.094, 0.831, 1.0, 1.0);

uniform float brightness_lift : hint_range(0.8, 1.6) = 1.18;
uniform float saturation_boost : hint_range(0.8, 1.8) = 1.16;
uniform float self_lit_strength : hint_range(0.0, 0.6) = 0.24;
uniform float anti_chalk : hint_range(0.0, 1.0) = 0.0; // 1.0 = Demon Contrast Ramp (`[38, 126, 214, 255]`)
uniform float shadow_tint_strength : hint_range(0.0, 1.0) = 0.54;
uniform float rim_strength : hint_range(0.0, 1.5) = 0.72;
uniform float rim_power : hint_range(1.5, 6.0) = 3.0;
uniform float under_glow_strength : hint_range(0.0, 1.2) = 0.28;
uniform float hit_flash : hint_range(0.0, 1.0) = 0.0;

// Compatibility uniforms kept so existing scripts remain warning-free
uniform float role_palette : hint_range(0.0, 4.0) = 0.0;
uniform vec4 sss_color : source_color = vec4(0.95, 0.30, 0.25, 1.0);
uniform vec4 spec_color : source_color = vec4(1.0, 0.96, 0.85, 1.0);
uniform float specular_strength : hint_range(0.0, 1.2) = 0.24;
uniform float macro_normal_blend : hint_range(0.0, 0.75) = 0.22;

varying vec3 v_world_normal;
varying vec3 v_macro_normal;

void vertex() {
	v_world_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	vec3 local_dome = normalize(VERTEX + vec3(0.0, 0.22, 0.0) + vec3(0.0, 1e-4, 0.0));
	v_macro_normal = normalize((MODEL_MATRIX * vec4(local_dome, 0.0)).xyz);
}

void fragment() {
	vec3 raw = texture(albedo_tex, UV).rgb * tint_color.rgb;
	float luma = dot(raw, vec3(0.299, 0.587, 0.114));
	vec3 graded;

	// Exact Vercel `liftTextureToAnimeVibrancy` + `gradeEnemyTextureToDemonAnime`
	if (luma < 0.07) {
		graded = raw * vec3(0.72, 0.70, 0.74);
	} else if (anti_chalk > 0.1) {
		// Enemy Demon S-curve + anti-chalk bone/ash anchor (`gradeEnemyTextureToDemonAnime`)
		float mx = max(raw.r, max(raw.g, raw.b));
		float mn = min(raw.r, min(raw.g, raw.b));
		float chroma = mx - mn;
		float gluma = 0.46 + (luma - 0.48) * 1.24;
		vec3 adj = raw;
		if (luma > 0.58 && chroma < 0.16) {
			gluma *= 0.84;
			adj.b = min(1.0, adj.b * 1.05);
			adj.r *= 0.96;
		}
		gluma = clamp(gluma, 0.05, 0.94);
		adj *= gluma / max(0.001, luma);
		float nl = dot(adj, vec3(0.299, 0.587, 0.114));
		float sat = max(saturation_boost, 1.32);
		graded = clamp(vec3(nl) + (adj - vec3(nl)) * sat, vec3(0.04), vec3(0.95));
	} else {
		// Hero / NPC / Weapon vibrant LUT (`pow(c, 0.76) * brightness_lift` + red restraint)
		vec3 lifted = pow(max(raw, vec3(0.001)), vec3(0.76)) * brightness_lift;
		float red_dom = max(0.0, lifted.r - max(lifted.g, lifted.b));
		float eff_sat = red_dom > 0.18 ? 1.0 + (saturation_boost - 1.0) * 0.85 : saturation_boost;
		float nl = dot(lifted, vec3(0.299, 0.587, 0.114));
		graded = clamp(vec3(nl) + (lifted - vec3(nl)) * eff_sat, vec3(0.03), vec3(0.96));
	}

	ALBEDO = graded;
	// Self-lit anime base warmth matching Three.js `emissiveMap = liftedMap, emissive = 0x262220`
	EMISSION = graded * self_lit_strength + vec3(1.0, 0.95, 0.78) * (hit_flash * 0.95);
}

void light() {
	vec3 view_macro = normalize((VIEW_MATRIX * vec4(normalize(v_macro_normal), 0.0)).xyz);
	vec3 N = normalize(mix(NORMAL, view_macro, macro_normal_blend));
	vec3 L = normalize(LIGHT);
	float ndl = dot(N, L);
	float half_lambert = clamp(ndl * 0.5 + 0.5, 0.0, 1.0);

	// Exact Three.js 4-band `[44, 134, 218, 255]` (`0.173, 0.525, 0.855, 1.0`) stepped toon gradient
	float b0 = anti_chalk > 0.1 ? 0.149 : 0.173;
	float b1 = anti_chalk > 0.1 ? 0.494 : 0.525;
	float b2 = anti_chalk > 0.1 ? 0.839 : 0.855;
	float band = b0;
	if (half_lambert > 0.78) {
		band = 1.00;
	} else if (half_lambert > 0.54) {
		band = b2;
	} else if (half_lambert > 0.30) {
		band = b1;
	}

	vec3 safe_light = min(LIGHT_COLOR * ATTENUATION, vec3(0.86));
	vec3 lit = ALBEDO * safe_light * band;

	// Deep ufotable `#160d24` shadow tinting on dark bands
	float cel_luma = dot(lit, vec3(0.299, 0.587, 0.114));
	float cel_shadow_band = 1.0 - smoothstep(0.18, 0.42, cel_luma);
	lit = mix(lit, lit * 0.58 + shadow_tint.rgb * 0.30, cel_shadow_band * shadow_tint_strength);

	// Crisp Anime Fresnel Rim Highlight + Floor-Mandala Under-Glow
	float ndotv = clamp(dot(normalize(NORMAL), VIEW), 0.0, 1.0);
	float rim_raw = pow(1.0 - ndotv, rim_power);
	float rim_step = smoothstep(0.54, 0.66, rim_raw);
	float under_mask = 1.0 - smoothstep(-0.72, 0.28, normalize(v_world_normal).y);
	float under_band = mix(under_mask * 0.45, 1.0, smoothstep(0.32, 0.62, under_mask));

	lit += rim_color.rgb * rim_step * rim_strength * 0.52;
	lit += under_glow_color.rgb * under_band * under_glow_strength * (0.48 + 0.52 * rim_step) * 0.42;
	lit = mix(lit, vec3(1.0, 0.945, 0.769), clamp(hit_flash * (0.45 + 0.55 * rim_step), 0.0, 0.85));

	DIFFUSE_LIGHT += lit;
}
