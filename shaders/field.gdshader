// field.gdshader - the field across a hangar opening that keeps the air in (bay_build.gd). A still, thin sheet of pale
// light: faint in the middle so you see into the hangar through it, bright along the emitters at its top and bottom,
// with fine level lines between them, and brighter when you see it edge-on (you look through more of it). It is
// added on top of what is behind it. Nothing moves.
//   UV = place in the opening (0..1 across, 0..1 up), COLOR = the field's colour
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;

#include "res://shaders/cut.gdshaderinc"

uniform float lights = 1.0;
uniform float strength = 1.0;

void vertex() {
	lpos = VERTEX;
}

void fragment() {
	if (cut_away(lpos, cut_side, cut_z)) discard;
	vec2 q = UV;
	float ey = min(q.y, 1.0 - q.y);
	float ex = min(q.x, 1.0 - q.x);
	// brightest along the emitters (top and bottom), a soft wash over the rest
	float g = 0.045 + 0.9 * exp(-ey * 18.0) + 0.12 * exp(-ex * 40.0);
	// fine level lines between the emitters, smoothed away before they get smaller than a pixel
	float f = q.y * 60.0;
	float fw = fwidth(f);
	float lines = 0.5 + 0.5 * cos(f * 6.2832);
	g *= 0.88 + 0.24 * mix(lines, 0.5, smoothstep(0.25, 0.6, fw));
	// edge-on, you look through more of the sheet
	float facing = abs(dot(normalize(NORMAL), normalize(VIEW)));
	g *= mix(1.7, 1.0, smoothstep(0.1, 0.7, facing));
	ALBEDO = pow(COLOR.rgb, vec3(2.2)) * g * 0.6 * strength * lights;
}
