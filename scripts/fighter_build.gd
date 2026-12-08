extends RefCounted
## fighter_build.gd - the meshes of our two strike craft, built at their real size (in metres, then scaled down to
## units: 1 unit = 5 m), in the fleet's own look: angular hulls in long gunmetal panels, blue-tinted glass.
##   kestrel()  the F-41 KESTREL interceptor: 15 m, an armoured core and cockpit pod with two engine pods on a
##              cross-beam, rotary cannons in the pods' noses, thruster clusters, four Viper missiles
##   anvil()    the A-17 ANVIL fighter-bomber: 23 m, a heavy armoured gunship: box hull, shield emitters on the
##              flanks, four engines in a block, a belly torpedo bay, Shrike launchers, thruster blocks
##   cockpit()  the Kestrel's cockpit seen from the pilot's seat: canopy frame, instrument panel with three screens,
##              side consoles, the head-up display glass
## Numbers are in sketch space like everything else (x sideways, +y DOWN, +z forward). Surface names: "hull",
## "glass", "gun", "engine", "ord" (ordnance), "screen" (cockpit displays; UV2.y = which display), "strip".

const MeshKit = preload("res://scripts/mesh_kit.gd")
const A = preload("res://scripts/alien_build.gd")      # the loft / slab helpers

const M := 0.2                                         # metres -> units

# ---------------------------------------------------------------- markings (assets/decals.png, see tools/make_decals.py)
const ATLAS := 2048.0
const CELLS := {
	"roundel": Rect2(0, 0, 512, 512), "talons": Rect2(512, 0, 512, 512), "hammer": Rect2(1024, 0, 512, 512),
	"lancers": Rect2(1536, 0, 512, 512), "DB": Rect2(1280, 512, 256, 256), "MR": Rect2(1536, 512, 256, 256),
	"rescue": Rect2(1792, 512, 256, 256), "band_amber": Rect2(0, 768, 512, 128), "band_red": Rect2(512, 768, 512, 128),
	"band_teal": Rect2(1024, 768, 512, 128), "hazard": Rect2(1536, 768, 512, 128), "nostep": Rect2(0, 896, 512, 128),
	"danger": Rect2(512, 896, 512, 128), "pilot_k": Rect2(1024, 896, 512, 128), "pilot_a": Rect2(1536, 896, 512, 128),
	"warn": Rect2(0, 1024, 256, 256)}
const WING_BAND := {"talons": "band_amber", "hammer": "band_red", "lancers": "band_teal"}


static func _glass(kit: MeshKit, secs: Array) -> void:
	kit.use("glass")
	kit.kind = 0.0
	A.loft(kit, secs)
	kit.use("hull")


static func _engine_glow(kit: MeshKit, x: float, y: float, z: float, r: float) -> void:
	kit.use("hull")
	kit.paint(150, 156, 168)
	kit.push()
	kit.translate(x, y, z)
	kit.cyl(r * 1.25, r * 1.15, 1.0, 12, 4.0, false)
	kit.use("engine")
	kit.tint = Color(1, 1, 1)
	kit.cyl_in(r, r * 0.9, 0.9, 12)
	kit.pop()
	kit.use("hull")


static func _missile(kit: MeshKit, x: float, y: float, z: float, r: float, l: float) -> void:
	kit.use("ord")
	kit.paint(220, 222, 226)
	kit.push()
	kit.translate(x, y, z)
	kit.cyl(r, r, l, 8, 4.0)
	kit.push()
	kit.translate(0, 0, l)
	kit.cyl(r, r * 0.15, r * 2.6, 8, 4.0, false)
	kit.pop()
	for k in 4:                                        # small tail fins
		var a := TAU * k / 4.0 + PI / 4.0
		kit.push()
		kit.translate(cos(a) * r * 1.3, sin(a) * r * 1.3, l * 0.08)
		kit.box(r * 0.25 + absf(cos(a)) * r * 0.8, r * 0.25 + absf(sin(a)) * r * 0.8, l * 0.14, 4.0)
		kit.pop()
	kit.pop()
	kit.use("hull")


