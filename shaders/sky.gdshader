shader_type sky;

uniform vec3 sun_dir = vec3(-0.45, 0.45, -0.77);
uniform float day = 1.0;
uniform float dusk = 0.0;
uniform float overcast = 0.0;
uniform float under = 0.0; // 1 in the Undercroft: there is no sky down there

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

// horizontal noise that repeats every "period" cells, so clouds have no seam
float wrap_noise(vec2 p, float period) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float x0 = mod(i.x, period);
	float x1 = mod(i.x + 1.0, period);
	return mix(mix(hash(vec2(x0, i.y)), hash(vec2(x1, i.y)), f.x), mix(hash(vec2(x0, i.y + 1.0)), hash(vec2(x1, i.y + 1.0)), f.x), f.y);
}

float ridge(float a, float freq, float off) {
	// periodic in azimuth so there is no seam behind the player
	vec2 c = vec2(cos(a), sin(a)) * freq + off;
	return noise(c) * 0.65 + noise(c * 2.7) * 0.25 + noise(c * 7.0) * 0.10;
}

void sky() {
	float az = floor(atan(EYEDIR.x, EYEDIR.z) * 180.0) / 180.0;
	float el = floor(EYEDIR.y * 180.0) / 180.0;
	vec3 top = mix(vec3(0.02, 0.03, 0.10), vec3(0.24, 0.36, 0.60), day);
	vec3 mid = mix(vec3(0.06, 0.08, 0.21), vec3(0.55, 0.67, 0.80), day);
	vec3 low = mix(vec3(0.13, 0.13, 0.27), vec3(0.86, 0.80, 0.70), day);
	mid = mix(mid, vec3(0.72, 0.45, 0.52), dusk * 0.7);
	low = mix(low, vec3(1.0, 0.56, 0.30), dusk);
	vec3 col = el > 0.22 ? mix(mid, top, clamp((el - 0.22) * 1.8, 0.0, 1.0)) : mix(low, mid, clamp(el / 0.22, 0.0, 1.0));
	vec2 star_cell = floor(vec2(az * 140.0, el * 220.0));
	if (day < 0.6 && el > 0.05 && hash(star_cell) > 0.992) {
		col += vec3(0.8, 0.85, 1.0) * (0.6 - day) * (0.6 + 0.4 * sin(TIME * 2.0 + hash(star_cell) * 90.0));
	}
	float s = dot(EYEDIR, normalize(sun_dir));
	if (day > 0.35) {
		if (s > 0.9985) col = vec3(1.0, 0.97, 0.82);
		col += vec3(0.42, 0.24, 0.08) * pow(max(s, 0.0), 40.0) * (1.0 - overcast);
		col += vec3(0.5, 0.36, 0.14) * pow(max(s, 0.0), 420.0) * (1.0 - overcast);
	} else {
		if (s > 0.9988) col = vec3(0.88, 0.91, 1.0);
		col += vec3(0.10, 0.13, 0.26) * pow(max(s, 0.0), 80.0);
	}
	vec2 cp = vec2((az / TAU + 0.5) * 32.0 + TIME * 0.006, el * 22.0);
	float cl = wrap_noise(cp, 32.0) * 0.6 + wrap_noise(cp * 3.0, 96.0) * 0.4;
	vec3 cloud = mix(vec3(0.16, 0.17, 0.30), mix(vec3(0.98, 0.90, 0.82), vec3(1.0, 0.66, 0.48), dusk), day);
	if (el > 0.12 && el < 0.55 && cl > 0.62 - overcast * 0.35) col = mix(col, mix(cloud, vec3(0.42, 0.45, 0.54), overcast), cl > 0.72 ? 0.85 : 0.5);
	float light = mix(0.22, 1.0, day);
	float far_h = ridge(az, 5.0, 3.0) * 0.27 - 0.01;
	if (el < far_h) {
		col = vec3(0.42, 0.47, 0.64) * light;
		if (el > far_h - 0.035 - noise(vec2(cos(az), sin(az)) * 60.0) * 0.03 && far_h > 0.11) col = vec3(0.90, 0.88, 0.90) * light;
	}
	float near_h = ridge(az, 8.0, 17.0) * 0.12 + noise(vec2(cos(az), sin(az)) * 90.0) * 0.012;
	if (el < near_h) col = vec3(0.23, 0.33, 0.38) * light;
	if (el < 0.0) col = vec3(0.25, 0.30, 0.26) * light;
	col = mix(col, vec3(dot(col, vec3(0.3, 0.5, 0.2))) * 0.85, overcast * 0.6);
	COLOR = mix(col, vec3(0.015, 0.01, 0.03), under);
}
