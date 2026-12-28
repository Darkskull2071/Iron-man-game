shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

// Stylized bay water with reflective PBR surface and shimmering sun/city glints.
uniform vec3 deep_color : source_color = vec3(0.015, 0.045, 0.075);
uniform vec3 shallow_color : source_color = vec3(0.035, 0.10, 0.14);
uniform vec3 glint_color : source_color = vec3(1.0, 0.72, 0.42);
uniform vec3 city_glow : source_color = vec3(1.0, 0.58, 0.28);
uniform float night_amount = 0.0;

varying vec3 wpos;

float hash21(vec2 p) {
	p = fract(p * vec2(127.1, 311.7));
	p += dot(p, p + 34.23);
	return fract(p.x * p.y);
}

float noise2(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash21(i), hash21(i + vec2(1.0, 0.0)), f.x),
		mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0, 1.0)), f.x), f.y);
}

float waves(vec2 p) {
	float v = noise2(p * 0.08 + vec2(TIME * 0.12, TIME * 0.05));
	v += 0.5 * noise2(p * 0.21 + vec2(-TIME * 0.09, TIME * 0.11));
	v += 0.25 * noise2(p * 0.55 + vec2(TIME * 0.17, -TIME * 0.07));
	return v / 1.75;
}

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = wpos.xz;
	float w = waves(p);
	float fine = noise2(p * 0.9 + vec2(TIME * 0.35, -TIME * 0.22));
	float ripple = smoothstep(0.66, 0.94, w + fine * 0.12);

	vec3 col = mix(deep_color, shallow_color, smoothstep(0.25, 0.8, w));
	ALBEDO = col;
	// Matte treatment keeps the grazing horizon from turning into a mirror stripe.
	ROUGHNESS = mix(0.55, 0.86, 1.0 - w);
	METALLIC = 0.04;
	SPECULAR = 0.18;

	float glint = pow(clamp(w * fine * 1.5, 0.0, 1.0), 3.0) * (1.0 - night_amount * 0.55);
	EMISSION = glint_color * glint * 0.10
		+ city_glow * ripple * night_amount * 0.22
		+ city_glow * w * night_amount * 0.04;
}