## the F-41 KESTREL interceptor: a spacecraft, not a jet - an armoured core with a cockpit pod, a straight
## cross-beam out to two engine pods, a rotary cannon in the nose of each pod, thruster clusters on the pods' corners,
## four Viper missiles under the beam
static func kestrel(kit: MeshKit, num: String = "112", wing: String = "talons", code: String = "DB") -> void:
	kit.push()
	kit.scale3(M, M, M)
	kit.use("hull")
	kit.kind = 0.0
	kit.paint(190, 196, 206)
	A.loft(kit, [[-6.6, A.hexs(0.85, 1.3, 0.55, 0.5)], [-5.8, A.hexs(1.2, 1.65, 0.8, 0.7)], [2.2, A.hexs(1.2, 1.65, 0.8, 0.7)],
		[4.8, A.hexs(0.95, 1.3, 0.55, 0.5, 0.1)], [6.6, A.hexs(0.5, 0.75, 0.25, 0.25, 0.15)]])
	_glass(kit, [[1.6, PackedVector2Array([Vector2(-0.62, -0.83), Vector2(0.62, -0.83), Vector2(0.36, -1.38), Vector2(-0.36, -1.38)])],
		[3.6, PackedVector2Array([Vector2(-0.6, -0.8), Vector2(0.6, -0.8), Vector2(0.34, -1.33), Vector2(-0.34, -1.33)])],
		[5.0, PackedVector2Array([Vector2(-0.45, -0.62), Vector2(0.45, -0.62), Vector2(0.2, -0.85), Vector2(-0.2, -0.85)])]])
	kit.paint(170, 176, 188)
	A.block(kit, 0, 0.15, -2.2, 8.0, 0.45, 2.2, 0.0)                 # the cross-beam
	A.block(kit, 0, -0.12, -2.2, 6.2, 0.14, 1.5, 3.0)
	A.block(kit, 0, -0.95, -3.4, 0.55, 0.28, 1.6, 3.0)               # sensor block on the spine
	for s in [-1.0, 1.0]:
		var o := Vector2(s * 4.3, 0.15)
		kit.paint(182, 188, 200)
		A.loft(kit, [[-7.0, A.hexs(0.62, 0.85, 0.4, 0.4), o], [-6.2, A.hexs(0.8, 1.05, 0.52, 0.52), o],
			[1.6, A.hexs(0.75, 1.0, 0.48, 0.48), o], [3.0, A.hexs(0.42, 0.6, 0.24, 0.24), o]])
		_engine_glow(kit, s * 4.3, 0.15, -7.6, 0.46)
		A.block(kit, s * 4.3, -0.4, -2.4, 0.9, 0.12, 5.2, 3.0)         # armour plate on the pod
		A.block(kit, s * 1.22, 0.0, -1.6, 0.12, 0.95, 5.6, 3.0)        # side armour on the core
		for zz in [-5.7, 1.0]:                                          # thruster clusters on the pods' outer corners
			A.block(kit, s * 5.12, 0.15, zz, 0.32, 0.55, 0.55, 3.0)
			kit.use("gun")
			kit.paint(255, 255, 255)
			for k in [-1.0, 1.0]:
				kit.push()
				kit.translate(s * 5.3, 0.15 + k * 0.14, zz)
				kit.rotate_y(s * PI * 0.5)
				kit.cyl(0.07, 0.1, 0.18, 6, 4.0)
				kit.pop()
			kit.use("hull")
		kit.use("gun")                                                  # a rotary cannon in the nose of each pod
		kit.paint(255, 255, 255)
		for b in 3:
			var a := TAU * b / 3.0
			kit.push()
			kit.translate(s * 4.3 + cos(a) * 0.09, 0.15 + sin(a) * 0.09, 2.9)
			kit.cyl(0.045, 0.045, 1.5, 6, 4.0, false)
			kit.pop()
		kit.use("hull")
		_missile(kit, s * 1.9, 0.62, -3.0, 0.11, 2.0)
		_missile(kit, s * 2.9, 0.62, -3.0, 0.11, 2.0)
	_engine_glow(kit, 0, 0.0, -7.1, 0.55)
	_kestrel_decals(kit, num, wing, code)
	kit.pop()


