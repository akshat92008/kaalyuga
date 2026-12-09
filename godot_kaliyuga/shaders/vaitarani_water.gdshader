shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

uniform vec4 deep_color : source_color = vec4(0.025, 0.055, 0.095, 1.0);
uniform vec4 shallow_color : source_color = vec4(0.06, 0.22, 0.28, 1.0);
uniform vec4 foam_color : source_color = vec4(0.85, 0.62, 0.34, 1.0);
uniform float flow_speed = 0.22;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

float fbm(vec2 p) {
	float v = 0.0;
	float a = 0.5;
	for (int i = 0; i < 4; i++) {
		v += a * noise(p);
		p *= 2.05;
		a *= 0.5;
	}
	return v;
}

void fragment() {
	vec2 uv1 = UV * 9.0 + vec2(TIME * flow_speed * 0.6, TIME * flow_speed);
	vec2 uv2 = UV * 14.0 - vec2(TIME * flow_speed * 0.4, TIME * flow_speed * 0.7);
	float n1 = fbm(uv1);
	float n2 = fbm(uv2);
	float wave = n1 * 0.6 + n2 * 0.4;

	float ripple = smoothstep(0.58, 0.72, wave);
	float glint = pow(smoothstep(0.66, 0.88, n1 * n2 * 2.2), 2.0);

	vec3 col = mix(deep_color.rgb, shallow_color.rgb, smoothstep(0.25, 0.75, wave));
	col = mix(col, foam_color.rgb, ripple * 0.38);

	ALBEDO = col;
	ROUGHNESS = 0.16;
	METALLIC = 0.15;
	EMISSION = foam_color.rgb * glint * 0.95 + shallow_color.rgb * 0.12;
}
