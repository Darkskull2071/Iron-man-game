shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;

// Additive energy beam wrapped around a cylinder. UV.y runs along the beam.
uniform vec3 color : source_color = vec3(0.35, 0.8, 1.0);
uniform float intensity = 4.0;
uniform float charge = 1.0;
uniform float scroll_speed = 34.0;

varying float v_y;
varying float v_around;

void vertex() {
	v_y = UV.y;
	v_around = UV.x;
}

void fragment() {
	float flow = 0.72 + 0.28 * sin(v_y * 26.0 - TIME * scroll_speed);
	float bands = 0.85 + 0.15 * sin(v_around * 24.0 + TIME * 9.0);
	float pulse = 0.9 + 0.1 * sin(TIME * 67.0);
	ALBEDO = mix(color, vec3(1.0), 0.22 + 0.2 * charge) * intensity * flow * bands * pulse;
	ALPHA = 0.5 + 0.2 * charge;
}