## the A-17 ANVIL fighter-bomber: a heavy armoured gunship - a box hull with a cockpit set into its brow, shield
## emitters along both flanks, four engines in a block, a torpedo bay in the belly, Shrike launchers on the lower
## flanks, thruster blocks on its corners and twin guns under the nose
static func anvil(kit: MeshKit, num: String = "207", wing: String = "hammer", code: String = "DB") -> void:
	kit.push()
	kit.scale3(M, M, M)
	kit.use("hull")
	kit.kind = 0.0
	kit.paint(186, 192, 202)
	A.loft(kit, [[-11.0, A.hexs(2.5, 2.4, 1.9, 1.8)], [-10.0, A.hexs(2.9, 2.8, 2.2, 2.1)], [6.5, A.hexs(2.9, 2.8, 2.2, 2.1)],
		[9.5, A.hexs(2.3, 2.3, 1.5, 1.4, 0.15)], [11.5, A.hexs(1.4, 1.5, 0.7, 0.7, 0.2)]])
	_glass(kit, [[4.5, PackedVector2Array([Vector2(-0.75, -1.38), Vector2(0.75, -1.38), Vector2(0.45, -2.02), Vector2(-0.45, -2.02)])],
		[7.6, PackedVector2Array([Vector2(-0.72, -1.36), Vector2(0.72, -1.36), Vector2(0.43, -1.98), Vector2(-0.43, -1.98)])],
		[9.4, PackedVector2Array([Vector2(-0.5, -1.15), Vector2(0.5, -1.15), Vector2(0.22, -1.45), Vector2(-0.22, -1.45)])]])
	kit.paint(170, 176, 188)
	A.block(kit, 0, -1.52, -3.2, 2.4, 0.3, 9.6, 3.0)                 # dorsal armour spine
	for i in 6:                                                       # heat vents behind the cockpit
		A.block(kit, 0, -1.69, -7.2 + i * 1.1, 1.8, 0.05, 0.45, 1.0)
	A.block(kit, 0, 1.42, -2.0, 3.4, 0.06, 7.6, 1.0)                 # the belly torpedo bay (dark)
	for s in [-1.0, 1.0]:
		kit.paint(176, 182, 194)
		A.block(kit, s * 3.0, -0.2, 0.5, 0.45, 1.9, 9.5, 0.0)            # flank armour carrying the shield emitters
		A.block(kit, s * 2.95, 0.95, 4.2, 0.9, 0.9, 3.0, 0.0)            # a Shrike launcher: four tubes
		for k in 4:
			A.block(kit, s * 2.95 + (k % 2 - 0.5) * 0.42, 0.95 + (k / 2 - 0.5) * 0.42, 5.71, 0.3, 0.3, 0.05, 1.0)
		for zz in [-9.6, 5.6]:                                         # thruster blocks on the corners
			for yy in [-1.05, 0.9]:
				A.block(kit, s * 3.05, yy, zz, 0.5, 0.45, 0.7, 3.0)
		_missile(kit, s * 1.2, 1.25, -5.6, 0.42, 6.0)                 # a Breaker torpedo, half in the bay
		kit.use("strip")                                               # the shield emitters
		kit.auto_seed = false
		kit.kind = 1.0
		for zz in [-3.0, 0.5, 4.0]:
			kit.push()
			kit.translate(s * 3.24, -0.2, zz)
			kit.box(0.04, 0.9, 0.9, 4.0, MeshKit.FC_XP if s > 0 else MeshKit.FC_XN)
			kit.pop()
		kit.auto_seed = true
		kit.kind = 0.0
		kit.use("gun")
		kit.paint(255, 255, 255)
		kit.push()                                                     # twin guns under the nose
		kit.translate(s * 0.45, 1.05, 9.0)
		kit.cyl(0.09, 0.08, 2.4, 6, 4.0)
		kit.pop()
		kit.use("hull")
	for sx in [-1.0, 1.0]:                                            # four engines in a block
		for sy in [-1.0, 1.0]:
			_engine_glow(kit, sx * 1.35, sy * 0.8, -11.6, 0.6)
	_anvil_decals(kit, num, wing, code)
	kit.pop()


