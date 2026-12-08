extends "res://scripts/flagship_build.gd"
## prom_build.gd - ESV PROMETHEUS (PX-01), the 35 km battle carrier and mothership built in the Forge at Othrys
## (design sheet 04). She is built about 990 units long and shown seven times bigger (her node is scaled by 7).
## The sheet measures her in km from the stern: K units to the km, and ship z = (km - 17.25) * K.
##
##   * the hull: a long armoured box, ivory above the upper knuckle and gunmetal below, with an ember stripe (the
##     strip lights) along each side; the engine section at the stern stands taller, with seven engines and three
##     radiator vanes a side that glow ember along their edges
##   * the spine: a raised ridge from the engine section to the bow that carries PYRPHOROS, her spinal laser. The coils
##     along its top and the capacitor banks on her sides light up while it charges; three focusing collars ring the
##     prow, and the emitter is in the bow
##   * the Acropolis: her command tower, three tiers, on the spine amidships; behind it two banks of 40 missile hatches
##   * two flight-deck sponsons, one a side, each with two openings in its front face: launch above, recovery below
##     (real rooms behind the field: bay_build.gd); gallery windows along their outer faces; broadside casemates
##     under them
##   * the clamp rail under her keel, with twelve saddles for the Titan destroyers (the Titans are separate meshes)
## Numbers are in sketch space (+y DOWN), like warship_build.gd.

const K := 28.57

# z, deck half-width, deck y, beam, upper knuckle y, lower knuckle y, keel half-width, keel y, (no trench)
const P_HULL := [
	[-495.7, 37.1, -44.3, 45.7, -17.1, 25.7, 31.4, 42.9, 0.0, 0.0],
	[-478.5, 51.4, -50.0, 60.0, -17.1, 28.6, 42.9, 48.0, 0.0, 0.0],
	[-372.8, 51.4, -50.0, 60.0, -17.1, 28.6, 42.9, 46.3, 0.0, 0.0],
	[-352.8, 54.3, -42.9, 65.7, -14.3, 22.9, 45.7, 37.1, 0.0, 0.0],
	[-264.3, 65.7, -41.4, 70.0, -14.3, 22.9, 51.4, 35.7, 0.0, 0.0],
	[278.6, 65.7, -41.4, 70.0, -14.3, 22.9, 51.4, 35.7, 0.0, 0.0],
	[378.6, 40.0, -28.6, 44.3, -10.0, 14.3, 31.4, 23.4, 0.0, 0.0],
	[461.4, 21.4, -17.1, 24.3, -5.7, 8.6, 17.1, 16.6, 0.0, 0.0],
	[495.7, 12.9, -13.7, 15.7, -4.3, 5.7, 10.0, 11.4, 0.0, 0.0],
]
# x, y (sketch), throat radius, exit radius, length: three down the middle, two a side
const P_ENGINES := [[0.0, -27.1, 11.0, 13.0, 23.0], [0.0, 0.0, 12.4, 14.4, 25.0], [0.0, 27.1, 11.0, 13.0, 23.0],
	[-33.0, -14.3, 9.0, 11.2, 20.0], [33.0, -14.3, 9.0, 11.2, 20.0], [-33.0, 14.3, 9.0, 11.2, 20.0], [33.0, 14.3, 9.0, 11.2, 20.0]]
# the spine ridge: z, half-width at its foot, the y of its top (sketch)
const SPINE := [[-320.0, 34.3, -42.4], [-304.3, 34.3, -49.7], [278.6, 34.3, -51.4], [392.9, 18.6, -34.3],
	[467.1, 11.4, -21.1], [492.9, 8.6, -14.3]]
