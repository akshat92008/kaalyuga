shader_type spatial;
render_mode unshaded, cull_front, depth_draw_opaque;

// Screen-Consistent Sumi-e Hand-Inked Outline (Guilty Gear Xrd / Hinokami Chronicles)
// Uses Blender-baked smooth transferred normals + vertex COLOR.r contour weights
// (bold torso/horn/blade outer silhouette, ultra-thin facial & crease linework).

uniform vec4 outline_color : source_color = vec4(0.055, 0.025, 0.085, 1.0);
uniform float outline_width_px : hint_range(0.5, 5.0) = 2.05;

void vertex() {
	float v_weight = clamp(COLOR.r, 0.24, 1.0);
	vec3 smooth_dir = normalize(mix(NORMAL, normalize(VERTEX + vec3(0.0, 1e-4, 0.0)), 0.10));
	vec4 clip_pos = PROJECTION_MATRIX * MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	vec3 clip_norm = mat3(PROJECTION_MATRIX) * (mat3(MODELVIEW_MATRIX) * smooth_dir);
	vec2 dir2d = normalize(clip_norm.xy + vec2(1e-5, 1e-5));
	vec2 offset = dir2d * (outline_width_px * v_weight * 2.0 / max(VIEWPORT_SIZE, vec2(1.0)));
	clip_pos.xy += offset * clip_pos.w;
	clip_pos.z += 0.00035 * clip_pos.w;
	POSITION = clip_pos;
}

void fragment() {
	ALBEDO = outline_color.rgb;
}
