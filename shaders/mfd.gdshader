// mfd.gdshader - the cockpit's screens. UV 0..1 across each screen; UV2.y says which one: 0 radar, 1 ship status,
// 2 weapons. Everything is drawn here: thin lines, rings and bars in a soft cyan glow on a dark glass.
shader_type spatial;
render_mode unshaded;

uniform float t = 0.0;
uniform vec3 ink : source_color = vec3(0.35, 0.85, 1.0);
uniform vec3 warn : source_color = vec3(1.0, 0.7, 0.25);

float line(float d, float w) {
	return 1.0 - smoothstep(w * 0.5, w, abs(d));
}

void fragment() {
	vec2 uv = UV;
	float which = UV2.y;
	vec3 c = vec3(0.01, 0.02, 0.03);
	float a = 0.0;
	vec3 col = ink;
	if (which < 0.5) {
		// radar: rings, a sweep, blips
		vec2 p = (uv - vec2(0.5, 0.55)) * 2.0;
		float r = length(p);
		a += line(r - 0.33, 0.02) + line(r - 0.66, 0.02) + line(r - 0.98, 0.025);
		a += line(p.x, 0.015) * step(r, 1.0) * 0.5 + line(p.y, 0.015) * step(r, 1.0) * 0.5;
		float ang = atan(p.y, p.x);
		float sw = fract((ang / 6.2831) - t * 0.25);
		a += smoothstep(0.85, 1.0, sw) * step(r, 1.0) * 0.5;
		a += (1.0 - smoothstep(0.0, 0.04, length(p - vec2(0.3, -0.45)))) * 2.0;
		a += (1.0 - smoothstep(0.0, 0.04, length(p - vec2(-0.5, -0.2)))) * 2.0;
		a += (1.0 - smoothstep(0.0, 0.05, length(p))) * 1.5;
	} else if (which < 1.5) {
		// ship status: a top view outline (a chevron) and three bars
		vec2 p = uv - vec2(0.5, 0.4);
		float chev = line(abs(p.x) * 1.4 + p.y * 1.0 - 0.05, 0.02) * step(-0.2, p.y) * step(p.y, 0.18);
		a += chev;
		for (int i = 0; i < 3; i++) {
			float y = 0.68 + float(i) * 0.1;
			float fill = (i == 0) ? 0.82 : ((i == 1) ? 0.55 : 0.35);
			float inside = step(0.15, uv.x) * step(uv.x, 0.15 + 0.7 * fill) * step(abs(uv.y - y), 0.025);
			float frame = step(abs(uv.y - y), 0.035) * (line(uv.x - 0.15, 0.01) + line(uv.x - 0.85, 0.01));
			a += inside * 0.9 + frame;
			if (i == 2) col = mix(col, warn, inside);
		}
	} else {
		// weapons: four missile boxes, a heat bar
		for (int i = 0; i < 4; i++) {
			vec2 c0 = vec2(0.2 + float(i) * 0.2, 0.35);
			vec2 d = abs(uv - c0) - vec2(0.06, 0.12);
			float box = step(max(d.x, d.y), 0.0);
			float edge = line(max(d.x, d.y), 0.015);
			a += edge + box * (i < 3 ? 0.7 : 0.0);
		}
		float heat = step(0.1, uv.x) * step(uv.x, 0.1 + 0.8 * (0.5 + 0.3 * sin(t))) * step(abs(uv.y - 0.75), 0.04);
		a += heat;
		col = mix(col, warn, heat);
	}
	float edge = step(0.03, uv.x) * step(uv.x, 0.97) * step(0.03, uv.y) * step(uv.y, 0.97);
	ALBEDO = c + col * clamp(a, 0.0, 1.5) * 1.6 * edge;
}