const SPONSON_Z := Vector2(-264.3, 150.0)       # the flight-deck sponsons: from the back to the front face
const SPONSON_X := Vector2(66.0, 100.0)         # inner (in the hull's side) and outer
const SPONSON_Y := Vector2(-24.3, 12.9)         # top and bottom (sketch)
const MOUTHS := [[-20.0, -9.1], [-2.3, 8.6]]   # the openings in its front face: launch above, recovery below (y)
const MOUTH_X := Vector2(75.7, 95.7)
const COLLARS := [364.3, 410.0, 450.0]
const ACROPOLIS_Z := Vector2(-155.7, 38.6)
const BANK_Z := Vector2(52.0, 262.0)            # the missile banks on the spine
const TITAN_Z := [-251.1, -154.0, -56.9, 40.2, 137.3, 234.4]
const TITAN_X := 30.0
const TITAN_Y := 50.0                           # sketch y of a clamped Titan's middle
const RAIL_Y := Vector2(35.7, 40.6)
const IVORY := Color(0.93, 0.9, 0.82)
const GUNMETAL := Color(0.5, 0.53, 0.58)

var stage := 9                                  # how far she is built (the yard builds stages 1..8 from her parts)


func _init(warship) -> void:
	super(warship)
	hull_t = P_HULL
	engines_t = P_ENGINES
	hangar_z = []
	window_z = [[-470.0, -385.0], [175.0, 330.0]]
	window_s = Vector2(0.06, 0.24)
	domes_t = []
	greeble_n = 420
	greeble_z = Vector2(-470, 470)
	greeble_side = Vector2(-470, 470)
	plate_row = 20.0
	plate_len = Vector2(110, 240)
	plate_gap = 0.3
	plate_var = 0.05
	plate_odd = 0.03
	strip_z = Vector2(-352, 378)
	strip_y = [-15.4, 21.8]
	ext_gun = false
	muzzle_r = 7.0
	muzzle_cy = -1.1
	bore_len = 70.0
	has_macs = false
	carrier_decks = false
	three_tier = false
	for s in [-1, 1]:                           # small parts keep off the sponsons, the ridge and the tower
		no_parts(s * 60.0, s * 104.0, -28.0, 16.0, SPONSON_Z.x - 4.0, SPONSON_Z.y + 6.0)
	no_parts(-40, 40, -60, -38, -330, 500)
	no_parts(-90, 90, -40, 60, -500, -360)


## the spine's top (sketch y) and half-width at z
func spine_at(z: float) -> Vector2:
	if z <= SPINE[0][0]:
		return Vector2(SPINE[0][1], SPINE[0][2])
	for i in SPINE.size() - 1:
		if z <= SPINE[i + 1][0]:
			var t: float = (z - SPINE[i][0]) / (SPINE[i + 1][0] - SPINE[i][0])
			return Vector2(lerpf(SPINE[i][1], SPINE[i + 1][1], t), lerpf(SPINE[i][2], SPINE[i + 1][2], t))
	return Vector2(SPINE[SPINE.size() - 1][1], SPINE[SPINE.size() - 1][2])


## her hull as far as she is built (the Forge's stages): 5 the tower goes up, 6 the prow, its collars and the
## emitter, 8 the radiators (stage 9 is all of her)
func build_stage(kit: MeshKit, n: int) -> void:
	stage = n
	build_static(kit)


func build_static(kit: MeshKit) -> void:
	_stations()
	hull_skin(kit)
	if stage >= 5:
		command_tower(kit)
	engines(kit)
	weapon_mounts(kit)
	window_bands(kit)
	light_lines(kit)
	turret_mounts(kit)
	greebles(kit)
	casemates(kit)
	if stage < 6:
		spine(kit)
		sponsons(kit)
		keel_rail(kit)
		return
	bow_muzzle(kit)
	kit.use("bayin")                              # PYRPHOROS' emitter always glows a little, deep in the bore
	kit.kind = BayBuild.LAMP
	kit.tint = Color(0.45, 0.7, 1.0)
	kit.push()
	kit.translate(0, muzzle_y(), bow_z() - bore_len + 6.0)
	kit.disc(muzzle_r * 0.8, 0.0, 24, 1)
	kit.pop()
	kit.kind = 0.0
	spine(kit)
	sponsons(kit)
	if stage >= 8:
		radiators(kit)
	collars(kit)
	keel_rail(kit)


## her plates: ivory above the upper knuckle, gunmetal below (the shader paints each in its own shade of these)
func _plate_piece(kit: MeshKit, a: int, b: int, s0: float, s1: float, z0: float, z1: float, j: int, g: float,
		ua: float, ub: float, v0: float) -> void:
	var c := IVORY if a in [0, 1, 7, 8] else GUNMETAL
	var t := kit.tint
	kit.tint = Color(t.r * c.r, t.g * c.g, t.b * c.b)
	super._plate_piece(kit, a, b, s0, s1, z0, z1, j, g, ua, ub, v0)
	kit.tint = t