## the Kestrel's cockpit, seen from the pilot's seat (eye at (0, -1.08, 2.25) metres)
## The pilot's office (sketch space, metres; the eye is at 0, -1.08, 2.1). v1.2: a real frame round the canopy
## (a windscreen arch of rounded segments, sills and a spine overhead), a curved glare shield, three screens in
## bezels with rows of buttons, a head-up display glass on two posts, a cockpit tub, and the throttle (left) and
## side-stick (right) on the consoles.
static func cockpit(kit: MeshKit) -> void:
	kit.push()
	kit.scale3(M, M, M)
	kit.use("hull")
	kit.kind = 2.0
	# the windscreen arch: a smooth outer frame and an inner lip behind it, thick at the base, thinner overhead
	var zf := 3.35
	var prev := Vector3(-0.66, -0.74, zf)
	var prev_i := Vector3(-0.62, -0.74, zf - 0.07)
	for i in range(1, 25):
		var t := PI * i / 24.0
		var p := Vector3(-0.66 * cos(t), -0.74 - 0.66 * sin(t), zf - 0.12 * sin(t))
		var pi := Vector3(-0.62 * cos(t), -0.74 - 0.62 * sin(t), zf - 0.07 - 0.12 * sin(t))
		kit.paint(70, 76, 88)
		_bar(kit, prev, p, 0.04 - 0.012 * sin(t))
		kit.paint(40, 44, 52)
		_bar(kit, prev_i, pi, 0.022 - 0.006 * sin(t))
		prev = p
		prev_i = pi
	kit.paint(40, 44, 52)
	A.block(kit, 0, -1.37, zf - 0.2, 0.2, 0.035, 0.025, 1.0)                        # the mirror on the arch
	kit.paint(84, 90, 102)
	for sx in [-1.0, 1.0]:
		_bar(kit, Vector3(sx * 0.66, -0.74, 0.9), Vector3(sx * 0.66, -0.74, zf), 0.06)  # the sills
		_bar(kit, Vector3(sx * 0.62, -0.74, zf), Vector3(sx * 0.4, -0.66, 4.6), 0.035)  # the frame down to the nose
	# the tub: the cockpit's sides, under the sills
	kit.paint(56, 60, 68)
	for sx in [-1.0, 1.0]:
		kit.face_out(Vector3(sx * 0.64, -0.72, 0.9), Vector3(sx * 0.64, -0.72, 3.0), Vector3(sx * 0.6, -0.3, 3.0), Vector3(sx * 0.6, -0.3, 0.9),
			Vector3(0, -0.6, 2.0), 2.0)
	# the glare shield: a curved hood over the top of the panel
	kit.paint(36, 38, 44)
	var n_seg := 10
	for i in n_seg:
		var x0 := -0.54 + 1.08 * i / n_seg
		var x1 := -0.54 + 1.08 * (i + 1) / n_seg
		var y0 := -0.925 - 0.04 * (1.0 - pow(x0 / 0.54, 2.0))
		var y1 := -0.925 - 0.04 * (1.0 - pow(x1 / 0.54, 2.0))
		kit.face_out(Vector3(x0, y0 + 0.03, 3.02), Vector3(x1, y1 + 0.03, 3.02), Vector3(x1, y1, 2.83), Vector3(x0, y0, 2.83),
			Vector3(0, -2.0, 2.6), 2.0)
		kit.face_out(Vector3(x0, y0, 2.83), Vector3(x1, y1, 2.83), Vector3(x1, y1 + 0.045, 2.82), Vector3(x0, y0 + 0.045, 2.82),
			Vector3(0, -0.5, 1.5), 2.0)
	# the panel under its lip, leaning back away from the pilot, and the knee panel below it
	kit.paint(46, 49, 56)
	kit.face_out(Vector3(-0.5, -0.88, 2.82), Vector3(0.5, -0.88, 2.82), Vector3(0.47, -0.6, 2.56), Vector3(-0.47, -0.6, 2.56),
		Vector3(0, -0.9, 1.8), 2.0)
	kit.paint(58, 62, 70)
	kit.face_out(Vector3(-0.47, -0.6, 2.56), Vector3(0.47, -0.6, 2.56), Vector3(0.42, -0.46, 2.3), Vector3(-0.42, -0.46, 2.3),
		Vector3(0, -0.4, 1.8), 2.0)
	# three screens, each in a bezel with a row of buttons under it
	for i in 3:
		var x0 := -0.43 + i * 0.295
		var x1 := x0 + 0.27
		var a := Vector3(x0, -0.86, 2.8)
		var b := Vector3(x1, -0.86, 2.8)
		var c := Vector3(x1, -0.665, 2.62)
		var d := Vector3(x0, -0.665, 2.62)
		var n := (b - a).cross(d - a).normalized()
		if n.z > 0.0:
			n = -n                                           # towards the pilot
		kit.use("hull")
		kit.paint(26, 28, 32)
		kit.quad(a + n * 0.003 + (a - c) * 0.07, b + n * 0.003 + (b - d) * 0.07, c + n * 0.003 + (c - a) * 0.07, d + n * 0.003 + (d - b) * 0.07,
			n, Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0))
		kit.paint(110, 116, 128)
		for k in 5:
			A.block(kit, x0 + 0.03 + k * 0.053, -0.63, 2.585, 0.026, 0.012, 0.018, 1.0)
		kit.paint(96, 102, 114)                                  # bezel buttons down both sides of the screen
		for k in 4:
			var f := (k + 0.5) / 4.0
			for e in [a.lerp(d, f) - (b - a).normalized() * 0.018, b.lerp(c, f) + (b - a).normalized() * 0.018]:
				A.block(kit, e.x, e.y, e.z - 0.004, 0.012, 0.022, 0.012, 1.0)
		kit.use("screen")
		kit.kind = float(i)
		kit.auto_seed = false
		kit.seed = 0.0
		kit.quad(a + n * 0.007, b + n * 0.007, c + n * 0.007, d + n * 0.007, n, Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0))
		kit.auto_seed = true
		kit.kind = 2.0
	kit.use("hull")
	# the head-up display glass on two posts above the glare shield
	kit.paint(70, 74, 82)
	for sx in [-1.0, 1.0]:
		_bar(kit, Vector3(sx * 0.13, -0.96, 2.95), Vector3(sx * 0.13, -1.16, 3.0), 0.012)
	_bar(kit, Vector3(-0.13, -1.16, 3.0), Vector3(0.13, -1.16, 3.0), 0.01)
	kit.use("glass")
	kit.quad(Vector3(-0.12, -0.98, 2.955), Vector3(0.12, -0.98, 2.955), Vector3(0.12, -1.15, 2.995), Vector3(-0.12, -1.15, 2.995),
		Vector3(0, -0.3, -1), Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1))
	kit.use("hull")
	# the consoles, with the throttle on the left and the side-stick on the right
	kit.paint(54, 58, 66)
	for sx in [-1.0, 1.0]:
		kit.face_out(Vector3(sx * 0.3, -0.68, 1.3), Vector3(sx * 0.58, -0.74, 1.3), Vector3(sx * 0.58, -0.74, 2.7), Vector3(sx * 0.3, -0.68, 2.7),
			Vector3(sx * 0.4, -0.5, 2.0), 2.0)
		kit.paint(34, 36, 42)                                    # panels set into it, each with its switches and knobs
		for k in 5:
			var zc := 1.45 + k * 0.24
			A.block(kit, sx * 0.44, -0.715, zc, 0.22, 0.008, 0.18, 1.0)
		for k in 5:
			var zc := 1.45 + k * 0.24
			kit.paint(150, 156, 168)
			for j in 4:
				A.block(kit, sx * (0.36 + j * 0.05), -0.735, zc - 0.04, 0.012, 0.03, 0.012, 1.0)
			kit.paint(120, 126, 138)
			A.block(kit, sx * 0.4, -0.74, zc + 0.05, 0.035, 0.025, 0.035, 1.0)
			A.block(kit, sx * 0.48, -0.74, zc + 0.05, 0.035, 0.025, 0.035, 1.0)
			kit.tint = [Color8(230, 70, 50), Color8(240, 180, 40), Color8(80, 220, 120)][k % 3]
			A.block(kit, sx * 0.53, -0.725, zc + 0.05, 0.016, 0.01, 0.016, 1.0)
		kit.paint(96, 102, 116)                                  # a trim rail along its inner edge
		_bar(kit, Vector3(sx * 0.3, -0.69, 1.3), Vector3(sx * 0.3, -0.69, 2.7), 0.012)
		kit.paint(64, 68, 76)
	kit.paint(150, 112, 40)                                                          # the throttle
	_bar(kit, Vector3(-0.42, -0.72, 2.05), Vector3(-0.42, -0.86, 2.15), 0.02)
	A.block(kit, -0.42, -0.9, 2.17, 0.06, 0.05, 0.09, 1.0)
	kit.paint(40, 42, 46)                                                            # the side-stick
	_bar(kit, Vector3(0.43, -0.72, 2.1), Vector3(0.43, -0.92, 2.16), 0.022)
	A.block(kit, 0.43, -0.95, 2.17, 0.045, 0.06, 0.05, 1.0)
	kit.paint(200, 60, 40)
	A.block(kit, 0.43, -0.985, 2.185, 0.014, 0.012, 0.014, 1.0)                      # the trigger cap
	# warning and caution lights in a strip under the centre screen, and two standby dials on the knee panel
	for k in 8:
		kit.tint = [Color8(230, 70, 50), Color8(240, 180, 40), Color8(80, 220, 120), Color8(90, 170, 255)][k % 4]
		A.block(kit, -0.14 + k * 0.04, -0.6, 2.52, 0.026, 0.014, 0.01, 1.0)
	kit.paint(30, 32, 38)
	for sx in [-1.0, 1.0]:
		kit.push()
		kit.translate(sx * 0.2, -0.53, 2.4)
		kit.rotate_x(-0.5)
		kit.cyl(0.045, 0.045, 0.02, 16, 2.0)
		kit.pop()
	kit.paint(150, 156, 168)                                                         # a light trim along the glare shield
	_bar(kit, Vector3(-0.53, -0.93, 3.03), Vector3(0.53, -0.93, 3.03), 0.006)
	kit.pop()


