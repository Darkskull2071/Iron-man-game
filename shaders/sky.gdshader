shader_type sky;

// Painterly dynamic sky: golden-hour sunset on one side, deep night with stars on the other.
uniform vec3 top_color : source_color = vec3(0.16, 0.30, 0.52);
uniform vec3 horizon_color : source_color = vec3(1.0, 0.58, 0.32);
uniform vec3 ground_color : source_color = vec3(0.06, 0.06, 0.08);
uniform vec3 sun_dir = vec3(-0.45, 0.24, -0.86);
uniform vec3 sun_color : source_color = vec3(1.0, 0.70, 0.38);
uniform float cloud_cover = 0.58;
uniform vec3 cloud_light : source_color = vec3(1.0, 0.84, 0.70);
uniform vec3 cloud_dark : source_color = vec3(0.21, 0.24, 0.33);
uniform float star_amount = 0.0;
uniform float moon_amount = 0.0;
uniform float sky_energy = 1.0;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float noise2(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash21(i), hash21(i + vec2(1.0, 0.0)), f.x),
		mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0, 1.0)), f.x), f.y);
}

float fbm(vec2 p) {
	float v = 0.0;
	float a = 0.5;
	for (int i = 0; i < 5; i++) {
		v += a * noise2(p);
		p = p * 2.03 + vec2(13.1, 7.7);
		a *= 0.5;
	}
	return v;
}

void sky() {
	vec3 d = normalize(EYEDIR);
	float h = d.y;
	float hc = clamp(h, 0.0, 1.0);
	vec3 col = mix(horizon_color, top_color, pow(hc, 0.48));
	col += horizon_color * 0.22 * exp(-abs(h) * 11.0);
	if (h < 0.0) {
		col = mix(horizon_color * 0.5, ground_color, clamp(-h * 4.5, 0.0, 1.0));
	}

	vec3 sd = normalize(sun_dir);
	float sdot = max(dot(d, sd), 0.0);
	col += sun_color * (pow(sdot, 8.0) * 0.34 + pow(sdot, 64.0) * 0.5);

	if (h > -0.02) {
		vec2 p = d.xz / (max(h, 0.0) + 0.18);
		float n = fbm(p * 0.85 + vec2(TIME * 0.004, 0.0));
		float n2 = fbm(p * 1.9 + vec2(4.7, 1.3) - vec2(TIME * 0.006, 0.0));
		float cover = smoothstep(1.04 - cloud_cover, 1.26 - cloud_cover * 0.4, n * 0.78 + n2 * 0.22);
		float horizon_fade = smoothstep(0.0, 0.13, h);
		vec3 cloud_col = mix(cloud_dark, cloud_light, smoothstep(0.36, 0.78, n2));
		cloud_col += sun_color * pow(sdot, 5.0) * 0.8;
		cloud_col = mix(cloud_col, cloud_dark, clamp(h * 1.3, 0.0, 0.55));
		col = mix(col, cloud_col, cover * horizon_fade * 0.92);
	}

	float disc = smoothstep(0.9993, 0.99985, sdot);
	col += sun_color * disc * 5.0 * (1.0 - moon_amount * 0.75);

	if (star_amount > 0.01 && h > 0.0) {
		vec2 sp = d.xz / (d.y + 0.25) * 74.0;
		vec2 cell = floor(sp);
		vec2 f = fract(sp) - 0.5;
		float n = hash21(cell);
		vec2 off = (vec2(hash21(cell + 3.1), hash21(cell + 7.7)) - 0.5) * 0.55;
		float star = step(0.992, n) * smoothstep(0.38, 0.0, length(f - off));
		float twinkle = 0.65 + 0.35 * sin(TIME * 2.4 + n * 100.0);
		col += vec3(0.78, 0.88, 1.0) * star * twinkle * star_amount * smoothstep(0.0, 0.24, h) * 1.7;
	}

	COLOR = col * sky_energy;
}
