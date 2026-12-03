// bore.gdshader - the lining of a main gun's bore: dark, and while the gun charges a glow fills it from the back.
shader_type spatial;
render_mode diffuse_burley;

#include "res://shaders/cut.gdshaderinc"

uniform float charge = 0.0;
uniform vec3 glow : source_color = vec3(1.0, 0.68, 0.38);

void vertex() {
	lpos = VERTEX;
}

void fragment() {
	if (cut_away(lpos, cut_side, cut_z)) discard;
	float y = UV.y;                                       // 0 = back end, 1 = muzzle
	float front = charge * 1.2;
	float lit = (1.0 - smoothstep(front - 0.2, front, y)) * charge;
	ALBEDO = vec3(0.02, 0.02, 0.025);
	METALLIC = 0.6;
	ROUGHNESS = 0.5;
	EMISSION = glow * lit * 9.0;
}
