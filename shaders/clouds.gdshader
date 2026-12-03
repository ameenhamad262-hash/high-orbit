// clouds.gdshader - a thin shell of clouds around the home world; it turns a little faster than the ground.
shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_back, diffuse_burley, shadows_disabled;

uniform float seed = 4.0;
varying vec3 sp;

void vertex() {
	sp = normalize(VERTEX);
}

float h13(vec3 p3) {
	p3 = fract(p3 * 0.1031);
	p3 += dot(p3, p3.zyx + 31.32);
	return fract((p3.x + p3.y) * p3.z);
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

void fragment() {
	vec3 q = sp * 2.4 + vec3(seed);
	float w = fbm(q * 1.5);
	float c = fbm(q + vec3(w * 1.2, 0.0, w));
	float bands = 0.75 + 0.25 * sin(sp.y * 9.0 + w * 4.0);
	float a = smoothstep(0.50, 0.70, c * bands) * 0.92;
	ALBEDO = vec3(0.95, 0.96, 0.98);
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	ALPHA = a;
}
