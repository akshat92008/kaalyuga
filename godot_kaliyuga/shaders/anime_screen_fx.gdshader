shader_type canvas_item;

// Ufotable / Demon Slayer Anime Screen-Space Compositor (Fine Hairline Speed-Lines)
uniform float speed_line_intensity : hint_range(0.0, 1.0) = 0.0;
uniform vec4 speed_line_color : source_color = vec4(1.0, 0.94, 0.82, 1.0);
uniform float eclipse_intensity : hint_range(0.0, 1.0) = 0.0;

float hash11(float p) {
	p = fract(p * 0.1031);
	p *= p + 33.33;
	p *= p + p;
	return fract(p);
}

void fragment() {
	vec2 centered = UV - vec2(0.5);
	float dist = length(centered * vec2(1.5, 0.95));
	float ang = atan(centered.y, centered.x);

	vec3 col = vec3(0.0);
	float alpha = 0.0;

	if (speed_line_intensity > 0.01) {
		float ray_id = floor((ang + 3.14159) * 145.0);
		float n = hash11(ray_id + floor(TIME * 24.0) * 0.17);
		float streak = smoothstep(0.84, 0.98, n) * smoothstep(0.46, 0.84, dist);
		col = mix(col, speed_line_color.rgb, streak);
		alpha = max(alpha, streak * speed_line_intensity * 0.28);
	}

	if (eclipse_intensity > 0.01) {
		float edge_flare = smoothstep(0.56, 0.95, dist) * (0.22 + 0.06 * sin(TIME * 3.5));
		col = mix(col, vec3(0.95, 0.12, 0.28), edge_flare);
		alpha = max(alpha, edge_flare * eclipse_intensity * 0.34);
	}

	COLOR = vec4(col, alpha);
}