## the light lines are her ember stripe along both sides (on the sponsons' outer faces where they stand out), and a
## second line low on the side; no coil trench (the laser is in the spine)
func light_lines(kit: MeshKit) -> void:
	kit.use("strip")
	kit.auto_seed = false
	for s in [-1.0, 1.0]:
		for y in [-12.3, 21.0]:
			kit.kind = 1.0 if y < 0 else -1.0
			var z := strip_z.x
			while z < strip_z.y - 0.01:
				var z2 := minf(z + 30.0, strip_z.y)
				var on_sp: bool = z >= SPONSON_Z.x - 0.01 and z2 <= SPONSON_Z.y + 0.01 and y > SPONSON_Y.x and y < SPONSON_Y.y
				if z < SPONSON_Z.x and z2 > SPONSON_Z.x:
					z2 = SPONSON_Z.x
				if z < SPONSON_Z.y and z2 > SPONSON_Z.y:
					z2 = SPONSON_Z.y
				var xa: float = s * ((SPONSON_X.y if on_sp else hp(3, z)) + 0.4)
				var xb: float = s * ((SPONSON_X.y if on_sp else hp(3, z2)) + 0.4)
				kit.quad(Vector3(xa, y - 0.6, z), Vector3(xb, y - 0.6, z2), Vector3(xb, y + 0.6, z2), Vector3(xa, y + 0.6, z),
					Vector3(s, 0, 0), Vector2(z, 0), Vector2(z2, 0), Vector2(z2, 1), Vector2(z, 1))
				z = z2
	kit.auto_seed = true
	kit.kind = 0.0


# ---------------------------------------------------------------- the spine and the laser's coils
func spine(kit: MeshKit) -> void:
	kit.use("hull")
	var zs: Array = []
	var z: float = SPINE[0][0]
	while z < SPINE[SPINE.size() - 1][0]:
		zs.append(z)
		z += 24.0
	zs.append(SPINE[SPINE.size() - 1][0])
	for i in zs.size() - 1:
		var za: float = zs[i]
		var zb: float = zs[i + 1]
		var sa := spine_at(za)
		var sb := spine_at(zb)
		var da := hp(2, za) + 1.5
		var db := hp(2, zb) + 1.5
		var ta := sa.x * 0.8
		var tb := sb.x * 0.8
		# the top, cut into two rows of plates, and the two sloping sides
		for r in 2:
			var x0 := -1.0 + r
			kit.plated(Vector3(x0 * ta, sa.y, za), Vector3(0, sb.y - sa.y, zb - za), Vector3(ta, 0, 0) * (1.0 if r == 0 else 1.0),
				Vector3(0, -1, 0), Vector2(70, 14), 0.25, IVORY * 0.97, 0.05)
		for s in [-1.0, 1.0]:
			var p0 := Vector3(s * ta, sa.y, za)
			var p1 := Vector3(s * sa.x, da, za)
			var n := Vector3(s * (da - sa.y), -(sa.x - ta), 0).normalized()
			kit.plated(p0, Vector3(s * (tb - ta), sb.y - sa.y, zb - za), p1 - p0, n, Vector2(70, 8), 0.25, IVORY * 0.9, 0.05)
	# the end of the ridge over the engine section
	var s0 := spine_at(SPINE[0][0])
	kit.kind = 2.0
	kit.paint(200, 196, 184)
	var z0: float = SPINE[0][0]
	var d0 := hp(2, z0) + 1.5
	kit.quad(Vector3(-s0.x * 0.8, s0.y, z0), Vector3(s0.x * 0.8, s0.y, z0), Vector3(s0.x, d0, z0), Vector3(-s0.x, d0, z0),
		Vector3(0, 0, -1), Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1))
	kit.kind = 0.0
	# the coils: short lit bars along the top, lighting up from the back to the bow while she charges
	kit.use("gunring")
	kit.auto_seed = false
	var n := 46
	for k in n:
		var zc := lerpf(-290.0, 470.0, float(k) / (n - 1))
		if zc > ACROPOLIS_Z.x - 8.0 and zc < BANK_Z.y + 6.0:
			continue
		var sp := spine_at(zc)
		kit.seed = 0.9 * k / n
		kit.paint(150, 160, 175)
		var w := sp.x * 0.55
		kit.quad(Vector3(-w, sp.y - 0.4, zc - 3.0), Vector3(w, sp.y - 0.4, zc - 3.0), Vector3(w, sp.y - 0.4, zc + 3.0),
			Vector3(-w, sp.y - 0.4, zc + 3.0), Vector3(0, -1, 0), Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1))
	# the capacitor banks: five lit panels on each side, ahead of the sponsons
	for s in [-1.0, 1.0]:
		for k in 5:
			var za := 181.4 + k * 27.1
			kit.seed = 0.3 + k * 0.1
			kit.paint(120, 130, 145)
			var x: float = s * (hp(3, za) + 0.5)
			kit.quad(Vector3(x, -4.9, za), Vector3(x, -4.9, za + 17.7), Vector3(x, 4.9, za + 17.7), Vector3(x, 4.9, za),
				Vector3(s, 0, 0), Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1))
	kit.auto_seed = true
	# the missile banks: two rows of forty hatches along the top of the spine
	kit.use("hull")
	kit.kind = 4.0
	kit.paint(150, 150, 150)
	for s in [-1.0, 1.0]:
		for k in 40:
			var zc := lerpf(BANK_Z.x, BANK_Z.y, (k + 0.5) / 40.0)
			var sp := spine_at(zc)
			var x: float = s * sp.x * 0.42
			kit.seed = G.hf(k * 1.3 + s)
			kit.quad(Vector3(x - 4.2, sp.y - 0.3, zc - 2.2), Vector3(x + 4.2, sp.y - 0.3, zc - 2.2), Vector3(x + 4.2, sp.y - 0.3, zc + 2.2),
				Vector3(x - 4.2, sp.y - 0.3, zc - 2.2 + 4.4), Vector3(0, -1, 0), Vector2(0, 0), Vector2(8.4, 0), Vector2(8.4, 4.4), Vector2(0, 4.4))
	kit.kind = 0.0


