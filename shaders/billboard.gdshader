shader_type spatial;
render_mode cull_disabled, specular_disabled, shadows_disabled;

uniform sampler2D tex : source_color, filter_nearest_mipmap;
uniform vec2 cells = vec2(1.0, 1.0);
uniform vec2 cell = vec2(0.0, 0.0);
uniform float sway = 0.0;
uniform bool near_fade = false;
uniform float opacity = 1.0;

varying float shade;
varying vec3 world;

void vertex() {
	vec3 origin = MODEL_MATRIX[3].xyz;
	vec3 right = normalize(cross(vec3(0.0, 1.0, 0.0), INV_VIEW_MATRIX[2].xyz));
	vec3 back = normalize(cross(right, vec3(0.0, 1.0, 0.0)));
	float bend = sin(TIME * 1.7 + origin.x * 0.63 + origin.z * 0.41) * sway * UV2.y;
	world = origin + right * (VERTEX.x + bend) + vec3(0.0, VERTEX.y, 0.0);
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(vec4(right, 0.0), vec4(0.0, 1.0, 0.0, 0.0), vec4(back, 0.0), vec4(origin, 1.0));
	VERTEX.x += bend;
	shade = 1.0;
	if (INSTANCE_CUSTOM.y > 0.0) {
		shade = INSTANCE_CUSTOM.y;
		if (INSTANCE_CUSTOM.x > 0.5) {
			UV.x = UV2.x - UV.x;
		}
	}
}

void fragment() {
	vec2 uv = (UV + cell) / cells;
	vec2 texels = uv * vec2(textureSize(tex, 0));
	vec2 dx = dFdx(texels);
	vec2 dy = dFdy(texels);
	// stay on sharp texels up close; allow one mip level far away so leaves do not sparkle
	float lod = floor(clamp(0.5 * log2(max(dot(dx, dx), dot(dy, dy))), 0.0, 1.0));
	vec4 c = textureLod(tex, uv, lod);
	if (c.a < 0.45) {
		discard;
	}
	if (opacity < 1.0 && fract(dot(floor(FRAGCOORD.xy / 3.0), vec2(0.754877, 0.569840))) > opacity) {
		discard;
	}
	if (near_fade) {
		float d = length(world.xz - CAMERA_POSITION_WORLD.xz);
		float dither = fract(dot(floor(FRAGCOORD.xy / 3.0), vec2(0.754877, 0.569840)));
		if (d < 2.6 && dither > (d - 1.0) / 1.6) {
			discard;
		}
	}
	ALBEDO = c.rgb * shade;
	ROUGHNESS = 1.0;
	// light sprites like the ground so they sit in the scene whatever the view angle
	NORMAL = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
}
