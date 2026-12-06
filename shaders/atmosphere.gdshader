// atmosphere.gdshader - the glowing rim of air round the home world: a slightly bigger sphere, drawn additively,
// strongest where we look through the most air (its edge), and only on the side the sun lights.
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_back, shadows_disabled, fog_disabled;

uniform vec3 color : source_color = vec3(0.33, 0.58, 1.0);
uniform vec3 sun_world = vec3(-0.5, 0.33, 0.66);
uniform float strength = 1.0;
uniform float falloff = 2.2;                         // higher: the glow stays nearer the edge (for a planet seen from low orbit)

void fragment() {
	float ndv = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float rim = pow(1.0 - ndv, falloff) * smoothstep(0.0, 0.12, ndv);
	vec3 s = normalize((VIEW_MATRIX * vec4(sun_world, 0.0)).xyz);
	float lit = clamp(dot(NORMAL, s) * 1.1 + 0.12, 0.0, 1.0);
	vec3 sunset = vec3(1.0, 0.55, 0.3) * pow(1.0 - abs(dot(NORMAL, s)), 6.0) * 0.6;
	ALBEDO = (color + sunset) * strength * 1.5;
	ALPHA = clamp(rim * lit, 0.0, 1.0);
}