# ---------------------------------------------------------------- the Acropolis: her command tower, three tiers
func command_tower(kit: MeshKit) -> void:
	var zb := ACROPOLIS_Z
	var y0 := spine_at(-60.0).y + 0.5
	var tiers := [[28.6, zb.x, zb.y, y0, 27.0, zb.x + 14.0, zb.y - 14.0, -70.0],
		[22.9, -124.0, 13.0, -70.0, 21.4, -117.0, -5.0, -84.3],
		[15.7, -107.0, -24.0, -84.3, 14.3, -100.0, -30.0, -98.6]]
	kit.use("hull")
	kit.kind = 2.0
	for i in tiers.size():
		var t: Array = tiers[i]
		kit.paint(232 - i * 8, 226 - i * 8, 210 - i * 8)
		kit.frustum(t[0], t[1], t[2], t[3], t[4], t[5], t[6], t[7], 512)
	kit.use("window")
	kit.tint = Color(1, 1, 1)
	for i in tiers.size():
		var t: Array = tiers[i]
		_frustum_band(kit, t[0], t[1], t[2], t[3], t[4], t[5], t[6], t[7], 0.45, 0.7)
	kit.use("hull")
	kit.kind = 3.0
	kit.paint(190, 196, 206)
	kit.push()                                    # the mast
	kit.translate(0, -98.6, -64.0)
	kit.rotate_x(PI / 2)
	kit.cyl(2.2, 0.8, 22, 8, 20)
	kit.pop()
	kit.push()                                    # and a dish leaning back
	kit.translate(8, -99.5, -88.0)
	kit.rotate_x(-PI / 2 + 0.5)
	kit.cyl(2.5, 9, 5, 16, 24)
	kit.pop()
	kit.kind = 0.0


