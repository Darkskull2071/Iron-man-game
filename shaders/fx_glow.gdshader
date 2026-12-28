shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled;

// Camera-facing additive glow, explosion flash, shockwave ring, or soft flare.
uniform vec3 color : source_color = vec3(0.4, 0.85, 1.0);
uniform float intensity = 3.0;
uniform float ring = 0.0;      // 0 = soft glow, 1 = ring
uniform float alpha = 1.0;
uniform float white_core = 0.0;

void vertex() {
	// Billboard: keep translation + scale, copy camera rotation.
	vec3 sc = vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), length(MODEL_MATRIX[2].xyz));
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
	MODELVIEW_MATRIX = MODELVIEW_MATRIX * mat4(
		vec4(sc.x, 0.0, 0.0, 0.0),
		vec4(0.0, sc.y, 0.0, 0.0),
		vec4(0.0, 0.0, sc.z, 0.0),
		vec4(0.0, 0.0, 0.0, 1.0));
	MODELVIEW_NORMAL_MATRIX = mat3(MODELVIEW_MATRIX);
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float glow = pow(max(0.0, 1.0 - r), 2.4);
	float ring_shape = smoothstep(0.16, 0.0, abs(r - 0.78)) * smoothstep(1.0, 0.9, r);
	float shape = mix(glow, ring_shape, ring);
	vec3 c = mix(color, vec3(1.0), white_core * glow);
	ALBEDO = c * intensity;
	ALPHA = clamp(shape, 0.0, 1.0) * alpha;
}
