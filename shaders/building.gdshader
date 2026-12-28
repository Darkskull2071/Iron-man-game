shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

// Skyscraper facade with procedural windows and a PBR material set (albedo / normal / ORM).
uniform vec3 wall_color : source_color = vec3(0.17, 0.19, 0.23);
uniform vec3 wall_color_alt : source_color = vec3(0.09, 0.11, 0.15);
uniform vec3 glass_color : source_color = vec3(0.035, 0.055, 0.085);
uniform vec3 roof_color : source_color = vec3(0.035, 0.04, 0.05);
uniform vec3 window_warm : source_color = vec3(1.0, 0.68, 0.32);
uniform vec3 window_cool : source_color = vec3(0.62, 0.84, 1.0);
uniform vec3 accent_color : source_color = vec3(0.15, 0.8, 1.0);
uniform float night_amount = 0.0;
uniform float window_lit_day = 0.12;
uniform float window_lit_night = 0.72;
uniform float window_width = 3.3;
uniform float floor_height = 3.6;
uniform float seed_offset = 0.0;
uniform vec3 fallback_dims = vec3(30.0, 30.0, 90.0);
uniform float glow_strength = 2.6;
uniform float trim_chance = 0.0;
uniform float shopfront_strength = 0.0;

// PBR wall material
uniform sampler2D wall_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D wall_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D wall_orm : filter_linear_mipmap_anisotropic, repeat_enable;
uniform float tex_world_size = 8.0;
uniform float tex_normal_depth = 0.85;

varying vec3 v_world_normal;
varying vec3 v_uv_seed;
varying vec3 v_dims;

float hash21(vec2 p) {
	p = fract(p * vec2(127.1, 311.7));
	p += dot(p, p + 34.23);
	return fract(p.x * p.y);
}

void vertex() {
	v_world_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	v_uv_seed = vec3(UV.x, UV.y, INSTANCE_CUSTOM.x);
	vec3 dims = INSTANCE_CUSTOM.yzw;
	if (dims.x < 0.5) {
		dims = fallback_dims;
	}
	v_dims = dims;
}

