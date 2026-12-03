// fx.gdshader - every glow in the game is a flat square or strip turned to face the camera (see fx.gd).
// UV2.x: whole part = what it is (0 soft glow, 1 ring, 2 fireball, 3 streak), fraction = a random number.
// UV2.y = brightness (it can go far above 1: the glow of the camera picks that up).
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

float h12(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

float vn(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h12(i), h12(i + vec2(1, 0)), f.x), mix(h12(i + vec2(0, 1)), h12(i + vec2(1, 1)), f.x), f.y);
}

void fragment() {
	float kind = floor(UV2.x + 0.001);
	float sd = fract(UV2.x);
	float r = length(UV);
	float a = 0.0;
	if (kind < 0.5) {                                    // soft glow
		a = pow(clamp(1.0 - r, 0.0, 1.0), 2.2);
	} else if (kind < 1.5) {                             // thin ring (shock waves)
		a = exp(-pow((r - 0.86) / 0.05, 2.0)) + 0.3 * exp(-pow((r - 0.72) / 0.16, 2.0));
		a *= 1.0 - smoothstep(0.97, 1.0, r);
	} else if (kind < 2.5) {                             // fireball: a soft disc broken up by billowing noise
		vec2 p = UV * 2.4 + sd * 57.0;
		float n = vn(p) * 0.55 + vn(p * 2.3 + 3.1) * 0.3 + vn(p * 5.3 + 7.7) * 0.15;
		a = clamp(1.0 - r * (0.72 + 0.6 * n), 0.0, 1.0);
		a = pow(a, 1.4) * (0.5 + 0.9 * n);
	} else {                                             // streak: UV.y runs -1..1 across it
		a = pow(clamp(1.0 - abs(UV.y), 0.0, 1.0), 1.6);
	}
	ALBEDO = COLOR.rgb * UV2.y;
	ALPHA = clamp(a * COLOR.a, 0.0, 1.0);
}