static func _bar(kit: MeshKit, a: Vector3, b: Vector3, r: float) -> void:
	var d := b - a
	var c := (a + b) * 0.5
	kit.push()
	kit.translate(c.x, c.y, c.z)
	kit.rotate_y(atan2(d.x, d.z))
	kit.rotate_x(-atan2(d.y, Vector2(d.x, d.z).length()))
	kit.box(r * 2.0, r * 2.0, d.length(), 4.0)
	kit.pop()


# ================================================================= markings
## one decal: a flat picture from the sheet laid just off the surface at c (sketch space), facing n, its top
## towards up, w x h metres
static func _decal(kit: MeshKit, c: Vector3, n: Vector3, up: Vector3, w: float, h: float, cell: Rect2, lift: float = 0.012) -> void:
	kit.use("decal")
	kit.paint(255, 255, 255)
	n = n.normalized()
	up = up.normalized()
	var ng := Vector3(n.x, -n.y, n.z)                 # work out "right" in Godot space (y up), then back
	var ug := Vector3(up.x, -up.y, up.z)
	var rg := (-ng).cross(ug).normalized()
	var r := Vector3(rg.x, -rg.y, rg.z)
	var p := c + n * lift
	var u0 := cell.position.x / ATLAS
	var v0 := cell.position.y / ATLAS
	var u1 := (cell.position.x + cell.size.x) / ATLAS
	var v1 := (cell.position.y + cell.size.y) / ATLAS
	kit.quad(p - r * w * 0.5 + up * h * 0.5, p + r * w * 0.5 + up * h * 0.5, p + r * w * 0.5 - up * h * 0.5,
		p - r * w * 0.5 - up * h * 0.5, n, Vector2(u0, v0), Vector2(u1, v0), Vector2(u1, v1), Vector2(u0, v1))
	kit.use("hull")


