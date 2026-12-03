// shield.gdshader - an energy shield: invisible until something hits it. Each hit lights up a patch of hexagons
// round the point of impact and sends a ripple out over the bubble; both fade in about two seconds.
// hits[i] = (point on the unit sphere in the shield's own space, time of the hit in seconds).
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

uniform vec3 color : source_color = vec3(0.38, 0.72, 1.0);
uniform float flash = 0.0;
uniform float now = 0.0;
uniform vec4 hits[8];
uniform float hex_scale = 28.0;

varying vec3 op;

void vertex() {
	op = normalize(VERTEX);
}

float hex_edge(vec2 p) {
	vec2 r = vec2(1.0, 1.7320508);
	vec2 h = r * 0.5;
	vec2 a = mod(p, r) - h;
	vec2 b = mod(p - h, r) - h;
	vec2 g = dot(a, a) < dot(b, b) ? a : b;
	vec2 ag = abs(g);
	float d = max(dot(ag, normalize(vec2(1.0, 1.7320508))), ag.x);
	return 0.5 - d;
}

void fragment() {
	vec2 sph = vec2(atan(op.z, op.x) / 6.2831853 + 0.5, asin(clamp(op.y, -1.0, 1.0)) / 3.14159 + 0.5);
	vec2 hp = vec2(sph.x * hex_scale * 2.0, sph.y * hex_scale);
	float edge = 1.0 - smoothstep(0.0, 0.07 + fwidth(hp.x) * 1.5, hex_edge(hp));
	float glow = 0.0;
	float ripple = 0.0;
	for (int i = 0; i < 8; i++) {
		float age = now - hits[i].w;
		if (age >= 0.0 && age < 2.0) {
			float d = acos(clamp(dot(op, normalize(hits[i].xyz)), -1.0, 1.0));
			float fade = 1.0 - age / 2.0;
			glow += exp(-pow(d / (0.22 + age * 0.25), 2.0)) * fade * fade;
			ripple += exp(-pow((d - age * 1.3) / 0.07, 2.0)) * fade;
		}
	}
	float a = glow * (0.3 + 1.5 * edge) + ripple * (0.4 + 0.9 * edge) + flash * 0.07 * (0.2 + edge);
	float rim = pow(1.0 - abs(dot(NORMAL, VIEW)), 2.0);
	a *= 0.55 + 0.9 * rim;
	if (!FRONT_FACING) a *= 0.35;
	ALBEDO = color * 2.6;
	ALPHA = clamp(a, 0.0, 1.0);
}
