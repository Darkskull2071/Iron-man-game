shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

// City floor: asphalt street grid, sidewalks, lane paint, lamp pools and dark park land.
uniform float cell_size = 48.0;
uniform float street_half = 7.0;
uniform vec3 road_color : source_color = vec3(0.032, 0.036, 0.044);
uniform vec3 block_color : source_color = vec3(0.08, 0.085, 0.095);
uniform vec3 land_color : source_color = vec3(0.032, 0.048, 0.038);
uniform vec3 line_color : source_color = vec3(0.96, 0.68, 0.24);
uniform vec3 lamp_color : source_color = vec3(1.0, 0.70, 0.38);
uniform float night_amount = 0.0;

varying vec3 wpos;

float hash21(vec2 p) {
	p = fract(p * vec2(127.1, 311.7));
	p += dot(p, p + 34.23);
	return fract(p.x * p.y);
}

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = wpos.xz;
	vec2 f = fract(p / cell_size + 0.5) - 0.5;
	float dx = abs(f.x) * cell_size;
	float dz = abs(f.y) * cell_size;
	float edge = min(dx, dz);

	float street = 1.0 - step(street_half, edge);
	float curb = (1.0 - step(street_half + 0.8, edge)) * (1.0 - street);

	float dash_z = step(0.45, fract(p.y / 9.0 + 0.15));
	float dash_x = step(0.45, fract(p.x / 9.0 + 0.15));
	float line_ns = (1.0 - smoothstep(0.04, 0.13, dx)) * step(street_half, dz) * dash_z;
	float line_ew = (1.0 - smoothstep(0.04, 0.13, dz)) * step(street_half, dx) * dash_x;
	float lane_paint = clamp(line_ns + line_ew, 0.0, 1.0) * street;

	// A dark median strip with painted edges gives the avenues a designed look.
	float median_ns = (1.0 - step(street_half, dx)) * step(street_half - 4.0, dx) * 0.0;

	float grain = hash21(floor(p * 0.7));
	float fine = hash21(floor(p * 3.1));
	vec3 col = mix(block_color, road_color, street);
	col *= 0.86 + 0.24 * grain;
	col = mix(col, vec3(0.165, 0.17, 0.185), curb * 0.75);

	// Outside the detailed grid the land turns into dark park / earth.
	float in_city = step(abs(p.x), 582.0) * step(p.y, 528.0) * step(-580.0, p.y);
	col = mix(land_color * (0.75 + 0.5 * fine), col, in_city);

	// Distance to nearest intersection center, used for street lamps and warm pools.
	float inter = length(vec2(dx, dz));
	float lamp = (1.0 - smoothstep(0.9, 1.55, inter)) * in_city;
	float pool = exp(-inter * 0.075) * in_city;
	float street_lit = clamp(street + curb, 0.0, 1.0);

	ALBEDO = col * (1.0 + pool * night_amount * 0.6);
	ROUGHNESS = mix(0.86, 0.46, street);
	METALLIC = 0.05;
	EMISSION = lamp_color * lamp * night_amount * 7.0
		+ lamp_color * pool * street_lit * night_amount * 0.12
		+ line_color * lane_paint * (0.08 + 0.32 * night_amount);
}
