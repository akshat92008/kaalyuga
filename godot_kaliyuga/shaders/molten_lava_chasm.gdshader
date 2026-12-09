shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, unshaded;

uniform vec4 crust_color : source_color = vec4(0.055, 0.035, 0.04, 1.0);
uniform vec4 lava_mid : source_color = vec4(0.95, 0.24, 0.04, 1.0);
uniform vec4 lava_core : source_color = vec4(1.45, 0.75, 0.18, 1.0);
uniform float churn_speed = 0.16;

float hash21(vec2 p) {
	p = fract(p * vec2(234.12, 789.54));
	p += dot(p, p + 31.41);
	return fract(p.x * p.y);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(hash21(i), hash21(i + vec2(1.0, 0.0)), f.x),
		mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0, 1.0)), f.x),
		f.y
	);
}

void fragment() {
	vec2 uv = UV * 7.5;
	float n1 = noise(uv + vec2(TIME * churn_speed, TIME * churn_speed * 0.4));
	float n2 = noise(uv * 2.1 - vec2(TIME * churn_speed * 0.7, TIME * churn_speed * 0.9));
	float crack = 1.0 - abs(n1 - n2) * 2.4;
	float glow_mask = smoothstep(0.45, 0.92, crack);
	float hot_core = smoothstep(0.76, 0.98, crack);

	vec3 col = mix(crust_color.rgb, lava_mid.rgb * 1.4, glow_mask);
	col = mix(col, lava_core.rgb * 1.8, hot_core);
	ALBEDO = col;
	EMISSION = col * (glow_mask * 1.65);
}
