// gunring.gdshader - the accelerator collars of a main gun. While the gun charges they light up one after the
// other from the back (UV2.x = which collar, 0.0 .. 0.9; the muzzle collar is 1.0).
shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

#include "res://shaders/cut.gdshaderinc"

uniform float charge = 0.0;
uniform vec3 glow : source_color = vec3(1.0, 0.5, 0.18);

void vertex() {
	lpos = VERTEX;
}

void fragment() {
	if (cut_away(lpos, cut_side, cut_z)) discard;
	float k = UV2.x * 10.0;
	float lit = clamp(charge * 14.0 - k * 0.9, 0.0, 1.0);
	ALBEDO = vec3(0.50, 0.52, 0.57) * COLOR.rgb;
	METALLIC = 0.9;
	ROUGHNESS = 0.28;
	EMISSION = glow * lit * lit * 7.0;
}