# ---------------------------------------------------------------- the flight-deck sponsons
func sponsons(kit: MeshKit) -> void:
	var zb := SPONSON_Z
	var xi := SPONSON_X.x
	var xo := SPONSON_X.y
	var yt := SPONSON_Y.x
	var yb := SPONSON_Y.y
	var zr := zb.x
	var tone := Color(0.78, 0.8, 0.84)
	var zf := zb.y
	for s in [-1.0, 1.0]:
		kit.use("hull")
		var X := func(x: float) -> float: return s * x
		# the top, the bottom, the outer face and the back
		kit.plated(Vector3(X.call(xi), yt, zr), Vector3(X.call(xo - xi), 0, 0), Vector3(0, 0, zf - zr), Vector3(0, -1, 0),
			Vector2(60, 12), 0.3, tone)
		kit.plated(Vector3(X.call(xi), yb, zr), Vector3(X.call(xo - xi), 0, 0), Vector3(0, 0, zf - zr), Vector3(0, 1, 0),
			Vector2(60, 12), 0.3, tone * 0.7)
		kit.plated(Vector3(X.call(xo), yt, zr), Vector3(0, 0, zf - zr), Vector3(0, yb - yt, 0), Vector3(s, 0, 0),
			Vector2(60, 9), 0.3, tone * 0.92)
		kit.plated(Vector3(X.call(xi), yt, zr), Vector3(X.call(xo - xi), 0, 0), Vector3(0, yb - yt, 0), Vector3(0, 0, -1),
			Vector2(16, 9), 0.3, tone * 0.85)
		# the front face round the two openings: bands above, between and below them, and beside them
		var n := Vector3(0, 0, 1)
		var ys := [yt, MOUTHS[0][0], MOUTHS[0][1], MOUTHS[1][0], MOUTHS[1][1], yb]
		for r in 3:
			kit.plated(Vector3(X.call(xi), ys[r * 2], zf), Vector3(X.call(xo - xi), 0, 0), Vector3(0, ys[r * 2 + 1] - ys[r * 2], 0), n,
				Vector2(16, 6), 0.25, tone * 0.9)
		for r in 2:
			var ya: float = MOUTHS[r][0]
			var yb2: float = MOUTHS[r][1]
			kit.plated(Vector3(X.call(xi), ya, zf), Vector3(X.call(MOUTH_X.x - xi), 0, 0), Vector3(0, yb2 - ya, 0), n, Vector2(9, 6), 0.25, tone * 0.9)
			kit.plated(Vector3(X.call(MOUTH_X.y), ya, zf), Vector3(X.call(xo - MOUTH_X.y), 0, 0), Vector3(0, yb2 - ya, 0), n, Vector2(9, 6), 0.25, tone * 0.9)
		# the two openings: launch above, recovery below; real rooms behind them
		var w := MOUTH_X.y - MOUTH_X.x
		for r in 2:
			var ya: float = MOUTHS[r][0]
			var yb2: float = MOUTHS[r][1]
			var c := Vector3(s * (MOUTH_X.x + MOUTH_X.y) * 0.5, (ya + yb2) * 0.5, zf)
			var spec := {"style": "tube", "depth": 260.0} if r == 0 else {"style": "recovery", "depth": 200.0, "rim": 1.2,
				"craft": 0.6, "hall": Vector2(w + 5.0, yb2 - ya + 4.0)}
			BayBuild.opening(kit, holes, c, Vector3(s, 0, 0), Vector3(0, 0, -1), w, yb2 - ya, spec)
		# the galleries: two rows of windows along the outer face
		kit.use("window")
		kit.tint = Color(1, 1, 1)
		kit.auto_seed = false
		for g in [[-18.6, -14.6], [-3.0, 1.0]]:
			var x: float = s * (xo + 0.35)
			var za := zr + 10.0
			var zz := zf - 12.0
			kit.seed = G.hf(g[0] + s)
			kit.quad(Vector3(x, g[1], za), Vector3(x, g[1], zz), Vector3(x, g[0], zz), Vector3(x, g[0], za), Vector3(s, 0, 0),
				Vector2(0, g[1] - g[0]), Vector2(zz - za, g[1] - g[0]), Vector2(zz - za, 0), Vector2(0, 0))
		kit.auto_seed = true
		# the deck markings: a lit line down each sponson's top
		kit.use("strip")
		kit.auto_seed = false
		kit.kind = 1.0
		var xm: float = s * (xi + xo) * 0.5
		var z := zr + 6.0
		while z < zf - 6.0:
			var z2 := minf(z + 30.0, zf - 6.0)
			kit.quad(Vector3(xm - 0.6, yt - 0.3, z), Vector3(xm + 0.6, yt - 0.3, z), Vector3(xm + 0.6, yt - 0.3, z2), Vector3(xm - 0.6, yt - 0.3, z2),
				Vector3(0, -1, 0), Vector2(z, 0), Vector2(z, 1), Vector2(z2, 1), Vector2(z2, 0))
			z = z2
		kit.auto_seed = true
		kit.kind = 0.0
	kit.use("hull")