## a number painted digit by digit (h = digit height)
static func _number(kit: MeshKit, c: Vector3, n: Vector3, up: Vector3, h: float, num: String, lift: float = 0.012) -> void:
	var ng := Vector3(n.x, -n.y, n.z).normalized()
	var ug := Vector3(up.x, -up.y, up.z).normalized()
	var rg := (-ng).cross(ug).normalized()
	var r := Vector3(rg.x, -rg.y, rg.z)
	var dw := h * 0.46
	for i in num.length():
		var dgt := int(num[i])
		var p := c + r * (i - (num.length() - 1) * 0.5) * dw
		_decal(kit, p, n, up, h * 0.5, h, Rect2(dgt * 128, 512, 128, 256), lift)


## a band painted round a six-sided section between z0 and z1 (sec = the section's corners, off = its centre)
static func _band(kit: MeshKit, sec: PackedVector2Array, off: Vector2, z0: float, z1: float, cell: Rect2) -> void:
	kit.use("decal")
	kit.paint(255, 255, 255)
	var pts: Array = []
	for q in sec:
		pts.append(q * 1.025 + off)
	var per := 0.0
	for i in pts.size():
		per += (pts[(i + 1) % pts.size()] - pts[i]).length()
	var acc := 0.0
	var v0 := cell.position.y / ATLAS
	var v1 := (cell.position.y + cell.size.y) / ATLAS
	for i in pts.size():
		var a: Vector2 = pts[i]
		var b: Vector2 = pts[(i + 1) % pts.size()]
		var l := (b - a).length()
		var ua := (cell.position.x + cell.size.x * acc / per) / ATLAS
		var ub := (cell.position.x + cell.size.x * (acc + l) / per) / ATLAS
		acc += l
		var e := (b - a).normalized()
		var mid := (a + b) * 0.5
		var nn := Vector2(e.y, -e.x)
		if nn.dot(mid - off) < 0.0:
			nn = -nn
		var n3 := Vector3(nn.x, nn.y, 0)
		kit.quad(Vector3(a.x, a.y, z1), Vector3(b.x, b.y, z1), Vector3(b.x, b.y, z0), Vector3(a.x, a.y, z0), n3,
			Vector2(ua, v0), Vector2(ub, v0), Vector2(ub, v1), Vector2(ua, v1))
	kit.use("hull")


