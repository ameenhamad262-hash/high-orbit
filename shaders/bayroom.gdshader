// bayroom.gdshader - the inside of a hangar or launch tube behind an opening in a warship's hull (bay_build.gd).
// The rooms are lit from inside, not by the sun, so the light is worked out here: rows of ceiling lights down the
// hall make pools on the deck, surfaces facing up get the most light, corners and the deck's edges are darker, and
// the air in the hall softens what is far away (a little haze towards the lamps' colour). Nothing moves.
//   UV    = place on the surface in units (deck/ceiling: across, along; walls: along, up; end walls: across, up)
//   UV2   = (depth into the room in units, kind)
//   COLOR = paint, or the light's colour for lamps, windows and glows
// kinds: 0 deck, 1 wall panels, 2 ceiling, 3 structure, 4 lamp, 5 hazard stripes, 6 lit windows, 7 parked craft,
//        8 glow (the bright launch deck / lift hall beyond), 9 deck with landing pads
shader_type spatial;
render_mode unshaded, cull_back, depth_draw_opaque;

#include "res://shaders/cut.gdshaderinc"

uniform float lights = 1.0;
uniform float pool_len = 12.0;   // the spacing of the ceiling lights down the hall

varying vec3 lnorm;

void vertex() {
	lpos = VERTEX;
	lnorm = NORMAL;
}

float h12(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

// 1 on the seams of a grid of cells s, a line w wide, faded out once the cells are only a few pixels across
float seams(vec2 uv, vec2 s, float w) {
	vec2 px = fwidth(uv);
	vec2 f = abs(fract(uv / s + 0.5) - 0.5) * s;
	vec2 l = 1.0 - smoothstep(vec2(w), vec2(w) + px * 1.5, f);
	float fade = 1.0 - smoothstep(0.08, 0.3, max(px.x / s.x, px.y / s.y));
	return max(l.x, l.y) * fade;
}

void fragment() {
	if (cut_away(lpos, cut_side, cut_z)) discard;
	float depth = UV2.x;
	float kind = UV2.y;
	vec3 n = normalize(lnorm);
	vec3 paint = pow(COLOR.rgb, vec3(2.2));      // the paint is given like a colour picker's: make it linear
	vec2 uv = UV;
	vec3 col;
	float glow = 0.0;
	// light: from the ceiling rows, in pools down the hall; faces turned up see it best
	float pool = 0.5 + 0.5 * cos(6.2832 * depth / pool_len);
	float up = max(n.y, 0.0);
	float light = 0.55 + 0.35 * up + 0.15 * (1.0 - abs(n.y)) + 0.55 * pool * pool * up;
	if (kind < 0.5 || (kind > 8.5)) {
		// deck plates: big plates with dark seams, scuffs; landing pads on the recovery deck
		float plate = h12(floor(uv / 6.0));
		col = paint * (0.88 + 0.16 * plate);
		col *= 1.0 - 0.45 * seams(uv, vec2(6.0), 0.06);
		if (kind > 8.5) {
			vec2 c = vec2(mod(uv.x, 20.0) - 10.0, mod(uv.y, 24.0) - 12.0);
			float r = length(c);
			float pw = fwidth(r);
			float ring = 1.0 - smoothstep(0.25, 0.25 + pw * 1.5, abs(r - 4.2));
			float dot_ = 1.0 - smoothstep(0.5, 0.5 + pw * 1.5, r);
			col = mix(col, vec3(0.9, 0.42, 0.06), (ring + dot_) * 0.8 * (1.0 - smoothstep(0.5, 2.0, pw * 4.0)));
		}
	} else if (kind < 1.5) {
		// wall panels: tall panels, a darker band at the foot
		col = paint * (0.9 + 0.12 * h12(floor(uv / vec2(8.0, 5.0))));
		col *= 1.0 - 0.35 * seams(uv, vec2(8.0, 5.0), 0.05);
		col *= mix(0.7, 1.0, smoothstep(1.0, 3.0, uv.y));
	} else if (kind < 2.5) {
		col = paint * (1.0 - 0.4 * seams(uv, vec2(10.0), 0.08));
	} else if (kind < 3.5) {
		col = paint;
	} else if (kind < 4.5) {
		col = paint * 2.2;
		glow = 1.0;
	} else if (kind < 5.5) {
		// hazard stripes, yellow and black
		float s = fract((uv.x + uv.y) / 1.6);
		float aa = fwidth((uv.x + uv.y) / 1.6) * 1.5;
		float k = smoothstep(0.5 - aa, 0.5 + aa, s) * (1.0 - smoothstep(1.0 - aa, 1.0, s));
		col = mix(vec3(0.05), paint, mix(k, 0.5, smoothstep(0.2, 0.6, aa)));
	} else if (kind < 6.5) {
		// lit windows in a row: frames every few units, the odd one dark
		float cell = floor(uv.x / 2.2);
		float f = abs(fract(uv.x / 2.2) - 0.5) * 2.2;
		float frame = 1.0 - smoothstep(0.55, 0.55 + fwidth(uv.x) * 1.5, f);
		frame = mix(frame, 0.5, smoothstep(0.2, 0.6, fwidth(uv.x)));
		float on = step(0.22, h12(vec2(cell, floor(depth * 0.01) + 3.0)));
		col = paint * (0.12 + 0.75 * on) * frame + vec3(0.012) * (1.0 - frame);
		glow = 1.0;
	} else if (kind < 7.5) {
		col = paint;
	} else {
		col = paint * 2.0;
		glow = 1.0;
	}
	if (glow < 0.5) {
		col *= light;
	}
	// the air in the hall: far things fade a little towards the lamps' warm (or cool) light
	float haze = 1.0 - exp(-max(depth, 0.0) / 260.0);
	col = mix(col, vec3(0.05, 0.055, 0.065) * (0.7 + 0.6 * pool), haze * 0.55 * (1.0 - glow * 0.7));
	ALBEDO = col * mix(0.12, 1.0, lights);
}
