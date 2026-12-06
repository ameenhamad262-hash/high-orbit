// alien.gdshader - alien metal: dark, hard and faintly iridescent, cut into angular (triangular) panels. A few panel
// seams glow teal, and some faces are lights (UV2.y = 1: exhausts, emitters, crystals, hangar lights).
// UV is in units; UV2.x is a random number per face (each face is its own panel), UV2.y what the face is:
//   0 armour   1 glowing   2 dark recess   3 trim (lighter metal)
shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform vec3 base : source_color = vec3(0.27, 0.265, 0.3);
uniform vec3 base2 : source_color = vec3(0.33, 0.26, 0.38);     // violet-bronze panels
uniform vec3 trim : source_color = vec3(0.46, 0.45, 0.5);
uniform vec3 glow_c : source_color = vec3(0.32, 1.0, 0.86);
uniform float t = 0.0;
uniform float glow = 1.0;
uniform float hurt = 0.0;          // 0..1: the ship is badly damaged (its lights flicker red)

float h12(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

void fragment() {
	float kind = UV2.y;
	float sd = UV2.x;
	float ndv = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	vec3 hurt_c = vec3(1.0, 0.22, 0.12);
	float flick = 0.5 + 0.5 * sin(t * 9.0 + sd * 40.0);
	if (kind > 0.5 && kind < 1.5) {
		// a light: steady, with a slow breathing pulse; damaged ships flicker red
		float pulse = 0.88 + 0.12 * sin(t * 2.2 + sd * 30.0);
		vec3 c = mix(glow_c, hurt_c, hurt * flick);
		ALBEDO = c * 0.1;
		EMISSION = c * 2.6 * glow * pulse * (1.0 - 0.6 * hurt * (1.0 - flick));
		ROUGHNESS = 0.35;
		METALLIC = 0.0;
	} else if (kind > 1.5 && kind < 2.5) {
		// a dark recess: almost black inside, a faint glow from deep within
		ALBEDO = vec3(0.01, 0.011, 0.014);
		ROUGHNESS = 0.9;
		METALLIC = 0.1;
		EMISSION = glow_c * 0.05 * glow;
	} else {
		// armour: a triangular lattice of panels, every panel its own shade
		vec2 p = UV * 0.075 + vec2(sd * 7.1, sd * 3.3);
		vec2 g = vec2(p.x + p.y * 0.5, p.y * 0.8660254);
		vec2 cell = floor(g);
		vec2 f = fract(g);
		float up = step(f.x, f.y);
		vec2 id = cell * 2.0 + vec2(up, 0.0);
		float r = h12(id + sd * 13.0);
		float e = (up > 0.5) ? min(min(f.x, 1.0 - f.y), (f.y - f.x) * 0.7071) : min(min(f.y, 1.0 - f.x), (f.x - f.y) * 0.7071);
		float px = length(fwidth(g));
		float far_k = clamp(1.0 - px * 9.0, 0.0, 1.0);          // far away the seams would be thinner than a pixel
		float seam = (1.0 - smoothstep(px * 0.6, px * 1.4 + 0.012, e)) * far_k;
		vec3 col = mix(base, base2, step(0.9, r) * 0.7) * (0.9 + 0.2 * r);
		if (kind > 2.5) {
			col = trim * (0.8 + 0.3 * r);
		}
		col = mix(col, col * 0.25, seam);
		// thin-film sheen: the metal shifts a little in hue with the angle you see it at
		vec3 film = 0.5 + 0.5 * cos(6.2831 * (vec3(0.0, 0.33, 0.67) + ndv * 1.2 + r * 0.25));
		col *= mix(vec3(1.0), film * 1.3, 0.16);
		ALBEDO = col;
		METALLIC = 0.5;
		ROUGHNESS = 0.32 + 0.26 * r;
		// a few panels have glowing seams
		float lit = step(0.86, h12(id * 1.7 + 3.0 + sd));
		vec3 sc = mix(glow_c, hurt_c, hurt * flick);
		EMISSION = sc * seam * lit * 1.6 * glow + sc * (1.0 - far_k) * 0.012 * glow;
	}
}
