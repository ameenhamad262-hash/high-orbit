// alien.gdshader - the alien ships' living shell: dark violet, glossy like a beetle, with a shimmer that changes
// colour with the viewing angle and glowing veins that pulse slowly. UV is in units (around, along).
shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform vec3 base : source_color = vec3(0.15, 0.06, 0.21);
uniform vec3 sheen_a : source_color = vec3(0.15, 0.85, 0.8);
uniform vec3 sheen_b : source_color = vec3(0.85, 0.25, 0.85);
uniform vec3 vein : source_color = vec3(0.45, 0.8, 1.0);
uniform float t = 0.0;
uniform float glow = 1.0;
uniform float hurt = 0.0;          // 0..1: the ship is badly damaged (veins flicker red)

float h12(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

vec2 h22(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * vec3(0.1031, 0.1030, 0.0973));
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.xx + p3.yz) * p3.zy);
}

float vn(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h12(i), h12(i + vec2(1, 0)), f.x), mix(h12(i + vec2(0, 1)), h12(i + vec2(1, 1)), f.x), f.y);
}

float fbm(vec2 p) {
	float s = 0.0;
	float a = 0.5;
	for (int i = 0; i < 4; i++) {
		s += a * vn(p);
		p = p * 2.1 + vec2(5.3, 1.7);
		a *= 0.5;
	}
	return s;
}

// distance to the nearest border between cells (the veins)
float cell_edge(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	float d1 = 8.0;
	float d2 = 8.0;
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			vec2 g = vec2(float(x), float(y));
			vec2 o = h22(i + g);
			float d = length(g + o - f);
			if (d < d1) { d2 = d1; d1 = d; } else if (d < d2) { d2 = d; }
		}
	}
	return d2 - d1;
}

void fragment() {
	vec2 uv = UV * 0.013 + UV2.x * 13.0;
	float n = fbm(uv * 3.0);
	float e = cell_edge(uv * 1.3 + vec2(n * 0.5));
	float px = length(fwidth(uv * 1.3));
	// far away the veins get thinner than a pixel: fade them to a faint even glow instead of letting them spread
	float vfade = clamp(1.0 - px * 14.0, 0.0, 1.0);
	float veins = (1.0 - smoothstep(0.012, 0.035, e)) * vfade + 0.06 * (1.0 - vfade);
	float ffade = clamp(1.0 - px * 45.0, 0.0, 1.0);
	float fine = (1.0 - smoothstep(0.02, 0.06, cell_edge(uv * 5.0 + vec2(n)))) * ffade;   // a finer web between the veins
	float pulse = 0.5 + 0.5 * sin(t * 1.3 + uv.y * 6.0 + n * 6.0);
	float ndv = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	vec3 irid = mix(sheen_a, sheen_b, 0.5 + 0.5 * sin(ndv * 8.0 + n * 7.0));
	vec3 vc = mix(vein, vec3(1.0, 0.25, 0.15), hurt * (0.5 + 0.5 * sin(t * 9.0 + uv.x * 3.0)));
	vec3 shell = base * (0.6 + 0.8 * n);
	shell = mix(shell, base * 0.35, fine * 0.6);
	ALBEDO = shell;
	METALLIC = 0.55;
	ROUGHNESS = 0.2 + 0.25 * n;
	CLEARCOAT = 1.0;
	CLEARCOAT_ROUGHNESS = 0.08;
	EMISSION = vc * veins * (0.35 + 0.65 * pulse) * glow * 1.4 + irid * pow(1.0 - ndv, 4.0) * 0.12 * glow;
	// the veins are a little sunk into the shell, the fine web a little raised
	float hgt = -veins * 1.5 + fine * 0.4 + n * 3.0;
	vec3 dpdx = dFdx(VERTEX);
	vec3 dpdy = dFdy(VERTEX);
	vec3 nrm = NORMAL;
	vec3 r1 = cross(dpdy, nrm);
	vec3 r2 = cross(nrm, dpdx);
	float dt = dot(dpdx, r1);
	vec3 nn = abs(dt) * nrm - sign(dt) * (dFdx(hgt) * r1 + dFdy(hgt) * r2);
	if (dot(nn, nn) > 1e-12) NORMAL = normalize(nn);
}
