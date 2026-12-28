shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

// City floor: asphalt street grid, concrete blocks, lane paint, lamp pools and textured PBR detail.
uniform float cell_size = 48.0;
uniform float street_half = 7.0;
uniform vec3 road_color : source_color = vec3(0.032, 0.036, 0.044);
uniform vec3 block_color : source_color = vec3(0.08, 0.085, 0.095);
uniform vec3 land_color : source_color = vec3(0.032, 0.048, 0.038);
uniform vec3 line_color : source_color = vec3(0.96, 0.68, 0.24);
uniform vec3 lamp_color : source_color = vec3(1.0, 0.70, 0.38);
uniform float night_amount = 0.0;

// PBR ground materials
uniform sampler2D road_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D road_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D road_orm : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D block_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D block_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D block_orm : filter_linear_mipmap_anisotropic, repeat_enable;
uniform float road_tile = 6.0;
uniform float block_tile = 5.0;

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

	float grain = hash21(floor(p * 0.7));
	float fine = hash21(floor(p * 3.1));
	vec3 col = mix(block_color, road_color, street);
	col *= 0.86 + 0.24 * grain;
	col = mix(col, vec3(0.165, 0.17, 0.185), curb * 0.75);

	// Outside the detailed grid the land turns into dark park / earth.
	float in_city = step(abs(p.x), 582.0) * step(p.y, 528.0) * step(-580.0, p.y);
	col = mix(land_color * (0.75 + 0.5 * fine), col, in_city);

	// PBR detail: asphalt on streets, concrete on blocks and sidewalks.
	vec2 ruv = p / max(road_tile, 0.5);
	vec2 buv = p / max(block_tile, 0.5);
	vec3 ralb = texture(road_albedo, ruv).rgb;
	vec3 rnrm = texture(road_normal, ruv).xyz * 2.0 - 1.0;
	vec3 rorm = texture(road_orm, ruv).rgb;
	vec3 balb = texture(block_albedo, buv).rgb;
	vec3 bnrm = texture(block_normal, buv).xyz * 2.0 - 1.0;
	vec3 borm = texture(block_orm, buv).rgb;

	vec3 det = mix(balb, ralb, street);
	col *= det * 1.22;

	// Distance to nearest intersection center, used for street lamps and warm pools.
	float inter = length(vec2(dx, dz));
	float lamp = (1.0 - smoothstep(0.9, 1.55, inter)) * in_city;
	float pool = exp(-inter * 0.075) * in_city;
	float street_lit = clamp(street + curb, 0.0, 1.0);

	ALBEDO = col * (1.0 + pool * night_amount * 0.6);

	float r_mix = mix(borm.g, rorm.g, street + curb * 0.55);
	ROUGHNESS = clamp(mix(0.86, 0.46, street) * (r_mix / 0.81), 0.22, 0.98);
	METALLIC = 0.05;
	AO = mix(1.0, mix(borm.r, rorm.r, street), 0.65 * in_city);

	vec3 n_t = mix(bnrm, rnrm, street);
	float nd = mix(0.55, 0.78, street);
	// Texture v runs along +Z, so generator green (image-up) points along -Z.
	vec3 n_world = normalize(vec3(n_t.x * nd, max(n_t.z, 0.2), -n_t.y * nd));
	NORMAL = normalize((VIEW_MATRIX * vec4(n_world, 0.0)).xyz);

	EMISSION = lamp_color * lamp * night_amount * 7.0
		+ lamp_color * pool * street_lit * night_amount * 0.12
		+ line_color * lane_paint * (0.08 + 0.32 * night_amount);
}
