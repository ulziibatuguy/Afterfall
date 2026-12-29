shader_type spatial;
render_mode cull_disabled, specular_disabled, shadows_disabled;

// A character sheet with the held weapon slotted in: over the body when the
// hand is nearer than the chest, behind it otherwise, always under the fingers.
uniform sampler2D tex : source_color, filter_nearest;
uniform sampler2D weapon : source_color, filter_nearest;
uniform vec2 cells = vec2(1.0, 8.0);
uniform vec2 cell = vec2(0.0, 0.0);
uniform vec2 wcells = vec2(1.0, 8.0);
uniform vec2 wcell = vec2(0.0, 0.0);
uniform vec2 woff = vec2(0.0, 0.0);
uniform bool armed = false;
uniform bool wfront = true;
uniform float opacity = 1.0;
uniform float flash = 0.0;

void vertex() {
	vec3 origin = MODEL_MATRIX[3].xyz;
	vec3 right = normalize(cross(vec3(0.0, 1.0, 0.0), INV_VIEW_MATRIX[2].xyz));
	vec3 back = normalize(cross(right, vec3(0.0, 1.0, 0.0)));
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(vec4(right, 0.0), vec4(0.0, 1.0, 0.0, 0.0), vec4(back, 0.0), vec4(origin, 1.0));
}

void fragment() {
	// the quad is 192 px square with the 128 px body cell 32 px in
	vec2 body_px = UV * 192.0 - vec2(32.0);
	vec4 body = vec4(0.0);
	if (all(greaterThanEqual(body_px, vec2(0.0))) && all(lessThan(body_px, vec2(128.0)))) {
		body = texture(tex, (body_px / 128.0 + cell) / cells);
	}
	vec4 c = body;
	if (armed) {
		vec2 wp = body_px - woff;
		if (all(greaterThanEqual(wp, vec2(0.0))) && all(lessThan(wp, vec2(128.0)))) {
			vec4 w = texture(weapon, (wp / 128.0 + wcell) / wcells);
			bool fingers = body.a > 0.96 && body.a < 0.99;
			if (w.a > 0.5 && (body.a < 0.45 || (wfront && !fingers))) {
				c = w;
			}
		}
	}
	if (c.a < 0.45) {
		discard;
	}
	if (opacity < 1.0 && fract(dot(floor(FRAGCOORD.xy / 3.0), vec2(0.754877, 0.569840))) > opacity) {
		discard;
	}
	ALBEDO = mix(c.rgb, vec3(1.0, 0.4, 0.35), flash);
	float hi = max(c.r, max(c.g, c.b));
	float lo = min(c.r, min(c.g, c.b));
	EMISSION = c.rgb * smoothstep(0.5, 0.75, hi - lo) * smoothstep(0.75, 0.95, hi) * 0.6;
	ROUGHNESS = 1.0;
	NORMAL = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
}
