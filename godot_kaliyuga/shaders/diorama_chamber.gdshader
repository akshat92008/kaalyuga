shader_type spatial;
render_mode unshaded, depth_draw_never;

// Living Ufotable / Demon Slayer 2.5D Anime Chamber Backdrop Shader (v2)
// - Purges murky brown/mud stone tones into vivid moonlit midnight-cobalt, crimson, & gold anime lighting
// - Animates flowing blood-river / magma caustics, flickering brazier warmth, and diagonal anime moonlight beams
// - Projects real-time elemental slash chiaroscuro + 2-frame B&W anime impact frame

uniform sampler2D chamber_tex : source_color, filter_linear_mipmap;
uniform vec3 mood_shadow_tint : source_color = vec3(0.09, 0.13, 0.34);
uniform vec3 mood_accent_tint : source_color = vec3(0.28, 0.36, 0.72);
uniform float backdrop_sat : hint_range(0.8, 2.0) = 1.42;
uniform vec2 slash_light_uv = vec2(0.5, 0.5);
uniform vec4 slash_light_color : source_color = vec4(1.0, 0.45, 0.14, 1.0);
uniform float slash_light_intensity : hint_range(0.0, 2.5) = 0.0;
uniform float water_lava_pulse : hint_range(0.0, 1.0) = 0.35;
uniform float impact_bw_flash : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	vec2 uv = UV;
	vec3 probe = texture(chamber_tex, uv).rgb;
	float warm_glow = clamp((probe.r - probe.b) * 1.55 - 0.12, 0.0, 1.0) * smoothstep(0.26, 0.68, probe.r);

	// Organic liquid magma & blood-river wave shimmer
	vec2 ripple = vec2(
		sin(uv.y * 52.0 + TIME * 2.8) * 0.0022,
		cos(uv.x * 46.0 - TIME * 2.3) * 0.0018
	) * warm_glow * water_lava_pulse;

	vec3 raw = texture(chamber_tex, uv + ripple).rgb;
	float luma = dot(raw, vec3(0.299, 0.587, 0.114));

	// Preserve crisp hand-inked lines, transform dull mud-brown stone into vivid ufotable twilight contrast
	vec3 graded;
	if (luma < 0.09) {
		graded = raw * vec3(0.65, 0.60, 0.90);
	} else {
		float maxc = max(raw.r, max(raw.g, raw.b));
		float minc = min(raw.r, min(raw.g, raw.b));
		float chroma = maxc - minc;
		// Low-chroma brown/grey sandstone flags shift toward rich moonlit slate-indigo while preserving fiery gold/red
		float mud_stone = smoothstep(0.24, 0.06, chroma) * smoothstep(0.58, 0.14, luma);
		vec3 boosted = vec3(luma) + (raw - vec3(luma)) * backdrop_sat;
		boosted = pow(max(boosted, vec3(0.001)), vec3(0.86));
		vec3 moon_slate = mix(mood_shadow_tint * (0.65 + luma * 1.45), mood_accent_tint * (0.45 + luma * 1.15), smoothstep(0.18, 0.45, luma));
		graded = mix(boosted, moon_slate, mud_stone * 0.68);
	}

	// Living flicker on fires, lanterns, molten rivers, & glowing seals
	float flicker = 0.88 + 0.18 * sin(TIME * 6.4 + uv.x * 16.0 + uv.y * 11.0);
	graded += vec3(0.36, 0.11, 0.04) * warm_glow * water_lava_pulse * flicker;

	// Soft animated diagonal anime moonlight shafts across the stone floor
	float beam = sin((uv.x * 0.85 + uv.y * 0.55) * 9.5 - TIME * 0.42) * 0.5 + 0.5;
	float center_mask = 1.0 - smoothstep(0.25, 0.72, length((uv - vec2(0.5)) * vec2(1.4, 1.0)));
	graded += mood_accent_tint * pow(beam, 3.0) * center_mask * 0.12;

	// Transient 0.18s elemental slash chiaroscuro illumination onto chamber stone
	vec2 d_uv = (uv - slash_light_uv) * vec2(1.777, 1.0);
	float dist = length(d_uv);
	float falloff = exp(-dist * dist * 15.0) * slash_light_intensity;
	graded += slash_light_color.rgb * falloff * (0.42 + luma * 1.25);

	// Moody anime edge framing
	vec2 edge = abs(uv - vec2(0.5)) * 2.0;
	float vig = smoothstep(0.72, 1.16, length(edge * vec2(0.95, 1.05)));
	graded *= mix(1.0, 0.64, vig);

	// 2-frame Ufotable high-contrast B&W anime impact frame
	if (impact_bw_flash > 0.01) {
		float mono = step(0.30, luma);
		graded = mix(graded, vec3(mono * 0.92 + 0.04), impact_bw_flash);
	}

	ALBEDO = graded;
}