# ---------------------------------------------------------------- radiator vanes on the engine section
func radiators(kit: MeshKit) -> void:
	for s in [-1.0, 1.0]:
		for k in 3:
			var y := -17.1 + k * 17.1
			var droop := 2.5
			var a := Vector3(s * 59.0, y, -464.3)
			var b := Vector3(s * 131.0, y + droop, -441.4)
			var c := Vector3(s * 131.0, y + droop, -378.6)
			var d := Vector3(s * 59.0, y, -367.1)
			kit.use("hull")
			kit.kind = 2.0
			kit.paint(86, 62, 66)
			for side in [-1.0, 1.0]:
				var o := Vector3(0, side * 1.1, 0)
				kit.quad(a + o, b + o, c + o, d + o, Vector3(0, side, 0), Vector2(a.z, a.x), Vector2(b.z, b.x), Vector2(c.z, c.x), Vector2(d.z, d.x))
			for e in [[a, b], [c, d]]:                 # the slanted edges
				var p: Vector3 = e[0]
				var q: Vector3 = e[1]
				var nn := (q - p).cross(Vector3(0, 1, 0)).normalized()
				kit.quad(p + Vector3(0, -1.1, 0), q + Vector3(0, -1.1, 0), q + Vector3(0, 1.1, 0), p + Vector3(0, 1.1, 0), nn,
					Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1))
			kit.use("bayin")                            # the outer edge glows with the heat it sheds
			kit.kind = BayBuild.LAMP
			kit.tint = Color(1.0, 0.42, 0.12)
			kit.quad(b + Vector3(s * 0.2, -1.2, 0), c + Vector3(s * 0.2, -1.2, 0), c + Vector3(s * 0.2, 1.2, 0), b + Vector3(s * 0.2, 1.2, 0),
				Vector3(s, 0, 0), Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1))
			# and ribs across each vane
			kit.use("hull")
			kit.kind = 2.0
			kit.paint(110, 84, 86)
			for r in 5:
				var t := (r + 0.5) / 5.0
				var p := a.lerp(d, t)
				var q := b.lerp(c, t)
				kit.push()
				kit.translate((p.x + q.x) * 0.5, (p.y + q.y) * 0.5 - 1.6, (p.z + q.z) * 0.5)
				kit.rotate_y(atan2(q.x - p.x, q.z - p.z))
				kit.box(1.2, 1.0, p.distance_to(q), 24)
				kit.pop()
	kit.kind = 0.0
	kit.tint = Color(1, 1, 1)