void fragment() {
	vec3 n = normalize(v_world_normal);
	float seed = v_uv_seed.z + seed_offset;
	float tile_size = max(tex_world_size, 0.5);

	if (n.y > 0.55) {
		float r = hash21(floor(v_uv_seed.xy * 14.0) + seed);
		vec2 ruv = v_uv_seed.xy * vec2(v_dims.x, v_dims.y) / tile_size;
		vec3 ralb = texture(wall_albedo, ruv).rgb;
		vec3 rorm = texture(wall_orm, ruv).rgb;
		vec3 rnrm = texture(wall_normal, ruv).xyz * 2.0 - 1.0;
		ALBEDO = roof_color * (0.8 + 0.4 * r) * ralb * 1.22;
		ROUGHNESS = clamp(rorm.g, 0.25, 1.0);
		METALLIC = mix(0.15, rorm.b, 0.4);
		AO = mix(1.0, rorm.r, 0.6);
		// Box top UVs run u along -X and v along -Z; generator green points to image-up (+Z).
		vec3 roof_n = normalize(vec3(-rnrm.x * tex_normal_depth, max(rnrm.z, 0.2), rnrm.y * tex_normal_depth));
		NORMAL = normalize((VIEW_MATRIX * vec4(roof_n, 0.0)).xyz);
		EMISSION = vec3(0.0);
	} else {
		float face_w = abs(n.x) > 0.5 ? v_dims.y : v_dims.x;
		float cols = max(1.0, floor(face_w / window_width));
		float rows = max(2.0, floor(v_dims.z / floor_height));
		vec2 gp = vec2(v_uv_seed.x * cols, v_uv_seed.y * rows);
		vec2 cell = floor(gp);
		vec2 f = fract(gp);

		// World-sized texture coordinates: u across the facade, v up the wall.
		vec2 tuv = vec2(v_uv_seed.x * face_w, (1.0 - v_uv_seed.y) * v_dims.z) / tile_size;
		vec3 talb = texture(wall_albedo, tuv).rgb;
		vec3 torm = texture(wall_orm, tuv).rgb;
		vec3 tnrm = texture(wall_normal, tuv).xyz * 2.0 - 1.0;

		float mx = smoothstep(0.17, 0.24, f.x) * (1.0 - smoothstep(0.76, 0.83, f.x));
		float my = smoothstep(0.22, 0.30, f.y) * (1.0 - smoothstep(0.70, 0.79, f.y));
		float win = mx * my;

		float rnd = hash21(cell + vec2(seed * 17.13, seed * 5.71));
		float lit_chance = mix(window_lit_day, window_lit_night, night_amount);
		float lit = step(1.0 - lit_chance, rnd);
		float warmth = step(0.78, hash21(cell * 1.7 + seed * 3.1));
		vec3 wcol = mix(window_warm, window_cool, warmth);
		float flick = 0.72 + 0.28 * hash21(cell * 2.3 + seed);

		vec3 wall = mix(wall_color, wall_color_alt, hash21(vec2(seed, 4.2)));
		float slab = smoothstep(0.94, 1.0, f.y);
		wall *= 0.88 + 0.24 * hash21(vec2(seed * 2.0, 1.7));
		wall *= talb * 1.22;

		vec3 albedo = mix(wall, glass_color, win * 0.84);
		albedo = mix(albedo, wall * 1.16, slab * (1.0 - win));
		ALBEDO = albedo;

		float wall_rough = clamp(torm.g * 1.05, 0.28, 1.0);
		ROUGHNESS = mix(wall_rough, 0.15, win);
		METALLIC = mix(mix(0.18, torm.b, 0.55), 0.72, win);
		AO = mix(mix(1.0, torm.r, 0.7), 1.0, win);

		// Perturb the world normal with the normal map (tangent horizontal, bitangent up).
		vec3 t_world = normalize(cross(vec3(0.0, 1.0, 0.0), n));
		vec3 b_world = cross(n, t_world);
		float nd = tex_normal_depth * mix(1.0, 0.16, win);
		// Generator green points to image-up, but wall v rises upward, so +Y maps to -b_world.
		vec3 n_world = normalize(t_world * tnrm.x * nd - b_world * tnrm.y * nd + n * max(tnrm.z, 0.2));
		NORMAL = normalize((VIEW_MATRIX * vec4(n_world, 0.0)).xyz);

		float emis = mix(0.07, glow_strength, night_amount);
		EMISSION = wcol * win * lit * flick * emis * 0.85;

		// Storefront glow along the bottom of the facade.
		if (shopfront_strength > 0.0) {
			float bottom = 1.0 - smoothstep(0.0, 0.085, v_uv_seed.y);
			float mullion = smoothstep(0.06, 0.1, f.x) * (1.0 - smoothstep(0.9, 0.94, f.x));
			float shop = bottom * mullion * step(0.42, hash21(vec2(seed, 3.3)));
			EMISSION += wcol * shop * shopfront_strength * mix(0.12, 0.6, night_amount);
			ALBEDO = mix(ALBEDO, glass_color, shop * 0.7);
			ROUGHNESS = mix(ROUGHNESS, 0.2, shop);
		}

		// Neon edge trim on selected towers.
		if (trim_chance > 0.0) {
			float strip_zone = step(hash21(vec2(seed, 9.0)), trim_chance);
			float e = min(v_uv_seed.x, 1.0 - v_uv_seed.x);
			float edge_strip = (1.0 - smoothstep(0.0, 0.014, e)) * smoothstep(0.08, 0.16, v_uv_seed.y);
			EMISSION += accent_color * edge_strip * strip_zone * mix(0.2, glow_strength * 0.55, night_amount);
		}
	}
}
