// clouds2.gdshader - the home world's cloud layer at real size: fronts and swirls of cloud from warped noise, a
// quiet belt either side of the equator, detail added until it is smaller than a pixel. The layer turns a little
// faster than the ground; the ground shader works out the clouds' shadows from the same sum.
shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_back, diffuse_burley, shadows_disabled;

uniform float cloud_seed = 4.0;
uniform vec3 tint : source_color = vec3(1.0);         // Tartarus: violet storm bands
uniform vec3 sun_world = vec3(-0.5, 0.33, 0.66);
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
	f = f * f * f * (f * (f * 6.0 - 15.0) + 10.0);
	float a = mix(h13(i), h13(i + vec3(1, 0, 0)), f.x);
	float b = mix(h13(i + vec3(0, 1, 0)), h13(i + vec3(1, 1, 0)), f.x);
	float c = mix(h13(i + vec3(0, 0, 1)), h13(i + vec3(1, 0, 1)), f.x);
	float d = mix(h13(i + vec3(0, 1, 1)), h13(i + vec3(1, 1, 1)), f.x);
	return mix(mix(a, b, f.y), mix(c, d, f.y), f.z);
}

// fbm that stops adding octaves once they are smaller than a pixel (px = size of a pixel on the unit sphere)
float fbm_px(vec3 p, float f0, float px, int most) {
	float s = 0.0;
	float a = 0.5;
	float f = f0;
	float norm = 0.0;
	for (int i = 0; i < 14; i++) {
		if (i >= most) break;
		float fade = clamp(1.6 - f * px * 2.2, 0.0, 1.0);
		if (fade <= 0.0) break;
		s += a * n3(p * f) * fade + a * 0.5 * (1.0 - fade);
		norm += a;
		f *= 2.03;
		a *= 0.5;
		p += vec3(1.7, 9.2, 3.1);
	}
	return s / max(norm, 1e-4);
}

void fragment() {
	vec3 q = sp;
	float px = max(length(fwidth(sp)), 1e-6);
	vec3 w = vec3(fbm_px(q + cloud_seed, 2.0, px, 4), fbm_px(q + cloud_seed + 7.3, 2.0, px, 4), 0.0);
	float d = fbm_px(q + w * 0.9 + cloud_seed, 3.0, px, 9);
	float lat = abs(q.y);
	float belt = 0.85 + 0.2 * smoothstep(0.0, 0.25, lat) - 0.25 * smoothstep(0.25, 0.4, lat) * (1.0 - smoothstep(0.5, 0.7, lat));
	float a = smoothstep(0.52, 0.68, d * belt);
	float day = dot(NORMAL, normalize((VIEW_MATRIX * vec4(sun_world, 0.0)).xyz));
	ALBEDO = tint * vec3(0.95, 0.96, 0.98) * (0.85 + 0.15 * d) * mix(0.04, 1.0, smoothstep(-0.18, 0.08, day));
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	ALPHA = a * 0.96;
}
