shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;

// Ribbon trail. Vertex color alpha controls lifetime fade; UV.x runs across the ribbon.
uniform vec3 tint : source_color = vec3(0.5, 0.85, 1.0);
uniform float intensity = 2.2;

varying float v_alpha;

void vertex() {
	v_alpha = COLOR.a;
}

void fragment() {
	float edge = smoothstep(0.0, 0.36, UV.x) * smoothstep(1.0, 0.64, UV.x);
	ALBEDO = tint * intensity;
	ALPHA = v_alpha * edge;
}
