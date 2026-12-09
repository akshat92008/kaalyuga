shader_type spatial;
render_mode cull_back, depth_draw_opaque;

// Dark-Painterly Anime 3-Band Cel Stack (Hades × Guilty Gear Xrd × Demon Slayer)
// - Consumes Blender-baked smooth normals & bilateral flat-cel textures
// - 3 razor cel bands: Deep-Ink Shadow (#160d24) -> Rich Mid-Tone -> Warm Lit
// - Stepped Blinn-Phong metallic/horn specular + Vritti Fresnel rim + non-blowing hit-flash

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap;
uniform vec4 tint_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform vec4 shadow_tint : source_color = vec4(0.086, 0.051, 0.141, 1.0); // #160d24
uniform vec4 rim_color : source_color = vec4(1.0, 0.894, 0.722, 1.0); // #ffe4b8
uniform vec4 under_glow_color : source_color = vec4(0.094, 0.831, 1.0, 1.0);

uniform float brightness_lift : hint_range(0.8, 1.6) = 1.18;
uniform float saturation_boost : hint_range(0.8, 1.8) = 1.18;
uniform float self_lit_strength : hint_range(0.0, 0.6) = 0.22;
uniform float anti_chalk : hint_range(0.0, 1.0) = 0.0;
uniform float shadow_tint_strength : hint_range(0.0, 1.0) = 0.56;
uniform float rim_strength : hint_range(0.0, 1.5) = 0.76;
uniform float rim_power : hint_range(1.5, 6.0) = 3.0;
uniform float under_glow_strength : hint_range(0.0, 1.2) = 0.24;
uniform float hit_flash : hint_range(0.0, 1.0) = 0.0;

// Compatibility uniforms kept so existing scripts remain warning-free
uniform float role_palette : hint_range(0.0, 4.0) = 0.0;
uniform vec4 sss_color : source_color = vec4(0.95, 0.30, 0.25, 1.0);
uniform vec4 spec_color : source_color = vec4(1.0, 0.96, 0.85, 1.0);
uniform float specular_strength : hint_range(0.0, 1.2) = 0.28;
uniform float macro_normal_blend : hint_range(0.0, 0.75) = 0.08;

varying vec3 v_world_normal;
varying vec3 v_macro_normal;

void vertex() {
	v_world_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	vec3 local_dome = normalize(VERTEX + vec3(0.0, 0.22, 0.0) + vec3(0.0, 1e-4, 0.0));
	v_macro_normal = normalize((MODEL_MATRIX * vec4(local_dome, 0.0)).xyz);
}

void fragment() {
	// Textures are already remastered & bilateral-flattened in Blender (`anime_mesh_polish.py`)
	vec3 raw = texture(albedo_tex, UV).rgb * tint_color.rgb;
	vec3 nl_col = clamp(raw * brightness_lift * 0.88, vec3(0.025), vec3(0.95));
	float nl = dot(nl_col, vec3(0.299, 0.587, 0.114));
	vec3 graded = clamp(vec3(nl) + (nl_col - vec3(nl)) * saturation_boost, vec3(0.025), vec3(0.96));

	ALBEDO = graded;
	EMISSION = graded * self_lit_strength + vec3(1.0, 0.86, 0.56) * (hit_flash * 0.22);
}

void light() {
	vec3 view_macro = normalize((VIEW_MATRIX * vec4(normalize(v_macro_normal), 0.0)).xyz);
	vec3 N = normalize(mix(NORMAL, view_macro, macro_normal_blend));
	vec3 L = normalize(LIGHT);
	float ndl = dot(N, L);

	// 2-Band Demon Slayer Cel Terminator (matches Next.js `animeCelMaterial.ts`):
	// Front/top 65% stays FULL 1.14x vibrant anime color; shadow band uses cool indigo cel tint (zero mud!)
	float cel_lit = smoothstep(-0.08, 0.06, ndl);
	vec3 shadow_col = ALBEDO * 0.54 + shadow_tint.rgb * 0.18;
	vec3 lit_col = ALBEDO * 1.14;
	vec3 cel_res = mix(shadow_col, lit_col, cel_lit);

	// Stepped Anime Specular Highlight Band (blades, horns, hair)
	vec3 V = normalize(VIEW);
	vec3 H = normalize(L + V);
	float spec_step = smoothstep(0.80, 0.85, max(dot(N, H), 0.0)) * cel_lit;
	cel_res += spec_color.rgb * spec_step * specular_strength * 0.44;

	// Crisp Stepped Fresnel Rim + Localized Floor-Bounce Under-Glow
	float ndotv = clamp(dot(normalize(NORMAL), V), 0.0, 1.0);
	float rim_raw = pow(1.0 - ndotv, rim_power);
	float rim_step = smoothstep(0.58, 0.66, rim_raw);
	float under_mask = 1.0 - smoothstep(-0.72, 0.28, normalize(v_world_normal).y);

	cel_res += rim_color.rgb * rim_step * rim_strength * (0.45 + 0.55 * cel_lit) * 0.48;
	cel_res += under_glow_color.rgb * under_mask * under_glow_strength * 0.34;
	cel_res = mix(cel_res, vec3(1.0, 0.90, 0.64), clamp(hit_flash * (0.16 + 0.65 * rim_step), 0.0, 0.72));

	vec3 safe_light = min(LIGHT_COLOR * ATTENUATION, vec3(1.05));
	DIFFUSE_LIGHT += cel_res * safe_light;
}
