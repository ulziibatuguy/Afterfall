shader_type spatial;
render_mode specular_disabled;

uniform sampler2D grass : source_color, filter_nearest_mipmap, repeat_enable;
uniform sampler2D dirt : source_color, filter_nearest_mipmap, repeat_enable;
uniform sampler2D forest : source_color, filter_nearest_mipmap, repeat_enable;
uniform sampler2D asphalt : source_color, filter_nearest_mipmap, repeat_enable;
uniform sampler2D rubble : source_color, filter_nearest_mipmap, repeat_enable;
uniform float clouds = 0.22;
uniform float wet = 0.0;

varying vec3 world;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

void fragment() {
	vec2 uv = world.xz * 0.5;
	// transitions are dithered on a coarse grid so edges stay crisp pixel art
	float n = hash(floor(world.xz * 16.0)) * 0.5 + hash(floor(world.xz * 4.0)) * 0.5;
	vec3 col = texture(grass, uv).rgb;
	if (COLOR.g > n) col = texture(forest, uv).rgb;
	if (COLOR.r > n) col = texture(dirt, uv).rgb;
	if (1.0 - COLOR.a > n) col = texture(rubble, uv).rgb;
	if (COLOR.b > n * 0.6 + 0.2) col = texture(asphalt, uv).rgb;
	float macro = sin(world.x * 0.11 + sin(world.z * 0.07) * 2.0) * sin(world.z * 0.09 + sin(world.x * 0.05) * 3.0);
	// cloud shadows drifting across the land
	vec2 drift = world.xz * 0.045 + vec2(TIME * 0.055, TIME * 0.02);
	float cover = smoothstep(0.48, 0.72, vnoise(drift) * 0.65 + vnoise(drift * 2.7) * 0.35);
	ALBEDO = col * (1.0 + macro * 0.11) * (1.0 - cover * clouds) * (1.0 - wet * 0.22);
	ROUGHNESS = 1.0;
}