# ---------------------------------------------------------------- the focusing collars round the prow
func collars(kit: MeshKit) -> void:
	for ci in COLLARS.size():
		var z: float = COLLARS[ci]
		var o := 5.0 - ci * 0.8
		var dw := hp(1, z)
		var yt := hp(2, z)
		var w := hp(3, z)
		var y1 := hp(4, z)
		var y2 := hp(5, z)
		var kw := hp(6, z)
		var yk := hp(7, z)
		var sp := spine_at(z)
		var rw := sp.x + o
		var ry := sp.y - o
		var poly := [Vector2(-rw, ry), Vector2(rw, ry), Vector2(dw + o, yt - o), Vector2(w + o, y1), Vector2(w + o, y2),
			Vector2(kw + o, yk + o), Vector2(-kw - o, yk + o), Vector2(-w - o, y2), Vector2(-w - o, y1), Vector2(-dw - o, yt - o)]
		var hz := 5.0
		kit.use("hull")
		kit.kind = 2.0
		kit.paint(196, 204, 214)
		for i in poly.size():
			var p: Vector2 = poly[i]
			var q: Vector2 = poly[(i + 1) % poly.size()]
			var e := q - p
			var n := Vector3(e.y, -e.x, 0).normalized()
			if n.dot(Vector3(p.x + q.x, p.y + q.y, 0)) < 0.0:
				n = -n
			kit.quad(Vector3(p.x, p.y, z - hz), Vector3(q.x, q.y, z - hz), Vector3(q.x, q.y, z + hz), Vector3(p.x, p.y, z + hz), n,
				Vector2(0, 0), Vector2(e.length(), 0), Vector2(e.length(), hz * 2), Vector2(0, hz * 2))
		for f in [-1.0, 1.0]:                          # the front and back faces
			var c := Vector2(0, (ry + yk) * 0.5)
			for i in poly.size():
				var p: Vector2 = poly[i]
				var q: Vector2 = poly[(i + 1) % poly.size()]
				kit.tri(Vector3(c.x, c.y, z + f * hz), Vector3(p.x, p.y, z + f * hz), Vector3(q.x, q.y, z + f * hz),
					Vector3(0, 0, f), Vector3(0, 0, f), Vector3(0, 0, f), c, p, q)
		# a lit seam round the collar's front face: it lights with the laser's charge
		kit.use("gunring")
		kit.auto_seed = false
		kit.seed = 0.92 + ci * 0.025
		kit.paint(160, 170, 185)
		for i in poly.size():
			var p: Vector2 = poly[i]
			var q: Vector2 = poly[(i + 1) % poly.size()]
			var pi_: Vector2 = p * 0.93 + Vector2(0, (ry + yk) * 0.5) * 0.07
			var qi: Vector2 = q * 0.93 + Vector2(0, (ry + yk) * 0.5) * 0.07
			kit.quad(Vector3(p.x, p.y, z + hz + 0.3), Vector3(q.x, q.y, z + hz + 0.3), Vector3(qi.x, qi.y, z + hz + 0.3),
				Vector3(pi_.x, pi_.y, z + hz + 0.3), Vector3(0, 0, 1), Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1))
		kit.auto_seed = true
	kit.use("hull")
	kit.kind = 0.0


# ---------------------------------------------------------------- the clamp rail and the Titans' saddles
func keel_rail(kit: MeshKit) -> void:
	kit.use("hull")
	kit.plated_box(Vector3(0, (RAIL_Y.x + RAIL_Y.y) * 0.5, -18.5), 92.0, RAIL_Y.y - RAIL_Y.x, 594.0, Vector2(50, 10),
		Color(0.36, 0.38, 0.42), MeshKit.FC_ALL - MeshKit.FC_TOP)
	kit.kind = 2.0
	for s in [-1.0, 1.0]:
		for z in TITAN_Z:
			kit.paint(205, 165, 60)
			for u in [-14.0, 0.0, 14.0]:                # three clamp arms down to each Titan's back
				kit.push()
				kit.translate(s * TITAN_X, (RAIL_Y.y + TITAN_Y - 6.3) * 0.5, z + u)
				kit.box(3.0, TITAN_Y - 6.3 - RAIL_Y.y + 0.6, 2.4, 12)
				kit.pop()
			kit.paint(120, 124, 132)
			kit.push()                                  # the saddle the clamps hang from
			kit.translate(s * TITAN_X, RAIL_Y.y + 1.0, z)
			kit.box(16.0, 2.0, 40.0, 24)
			kit.pop()
	kit.kind = 0.0


## Where the twelve Titans hang (ship space, Godot axes: y up): [position, side]
func titan_slots() -> Array:
	var out: Array = []
	for i in TITAN_Z.size():
		for s in [-1.0, 1.0]:
			out.append([Vector3(s * TITAN_X, -TITAN_Y, TITAN_Z[i]), s])
	return out


func prow(_kit: MeshKit) -> void:
	pass


func spine_coils(_kit: MeshKit) -> void:
	pass


func flight_decks(_kit: MeshKit) -> void:
	pass
