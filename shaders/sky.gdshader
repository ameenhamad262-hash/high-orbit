// sky.gdshader - deep space: three layers of stars (with colours from blue-white to orange), the band of the galaxy,
// coloured nebula clouds with dark dust lanes, and the sun with its corona. Everything is worked out from the view
// direction, so no image files are needed. LIGHT0 is the sun (the DirectionalLight3D in space.gd).
shader_type sky;
render_mode use_quarter_res_pass;      // the soft nebula is worked out at a quarter of the resolution (much faster)

uniform float star_gain = 1.0;
uniform float nebula_gain = 1.0;
uniform vec3 band_normal = vec3(0.28, 0.82, 0.5);

float h13(vec3 p3) {
	p3 = fract(p3 * 0.1031);
	p3 += dot(p3, p3.zyx + 31.32);
	return fract((p3.x + p3.y) * p3.z);
}

vec3 h33(vec3 p3) {
	p3 = fract(p3 * vec3(0.1031, 0.1030, 0.0973));
	p3 += dot(p3, p3.yxz + 33.33);
	return fract((p3.xxy + p3.yxx) * p3.zyx);
}

float n3(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = mix(h13(i), h13(i + vec3(1, 0, 0)), f.x);
	float b = mix(h13(i + vec3(0, 1, 0)), h13(i + vec3(1, 1, 0)), f.x);
	float c = mix(h13(i + vec3(0, 0, 1)), h13(i + vec3(1, 0, 1)), f.x);
	float d = mix(h13(i + vec3(0, 1, 1)), h13(i + vec3(1, 1, 1)), f.x);
	return mix(mix(a, b, f.y), mix(c, d, f.y), f.z);
}

float fbm(vec3 p) {
	float s = 0.0;
	float a = 0.5;
	for (int i = 0; i < 6; i++) {
		s += a * n3(p);
		p = p * 2.03 + vec3(1.7, 9.2, 3.1);
		a *= 0.5;
	}
	return s;
}

vec3 star_colour(float t) {
	if (t < 0.18) return vec3(0.65, 0.75, 1.0);
	if (t < 0.55) return vec3(0.92, 0.94, 1.0);
	if (t < 0.80) return vec3(1.0, 0.95, 0.84);
	if (t < 0.93) return vec3(1.0, 0.84, 0.63);
	return vec3(1.0, 0.67, 0.5);
}

// one layer of stars: a 3D grid of cells round the view; some cells hold a star somewhere near their middle
vec3 stars(vec3 d, float scale, float chance, float size) {
	vec3 p = d * scale;
	vec3 cell = floor(p);
	if (h13(cell) > chance) return vec3(0.0);
	vec3 sp = (cell + 0.25 + 0.5 * h33(cell + 17.0)) / scale;
	float ang = acos(clamp(dot(d, normalize(sp)), -1.0, 1.0));
	float b = exp(-pow(ang / size, 2.0));
	float mag = pow(h13(cell + 5.0), 12.0) * 5.0 + 0.15 + 0.6 * pow(h13(cell + 9.0), 2.0);
	return star_colour(h13(cell + 2.0)) * b * mag;
}

// the soft, slow-changing part: nebula clouds (rgb) and dark dust lanes (alpha)
vec4 nebula(vec3 d) {
	float band = exp(-pow(dot(d, normalize(band_normal)) / 0.20, 2.0));
	float n1 = fbm(d * 2.2 + vec3(3.0));
	float n2 = fbm(d * 4.5 + vec3(11.0, 4.0, 7.0));
	float dust = smoothstep(0.45, 0.75, fbm(d * 6.0 + vec3(5.0, 1.0, 9.0)));
	vec3 neb = mix(vec3(0.20, 0.07, 0.30), vec3(0.04, 0.12, 0.30), smoothstep(0.35, 0.65, n2));
	neb = mix(neb, vec3(0.30, 0.10, 0.18), smoothstep(0.62, 0.8, n1) * 0.6);
	float amount = smoothstep(0.38, 0.75, n1) * (0.35 + 0.9 * band);
	vec3 col = neb * amount * (1.0 - dust * 0.85) * 0.22 * nebula_gain;
	col += vec3(0.55, 0.5, 0.62) * band * (0.5 + 0.5 * n2) * (1.0 - dust) * 0.045 * nebula_gain;
	return vec4(col, dust);
}

void sky() {
	vec3 d = normalize(EYEDIR);
	if (AT_QUARTER_RES_PASS) {
		COLOR = nebula(d).rgb;
		ALPHA = nebula(d).a;
	} else {
		vec4 neb = AT_CUBEMAP_PASS ? nebula(d) : QUARTER_RES_COLOR;
		vec3 col = neb.rgb;
		float dust = neb.a;
		float band = exp(-pow(dot(d, normalize(band_normal)) / 0.20, 2.0));
		// stars: fine faint ones everywhere, more inside the band of the galaxy, a few bright ones
		vec3 s = stars(d, 420.0, 0.006 + 0.03 * band, 0.0010) * 0.35;
		s += stars(d, 230.0, 0.004 + 0.01 * band, 0.0012) * 0.7;
		s += stars(d, 90.0, 0.012, 0.0015) * 1.2;
		col += s * star_gain * (1.0 - dust * 0.6);
		// the sun: a white-hot disc, a tight glow and a wide warm haze
		if (LIGHT0_ENABLED) {
			float a = length(d - LIGHT0_DIRECTION);   // the angle to the sun (for small angles); acos() can give NaN at 1
			col += vec3(1.0, 0.97, 0.9) * 22.0 * (1.0 - smoothstep(0.0075, 0.009, a));
			col += vec3(1.0, 0.86, 0.62) * (exp(-a * 55.0) * 2.5 + exp(-a * 9.0) * 0.25);
		}
		COLOR = col;
	}
}