static func _kestrel_decals(kit: MeshKit, num: String, wing: String, code: String) -> void:
	var down := Vector3(0, -1, 0)                     # (sketch space: -y is up)
	for s in [-1.0, 1.0]:
		var side := Vector3(s, 0, 0)
		_decal(kit, Vector3(s * 1.28, 0.0, 0.25), side, down, 0.9, 0.9, CELLS[wing])          # squadron badge
		_decal(kit, Vector3(s * 1.28, -0.25, 0.97), side, down, 0.3, 0.3, CELLS["rescue"])
		# the side number on the nose, on the face sloping up to the canopy, and the pilot's name behind it
		var n := Vector3(s * 0.891, -0.454, 0)
		var up := Vector3(-s * 0.454, -0.891, 0)
		_number(kit, Vector3(s * 0.865, -0.339, 3.55), n, up, 0.44, num, 0.05)
		_decal(kit, Vector3(s * 0.83, -0.42, 2.12), n, up, 0.62, 0.155, CELLS["pilot_k"], 0.03)
		_decal(kit, Vector3(s * 2.25, -0.19, -2.2), down, Vector3(0, 0, 1), 1.15, 1.15, CELLS["roundel"])   # on the beam
		_decal(kit, Vector3(s * 3.55, -0.075, -2.75), down, Vector3(0, 0, 1), 0.72, 0.18, CELLS["nostep"])
		_decal(kit, Vector3(s * 4.3, -0.375, 1.0), down, Vector3(0, 0, 1), 0.3, 0.3, CELLS["warn"])
		# the squadron's colour round each engine pod
		var t := 0.833
		var w := lerpf(0.8, 0.75, t)
		var h := lerpf(1.05, 1.0, t)
		var tw := lerpf(0.52, 0.48, t)
		_band(kit, A.hexs(w, h, tw, tw), Vector2(s * 4.3, 0.15), 0.22, 0.58, CELLS[WING_BAND[wing]])
	_decal(kit, Vector3(0, -0.825, -5.0), down, Vector3(0, 0, 1), 0.62, 0.62, CELLS[code])   # the ship's code


static func _anvil_decals(kit: MeshKit, num: String, wing: String, code: String) -> void:
	var down := Vector3(0, -1, 0)
	for s in [-1.0, 1.0]:
		var side := Vector3(s, 0, 0)
		_decal(kit, Vector3(s * 3.225, -0.2, -1.25), side, down, 1.7, 1.7, CELLS[wing])
		_number(kit, Vector3(s * 3.225, -0.2, 2.25), side, down, 0.75, num)
		_decal(kit, Vector3(s * 1.7, -1.4, -5.0), down, Vector3(0, 0, 1), 0.92, 0.92, CELLS["roundel"])
		_decal(kit, Vector3(s * 1.7, -1.4, -7.3), down, Vector3(0, 0, 1), 0.7, 0.7, CELLS[code])
		_decal(kit, Vector3(s * 1.62, -1.4, 4.9), down, Vector3(0, 0, 1), 0.36, 0.36, CELLS["rescue"])
		_decal(kit, Vector3(s * 1.55, -1.4, 6.05), down, Vector3(0, 0, 1), 0.95, 0.24, CELLS["pilot_a"])
	_band(kit, A.hexs(2.9, 2.8, 2.2, 2.1), Vector2.ZERO, -8.95, -8.45, CELLS[WING_BAND[wing]])
