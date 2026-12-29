shader_type spatial;
render_mode cull_disabled, specular_disabled, shadows_disabled;

uniform sampler2D tex : source_color, filter_nearest;
uniform vec2 cells = vec2(20.0, 5.0);
uniform vec2 cell = vec2(0.0, 0.0);
uniform bool mirror = false;
uniform float flash = 0.0;
uniform vec3 tint : source_color = vec3(1.0);
uniform float opacity = 1.0;

void vertex() {
	vec3 origin = MODEL_MATRIX[3].xyz;
	float s = length(MODEL_MATRIX[0].xyz);
	vec3 right = normalize(cross(vec3(0.0, 1.0, 0.0), INV_VIEW_MATRIX[2].xyz));
	vec3 back = normalize(cross(right, vec3(0.0, 1.0, 0.0)));
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(vec4(right * s, 0.0), vec4(0.0, s, 0.0, 0.0), vec4(back * s, 0.0), vec4(origin, 1.0));
}

void fragment() {
	vec2 uv = UV;
	if (mirror) {
		uv.x = 1.0 - uv.x;
	}
	vec4 c = texture(tex, (uv + cell) / cells);
	if (c.a < 0.45) {
		discard;
	}
	if (opacity < 1.0 && fract(dot(floor(FRAGCOORD.xy / 3.0), vec2(0.754877, 0.569840))) > opacity) {
		discard;
	}
	ALBEDO = mix(c.rgb * tint, vec3(1.0, 0.95, 0.9), flash);
	// eyes, cores and crystals are painted saturated and bright: let them shine at night
	float hi = max(c.r, max(c.g, c.b));
	float lo = min(c.r, min(c.g, c.b));
	EMISSION = c.rgb * smoothstep(0.45, 0.7, hi - lo) * smoothstep(0.55, 0.8, hi) * 0.9 + vec3(flash * 0.6);
	ROUGHNESS = 1.0;
	NORMAL = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
}
