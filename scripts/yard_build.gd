extends RefCounted
## yard_build.gd - OTHRYS SHIPYARD (design sheets 01-03): the fleet's yard, laid out as one production line about 100 km
## long. Ore comes in at the west end and warships leave from the east. Built once by theatre.gd.
##
##   ORE DOCK ....... a captured asteroid in a cradle, cut up by mining lasers; ore freighters at its south arms
##   FOUNDRY ........ smelts the ore into armour plate; its furnace radiators glow orange
##   BLOCK SHOPS .... three halls that build hull blocks and send them out by rail along the MAIN LINE (the yard's trunk)
##   SLIPWAYS 1-6 ... enclosed building docks: armoured wing walls, a Goliath gantry crane, ships at every stage
##   OTHRYS CROWN ... the command spire, two counter-rotating habitat rings, shuttle docks: the one tall thing
##   DEPOT .......... fuel spheres and magazines inside a blast wall (north); FIGHTER WORKS and its launch rails (south)
##   OUTFITTING QUAY  a finished cruiser and destroyer alongside; the CAPITAL SERVICE BERTHS south of the line
##   THE FOREGE ..... (east) a 38 km enclosed dock: armoured walls full of galleries, 24 construction arms, 4 gantries,
##                    12 cradles for the Titan destroyers, the Forge Head at its west end and the gate at its east end.
##                    ESV PROMETHEUS stands in it, as far built as the campaign has got (set_stage: 1..9)
##   SHIELD PILLARS . four towers feed the two shield layers (stations.gd); six AEGIS PLATFORMS ring the yard
##   TEST RANGE ..... outside the shield to the west: buoys, a gunnery tower, an old hulk shot full of holes
## Light says what things are: amber = work, green = berth ready, orange = furnaces, blue = shield and power, red = guns.
##
## Everything is in yard space: Godot axes (+y up), x east along the yard, z north, 1 unit = 5 m (a km is 200 units).
## MeshKit works in sketch space (+y down): box() and the other helpers here turn the y round for it.

const MeshKit = preload("res://scripts/mesh_kit.gd")
const HB = preload("res://scripts/hangar_build.gd")
const BayBuild = preload("res://scripts/bay_build.gd")
const PromBuild = preload("res://scripts/prom_build.gd")
const TitanBuild = preload("res://scripts/titan_build.gd")

const YAW := 0.35                               # the yard's long axis, turned from world +x
const SHIELD_C := Vector3(400, 0, 0)           # the shield's middle and half sizes (the inner layer is 0.92 of it)
const SHIELD_R := Vector3(10200, 2000, 3320)
const SLIP_X := [-4200.0, -3100.0, -2000.0]
const CROWN := Vector3(-800, 0, 0)
const FORGE_X := Vector2(1920, 9400)
const FORGE_W := 800.0                          # the walls' inner faces (z)
const FORGE_WALL := 240.0                       # their thickness
const FORGE_TOP := 470.0                        # the top of the walls (y)
const FORGE_FLOOR := -520.0
const PROM_X := 5650.0                          # the Prometheus: her middle in yard x (she lies along it, bow east)
const PROM_K := 7.0
const PIER := Vector3(560, 0, 1250)             # the finished cruiser at the outfitting quay
const BERTH := Vector3(950, 0, -1600)           # the capital service berth
const GENS := [Vector3(-6000, 0, 2240), Vector3(-6000, 0, -2240), Vector3(6800, 0, 2240), Vector3(6800, 0, -2240)]
const RANGE_C := Vector3(-10900, 0, -400)       # the test range (outside the shield)
const ROCK := Vector3(-9300, 0, 900)            # the ore dock's asteroid
const GANTRY_X := [3000.0, 4600.0, 6200.0, 7800.0]

var th                                          # theatre.gd
var root: Node3D                                # the zone's node (world position, no turn)
var yard: Node3D                                # turned by YAW: everything is built in here
var B := Basis(Vector3.UP, YAW)
var primer: ShaderMaterial                      # unfinished hulls: grey-green primer, no lights
var scorched: ShaderMaterial                    # the destroyer under repair
var glow_mat: ShaderMaterial                    # lit things that are not lamps: windows, furnaces, emitters (bayroom.gdshader)
var platforms: Array = []                       # [yard position, [turret nodes], yaw of each]
var movers: MultiMesh                           # tugs, rail cars and test fighters
var _paths: Array = []                          # [a, b, period (s), phase, kind] per mover
var mover_pos: Array = []                       # their world positions this frame (for their lights)
var rings: Array = []                           # the Crown's two habitat rings (they turn)
var gate: Array = []                            # the Forge gate's two leaves
var gate_open := 0.0                            # 0 shut .. 1 open
var gantries: Array = []                        # the Forge's four gantries (they roll along its walls)
var stage := 0                                  # how far the Prometheus is built (0: not yet set)
var prom_node: Node3D                           # her model in the Forge (rebuilt when the stage changes)
var _stage_lamps: Array = []                    # lamps that belong to the stage (removed when it changes)


func _init(theatre, zone_root: Node3D) -> void:
	th = theatre
	root = zone_root
	yard = Node3D.new()
	yard.name = "Othrys"
	yard.rotation = Vector3(0, YAW, 0)
	root.add_child(yard)


# ================================================================= helpers
## yard space (Godot axes) -> world
func world(p: Vector3) -> Vector3:
	return root.position + B * p


func lamp(p: Vector3, c: Color, size: float, rate: float = 0.0) -> void:
	th.lamps.append([world(p), c, size, rate, randf() * TAU])


## a lamp given in sketch space
func lamp_s(p: Vector3, c: Color, size: float, rate: float = 0.0) -> void:
	lamp(Vector3(p.x, -p.y, p.z), c, size, rate)


func weld(p: Vector3) -> void:                  # a welding torch: a hard blue-white flicker
	var l := [world(p), Color(0.75, 0.88, 1.0), randf_range(9.0, 15.0), randf_range(5.0, 9.0), randf() * TAU]
	th.lamps.append(l)
	_stage_lamps.append(l)


static func s2g(p: Vector3) -> Vector3:
	return Vector3(p.x, -p.y, p.z)


func _add(mesh: Mesh, t: Transform3D, mat: Material = null, far: float = 260000.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.transform = t
	if mat != null:
		mi.material_override = mat
	mi.visibility_range_end = far
	yard.add_child(mi)
	return mi


## a plated box: centre and size in yard space (y up)
static func box(kit: MeshKit, c: Vector3, s: Vector3, tone: Color, cell: Vector2 = Vector2(70, 26), faces: int = 63) -> void:
	kit.use("hull")
	kit.plated_box(Vector3(c.x, -c.y, c.z), s.x, s.y, s.z, cell, tone, faces, 0.6)


## a plain box (fittings, kind 2): centre and size in yard space
static func blk(kit: MeshKit, c: Vector3, s: Vector3, col: Color) -> void:
	kit.use("hull")
	kit.tint = col
	kit.kind = 2.0
	kit.push()
	kit.translate(c.x, -c.y, c.z)
	kit.box(s.x, s.y, s.z, 40)
	kit.pop()
	kit.kind = 0.0


## a bar from a to b (yard space)
static func bar(kit: MeshKit, a: Vector3, b: Vector3, w: float, col: Color) -> void:
	kit.use("hull")
	kit.tint = col
	HB.bar(kit, s2g(a), s2g(b), w)


## a lit face (glow material): lamp, window row (kind 6) or hazard stripes (kind 5); corners in yard space
static func lit(kit: MeshKit, a: Vector3, b: Vector3, c: Vector3, d: Vector3, n: Vector3, col: Color, kd: float = 4.0) -> void:
	kit.use("glow")
	kit.kind = kd
	kit.tint = col
	var l := a.distance_to(b)
	var h := a.distance_to(d)
	kit.quad(s2g(a), s2g(b), s2g(c), s2g(d), s2g(n), Vector2(0, 0), Vector2(l, 0), Vector2(l, h), Vector2(0, h))
	kit.kind = 0.0


## a row of lit windows along an upright face: from a to b (yard space, along the face), height h, facing n
static func windows(kit: MeshKit, a: Vector3, b: Vector3, h: float, n: Vector3, col: Color = Color(1.0, 0.9, 0.7)) -> void:
	var up := Vector3(0, h, 0)
	lit(kit, a + n * 0.6, b + n * 0.6, b + n * 0.6 + up, a + n * 0.6 + up, n, col, 6.0)


## a cross-section's corners (12, like warship_build.section) from a hull table
static func section_of(t_: Array, z: float) -> Array:
	var v := []
	for k in range(1, 10):
		v.append(_hp(t_, k, z))
	return [Vector2(v[7], v[1]), Vector2(v[0], v[1]), Vector2(v[2], v[3]), Vector2(v[2], v[4]), Vector2(v[5], v[6]),
		Vector2(-v[5], v[6]), Vector2(-v[2], v[4]), Vector2(-v[2], v[3]), Vector2(-v[0], v[1]), Vector2(-v[7], v[1]),
		Vector2(-v[7], v[1] + v[8]), Vector2(v[7], v[1] + v[8])]


static func _hp(t_: Array, k: int, z: float) -> float:
	if z <= t_[0][0]:
		return t_[0][k]
	for i in t_.size() - 1:
		if z <= t_[i + 1][0]:
			var f: float = (z - t_[i][0]) / (t_[i + 1][0] - t_[i][0])
			return lerpf(t_[i][k], t_[i + 1][k], f)
	return t_[t_.size() - 1][k]


## ribs of a hull (sketch space, in the ship's own frame, which the caller has set on the kit): one every `step`
static func ribs(kit: MeshKit, t_: Array, z0: float, z1: float, step: float, w: float) -> void:
	var z := z0
	while z <= z1 + 0.1:
		var s: Array = section_of(t_, z)
		for i in range(1, 8):
			HB.bar(kit, Vector3(s[i].x, s[i].y, z), Vector3(s[i + 1].x, s[i + 1].y, z), w)
		HB.bar(kit, Vector3(s[8].x, s[8].y, z), Vector3(s[1].x, s[1].y, z), w * 0.8)
		z += step


## stringers: long bars joining the ribs at the corners
static func stringers(kit: MeshKit, t_: Array, z0: float, z1: float, step: float, w: float, corners: Array) -> void:
	var z := z0
	while z < z1 - 0.1:
		var za := z
		var zb := minf(z + step, z1)
		var sa: Array = section_of(t_, za)
		var sb: Array = section_of(t_, zb)
		for c in corners:
			HB.bar(kit, Vector3(sa[c].x, sa[c].y, za), Vector3(sb[c].x, sb[c].y, zb), w)
		z = zb


# ================================================================= the whole yard
func build() -> void:
	primer = th.hull_mat.duplicate()
	primer.set_shader_parameter("paint", Color(0.52, 0.57, 0.50))
	primer.set_shader_parameter("lights", 0.0)
	primer.set_shader_parameter("detail", 0.55)
	scorched = G.dd_proto.mat_hull.duplicate()
	scorched.set_shader_parameter("burn_n", 8)
	var burns := []
	for i in 24:
		burns.append(Vector4(randf_range(-40, 40), randf_range(-30, 30), randf_range(-200, 120), 18.0 + randf() * 0.2) if i < 8 else Vector4())
	scorched.set_shader_parameter("burns", burns)
	glow_mat = ShaderMaterial.new()
	glow_mat.shader = load("res://shaders/bayroom.gdshader")
	var mats := {"hull": th.hull_mat, "strip": G.meridian.mat_strip, "glow": glow_mat}
	var kit := MeshKit.new()
	_ore_dock(kit)
	_foundry(kit)
	_block_shops(kit)
	_main_line(kit)
	_slipways(kit)
	_depot(kit)
	_fighter_works(kit)
	_quays(kit)
	_pillars(kit)
	_test_range(kit)
	var main := _add(kit.commit(mats), Transform3D.IDENTITY)
	main.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	kit = MeshKit.new()
	_crown(kit)
	_add(kit.commit(mats), Transform3D.IDENTITY)
	kit = MeshKit.new()
	_forge(kit)
	_add(kit.commit(mats), Transform3D.IDENTITY)
	_rings()
	_gate_and_gantries()
	_ships()
	_platforms()
	_movers()
	_lanes()
	for k in 6:                                   # the Forge's floodlights light her up
		var ol := OmniLight3D.new()
		ol.position = Vector3(lerpf(FORGE_X.x + 700.0, FORGE_X.y - 700.0, k / 5.0), 420, 520.0 if k % 2 == 0 else -520.0)
		ol.omni_range = 2600.0
		ol.omni_attenuation = 0.6
		ol.light_energy = 2.0
		ol.light_color = Color(1.0, 0.93, 0.82)
		ol.distance_fade_enabled = true
		ol.distance_fade_begin = 40000.0
		ol.distance_fade_length = 10000.0
		yard.add_child(ol)
	set_stage(8)


# ---------------------------------------------------------------- 1 the ore dock
func _ore_dock(kit: MeshKit) -> void:
	var rk := _add(th.rock_mesh(7, 0.35), Transform3D(Basis.from_euler(Vector3(0.3, 1.1, 0.2)).scaled(Vector3(560, 420, 520)), ROCK),
		th.rock_mat)
	rk.name = "OreRock"
	var steel := Color(0.62, 0.65, 0.7)
	box(kit, Vector3(-8120, 0, 720), Vector3(240, 180, 960), steel)                 # the cradle's frame
	for a in [[Vector3(-8200, 60, 400), Vector3(-8660, 120, 600)], [Vector3(-8200, 40, 1000), Vector3(-8640, 60, 1120)],
			[Vector3(-8200, -60, 700), Vector3(-8580, -140, 800)]]:
		bar(kit, a[0], a[1], 36.0, Color(0.6, 0.62, 0.66))                           # the arms holding the rock
	lit(kit, Vector3(-8640, 40, 880), Vector3(-8900, 30, 900), Vector3(-8900, 50, 900), Vector3(-8640, 60, 880),
		Vector3(0, 0, 1), Color(1.0, 0.45, 0.12))                                   # a mining laser cutting
	lamp(Vector3(-8890, 40, 900), Color(1.0, 0.6, 0.3), 70.0, 3.0)
	lamp(Vector3(-8630, 50, 880), Color(1.0, 0.5, 0.2), 40.0)
	for k in 3:                                    # ore freighters at the south arms, conveyors to the foundry
		var z := -400.0 - k * 320.0
		box(kit, Vector3(-8800, -20, z), Vector3(560, 90, 130), Color(0.66, 0.56, 0.38), Vector2(50, 20))
		blk(kit, Vector3(-8480, -20, z), Vector3(60, 60, 90), Color(0.5, 0.45, 0.35))
		bar(kit, Vector3(-8520, 20, z), Vector3(-8000, 60, z * 0.4), 14.0, Color(0.6, 0.62, 0.66))
		lamp(Vector3(-8500, 40, z + 70.0), Color(0.3, 1.0, 0.4), 16.0, 0.8)


# ---------------------------------------------------------------- 2 the foundry
func _foundry(kit: MeshKit) -> void:
	box(kit, Vector3(-7380, 0, 0), Vector3(1240, 380, 1120), Color(0.92, 0.88, 0.8), Vector2(90, 30))
	for k in 4:                                    # stacks above it
		box(kit, Vector3(-7700 + k * 220, 330, 0), Vector3(110, 280, 110), Color(0.36, 0.3, 0.3), Vector2(40, 30))
		lit(kit, Vector3(-7755 + k * 220, 471, -55), Vector3(-7645 + k * 220, 471, -55), Vector3(-7645 + k * 220, 471, 55),
			Vector3(-7755 + k * 220, 471, 55), Vector3(0, 1, 0), Color(1.0, 0.45, 0.12))
	for k in 4:                                    # the smelters' glow in the west wall
		lit(kit, Vector3(-8001, -60, -380 + k * 260), Vector3(-8001, -60, -300 + k * 260), Vector3(-8001, 40, -300 + k * 260),
			Vector3(-8001, 40, -380 + k * 260), Vector3(-1, 0, 0), Color(1.0, 0.5, 0.15))
	for s in [-1.0, 1.0]:                          # furnace radiators, glowing along their edges
		for k in 4:
			var x := -7880.0 + k * 280.0
			box(kit, Vector3(x, 0, s * 1000.0), Vector3(36, 300, 880), Color(0.32, 0.24, 0.23), Vector2(60, 30))
			lit(kit, Vector3(x - 19, 151, s * 560.0), Vector3(x + 19, 151, s * 560.0), Vector3(x + 19, 151, s * 1440.0),
				Vector3(x - 19, 151, s * 1440.0), Vector3(0, 1, 0), Color(1.0, 0.42, 0.12))
			lit(kit, Vector3(x - 19, -151, s * 1440.0 + s), Vector3(x + 19, -151, s * 1440.0 + s), Vector3(x + 19, 151, s * 1440.0 + s),
				Vector3(x - 19, -151, s * 1440.0 + s), Vector3(0, 0, s), Color(1.0, 0.42, 0.12))
	windows(kit, Vector3(-7900, 120, 561), Vector3(-6860, 120, 561), 22.0, Vector3(0, 0, 1))
	windows(kit, Vector3(-6860, 120, -561), Vector3(-7900, 120, -561), 22.0, Vector3(0, 0, -1))
	for k in 4:
		lamp(Vector3(-8010, 0, -400 + k * 260), Color(1.0, 0.5, 0.15), 40.0)


# ---------------------------------------------------------------- 3 the block shops
func _block_shops(kit: MeshKit) -> void:
	for k in 3:
		var x := -6160.0 + k * 420.0
		box(kit, Vector3(x, 0, 0), Vector3(320, 240, 2160), Color(0.74, 0.76, 0.8), Vector2(70, 24))
		for r in 3:
			windows(kit, Vector3(x + 161, -60 + r * 60, -1000), Vector3(x + 161, -60 + r * 60, 1000), 12.0, Vector3(1, 0, 0))
			windows(kit, Vector3(x - 161, -60 + r * 60, 1000), Vector3(x - 161, -60 + r * 60, -1000), 12.0, Vector3(-1, 0, 0))
		for s in [-1.0, 1.0]:                      # doors in the end walls, rails out of them
			lit(kit, Vector3(x - 90, -110, s * 1081), Vector3(x + 90, -110, s * 1081), Vector3(x + 90, 40, s * 1081),
				Vector3(x - 90, 40, s * 1081), Vector3(0, 0, s), Color(0.85, 0.65, 0.2), 5.0)
			lamp(Vector3(x, 60, s * 1090.0), Color(1.0, 0.7, 0.3), 18.0, 1.2)
	for s in [-1.0, 1.0]:                          # the block rail to the slipways
		bar(kit, Vector3(-6400, -100, s * 600.0), Vector3(-4600, -100, s * 600.0), 18.0, Color(0.5, 0.52, 0.56))


# ---------------------------------------------------------------- the Main Line: the yard's armoured trunk
func _main_line(kit: MeshKit) -> void:
	box(kit, Vector3(-3100, 0, 0), Vector3(9800, 120, 180), Color(0.6, 0.63, 0.68), Vector2(90, 20))
	kit.use("strip")
	kit.kind = 1.0
	kit.tint = Color(1, 1, 1)
	kit.quad(s2g(Vector3(-8000, 61, -8)), s2g(Vector3(1800, 61, -8)), s2g(Vector3(1800, 61, 8)), s2g(Vector3(-8000, 61, 8)),
		Vector3(0, -1, 0), Vector2(-8000, 0), Vector2(1800, 0), Vector2(1800, 1), Vector2(-8000, 1))
	kit.kind = 0.0


# ---------------------------------------------------------------- 4 the slipways
func _slipways(kit: MeshKit) -> void:
	for s in [-1.0, 1.0]:
		for sx in SLIP_X:
			var z0: float = s * 110.0
			var z1: float = s * 1520.0
			var zm: float = (z0 + s * 180.0 + z1) * 0.5
			var zl: float = absf(z1 - z0) - 180.0
			for wx in [sx - 335.0, sx + 335.0]:     # the two armoured wing walls, crew galleries inside
				box(kit, Vector3(wx, 0, zm), Vector3(110, 280, zl), Color(0.6, 0.63, 0.68), Vector2(70, 24))
				var inner: float = -signf(wx - sx)
				for r in 2:
					windows(kit, Vector3(wx + inner * 56.0, -20 + r * 70, z0 + s * 220.0), Vector3(wx + inner * 56.0, -20 + r * 70, z1 - s * 60.0),
						10.0, Vector3(inner, 0, 0))
				lamp(Vector3(wx, 150, z1), Color(1.0, 0.7, 0.3), 20.0, 1.4)
			box(kit, Vector3(sx, 0, z0 + s * 95.0), Vector3(780, 220, 190), Color(0.92, 0.88, 0.8), Vector2(60, 24))  # the head
			var gz: float = z0 + s * (840.0 if sx == SLIP_X[0] else 1120.0)     # the Goliath gantry spanning the walls
			box(kit, Vector3(sx, 190, gz), Vector3(820, 70, 110), Color(0.92, 0.76, 0.26), Vector2(40, 24))
			for wx in [sx - 390.0, sx + 390.0]:
				box(kit, Vector3(wx, 160, gz), Vector3(50, 40, 140), Color(0.6, 0.63, 0.68), Vector2(30, 20))
			lit(kit, Vector3(sx - 410, 200, gz + s * 56.0), Vector3(sx + 410, 200, gz + s * 56.0), Vector3(sx + 410, 220, gz + s * 56.0),
				Vector3(sx - 410, 220, gz + s * 56.0), Vector3(0, 0, s), Color(0.85, 0.65, 0.2), 5.0)
			bar(kit, Vector3(sx, 150, gz), Vector3(sx, 60, gz), 4.0, Color(0.3, 0.3, 0.32))          # the hook line, a block on it
			box(kit, Vector3(sx, 30, gz), Vector3(170, 60, 90), Color(0.52, 0.57, 0.5), Vector2(30, 20))
			lamp(Vector3(sx, 236, gz), Color(1.0, 0.7, 0.3), 16.0, 1.5)
			windows(kit, Vector3(sx - 300, 40, z0 + s * 191.0), Vector3(sx + 300, 40, z0 + s * 191.0), 16.0, Vector3(0, 0, s))
			for k in 4:                            # keel blocks on the dock floor
				blk(kit, Vector3(sx, -105, lerpf(z0 + s * 320.0, z1 - s * 220.0, k / 3.0)), Vector3(90, 70, 60), Color(0.75, 0.6, 0.25))
			box(kit, Vector3(sx, -155, zm), Vector3(560, 30, zl), Color(0.45, 0.47, 0.5), Vector2(80, 40))    # the floor
			for side in [-1.0, 1.0]:              # floodlights along the wall tops
				var k := 0
				while k < 5:
					var zz := lerpf(z0 + s * 250.0, z1 - s * 80.0, k / 4.0)
					lamp(Vector3(sx + side * 300.0, 150, zz), Color(1.0, 0.95, 0.82), 16.0)
					k += 1


# ---------------------------------------------------------------- 8 the Crown: spire, rings (built in _rings), docks
func _crown(kit: MeshKit) -> void:
	var c := CROWN
	var ivory := Color(0.92, 0.9, 0.84)
	box(kit, c + Vector3(0, -80, 0), Vector3(360, 260, 360), Color(0.62, 0.65, 0.7))         # the junction over the main line
	box(kit, c + Vector3(0, 500, 0), Vector3(150, 900, 150), ivory, Vector2(40, 30))         # the spire
	box(kit, c + Vector3(0, 1050, 0), Vector3(110, 200, 110), ivory, Vector2(30, 20))
	box(kit, c + Vector3(0, 1190, 0), Vector3(330, 80, 330), Color(0.85, 0.83, 0.78), Vector2(40, 20))    # the command crown
	for k in 8:                                    # its spikes
		var a := TAU * k / 8.0
		bar(kit, c + Vector3(cos(a) * 140, 1230, sin(a) * 140), c + Vector3(cos(a) * 180, 1330, sin(a) * 180), 14.0, Color(0.85, 0.85, 0.9))
	bar(kit, c + Vector3(0, 1230, 0), c + Vector3(0, 1520, 0), 12.0, Color(0.85, 0.85, 0.9))
	lamp(c + Vector3(0, 1530, 0), Color(1, 0.25, 0.2), 40.0, 0.8)
	for r in 4:
		windows(kit, c + Vector3(-75, 300 + r * 160, 76), c + Vector3(75, 300 + r * 160, 76), 30.0, Vector3(0, 0, 1), Color(0.6, 0.9, 1.0))
		windows(kit, c + Vector3(75, 300 + r * 160, -76), c + Vector3(-75, 300 + r * 160, -76), 30.0, Vector3(0, 0, -1), Color(0.6, 0.9, 1.0))
	for s in [-1.0, 1.0]:                          # windows round the command crown
		windows(kit, c + Vector3(-160, 1175, s * 166), c + Vector3(160, 1175, s * 166), 24.0, Vector3(0, 0, s), Color(0.6, 0.9, 1.0))
	box(kit, c + Vector3(0, -420, 0), Vector3(110, 420, 110), Color(0.62, 0.65, 0.7))       # the docking stem below
	for k in 3:                                    # shuttle docks: green when free
		var y := -360.0 - k * 110.0
		for s in [-1.0, 1.0]:
			blk(kit, c + Vector3(s * 100, y, 0), Vector3(90, 30, 60), Color(0.6, 0.62, 0.66))
			lamp(c + Vector3(s * 150, y, 0), Color(0.3, 1.0, 0.4), 18.0, 0.7)


## the two habitat rings, as their own nodes: they turn in opposite directions (step)
func _rings() -> void:
	for ri in 2:
		var r := 670.0 if ri == 0 else 550.0
		var y := 260.0 if ri == 0 else 120.0
		var kit := MeshKit.new()
		var n := 48
		for i in n:
			var a0 := TAU * i / n
			var a1 := TAU * (i + 1) / n
			var p0 := Vector3(cos(a0) * r, 0, sin(a0) * r)
			var p1 := Vector3(cos(a1) * r, 0, sin(a1) * r)
			var mid := (p0 + p1) * 0.5
			kit.use("hull")
			kit.kind = 0.0
			kit.seed = G.hf(i * 1.7 + ri)
			var t := 0.86 + 0.1 * G.hf(i * 3.1 + ri)
			kit.tint = Color(0.88 * t, 0.86 * t, 0.8 * t)
			var o0 := p0.normalized() * 45.0
			var o1 := p1.normalized() * 45.0
			var h := Vector3(0, 32, 0)
			# outer, inner, top and bottom faces of the ring's box section
			kit.quad(s2g(p0 + o0 - h), s2g(p1 + o1 - h), s2g(p1 + o1 + h), s2g(p0 + o0 + h), s2g(mid.normalized()), Vector2(0, 0), Vector2(70, 0), Vector2(70, 64), Vector2(0, 64))
			kit.quad(s2g(p0 - o0 - h), s2g(p1 - o1 - h), s2g(p1 - o1 + h), s2g(p0 - o0 + h), s2g(-mid.normalized()), Vector2(0, 0), Vector2(70, 0), Vector2(70, 64), Vector2(0, 64))
			kit.quad(s2g(p0 - o0 + h), s2g(p1 - o1 + h), s2g(p1 + o1 + h), s2g(p0 + o0 + h), Vector3(0, -1, 0), Vector2(0, 0), Vector2(70, 0), Vector2(70, 90), Vector2(0, 90))
			kit.quad(s2g(p0 - o0 - h), s2g(p1 - o1 - h), s2g(p1 + o1 - h), s2g(p0 + o0 - h), Vector3(0, 1, 0), Vector2(0, 0), Vector2(70, 0), Vector2(70, 90), Vector2(0, 90))
			# the habitat windows: a lit band round the outside
			var w0 := p0 + o0 * 1.02
			var w1 := p1 + o1 * 1.02
			lit(kit, w0 + Vector3(0, -10, 0), w1 + Vector3(0, -10, 0), w1 + Vector3(0, 12, 0), w0 + Vector3(0, 12, 0), mid.normalized(),
				Color(1.0, 0.86, 0.62), 6.0)
		for k in 6:                                # spokes to the spire
			var a := TAU * k / 6.0 + ri * 0.5
			var p := Vector3(cos(a), 0, sin(a))
			bar(kit, p * 80.0, p * (r - 40.0), 26.0, Color(0.6, 0.63, 0.68))
		var node := _add(kit.commit({"hull": th.hull_mat, "glow": glow_mat}), Transform3D(Basis.IDENTITY, CROWN + Vector3(0, y, 0)))
		rings.append(node)


# ---------------------------------------------------------------- 9 the depot and 10 the fighter works
func _depot(kit: MeshKit) -> void:
	var c := Vector3(-900, 0, 1480)
	for e in [[Vector3(-1540, 0, 880), Vector3(-260, 0, 880)], [Vector3(-1540, 0, 2080), Vector3(-260, 0, 2080)],
			[Vector3(-1540, 0, 880), Vector3(-1540, 0, 2080)], [Vector3(-260, 0, 880), Vector3(-260, 0, 2080)]]:
		var a: Vector3 = e[0]
		var b: Vector3 = e[1]
		box(kit, (a + b) * 0.5 + Vector3(0, -40, 0), Vector3(maxf(absf(b.x - a.x), 30), 120, maxf(absf(b.z - a.z), 30)), Color(0.55, 0.55, 0.52), Vector2(60, 20))
	for i in 3:                                    # fuel spheres
		for j in 2:
			var p := Vector3(-1300 + i * 420, 0, 1720 - j * 400 + 200)
			var mi := MeshInstance3D.new()
			var sm := SphereMesh.new()
			sm.radius = 150.0
			sm.height = 300.0
			sm.radial_segments = 24
			sm.rings = 12
			mi.mesh = sm
			var mat := StandardMaterial3D.new()
			mat.albedo_color = Color(0.86, 0.84, 0.78)
			mat.roughness = 0.6
			mi.material_override = mat
			mi.position = p
			yard.add_child(mi)
			lit(kit, p + Vector3(-152, -12, 0), p + Vector3(-152, -12, 1), p + Vector3(-152, 12, 1), p + Vector3(-152, 12, 0), Vector3(-1, 0, 0), Color(1, 0.5, 0.15))
			lamp(p + Vector3(0, 160, 0), Color(1.0, 0.6, 0.2), 16.0)
	for k in 5:                                    # magazines: armoured boxes with hazard tops
		var p := c + Vector3(-500 + k * 260, -60, -500)
		box(kit, p, Vector3(200, 110, 140), Color(0.45, 0.46, 0.42), Vector2(40, 20))
		lit(kit, p + Vector3(-100, 56, -70), p + Vector3(100, 56, -70), p + Vector3(100, 56, -40), p + Vector3(-100, 56, -40), Vector3(0, 1, 0), Color(0.85, 0.65, 0.2), 5.0)
	bar(kit, CROWN + Vector3(0, -60, 180), Vector3(-840, -60, 880), 40.0, Color(0.6, 0.63, 0.68))


func _fighter_works(kit: MeshKit) -> void:
	box(kit, Vector3(-1000, 0, -1500), Vector3(1360, 200, 840), Color(0.66, 0.68, 0.72), Vector2(70, 24))
	for r in 2:
		windows(kit, Vector3(-1660, 20 + r * 50, -1919), Vector3(-340, 20 + r * 50, -1919), 12.0, Vector3(0, 0, -1))
	for k in 5:                                    # five launch rails, green when a fighter can go
		var x := -1560.0 + k * 280.0
		lit(kit, Vector3(x - 50, -60, -1921), Vector3(x + 50, -60, -1921), Vector3(x + 50, 20, -1921), Vector3(x - 50, 20, -1921),
			Vector3(0, 0, -1), Color(0.85, 0.65, 0.2), 5.0)
		bar(kit, Vector3(x, -40, -1920), Vector3(x, -40, -2680), 14.0, Color(0.6, 0.62, 0.66))
		lamp(Vector3(x, -10, -2680), Color(0.3, 1.0, 0.4), 16.0, 1.0)
	bar(kit, CROWN + Vector3(0, -60, -180), Vector3(-840, -60, -1080), 40.0, Color(0.6, 0.63, 0.68))


# ---------------------------------------------------------------- 5 the outfitting quay, 11 the service berths
func _quays(kit: MeshKit) -> void:
	var ivory := Color(0.9, 0.88, 0.82)
	box(kit, Vector3(830, 0, 1210), Vector3(180, 110, 2240), ivory, Vector2(60, 20))         # the quay
	for k in 5:                                    # umbilical towers and their booms
		var z := 440.0 + k * 400.0
		box(kit, Vector3(830, 180, z), Vector3(50, 260, 50), Color(0.86, 0.84, 0.78), Vector2(20, 30))
		bar(kit, Vector3(830, 280, z), Vector3(660, 160, z), 10.0, Color(0.86, 0.84, 0.78))
		if k > 1:
			bar(kit, Vector3(830, 280, z), Vector3(1050, 110, z), 10.0, Color(0.86, 0.84, 0.78))
		lamp(Vector3(830, 320, z), Color(1.0, 0.7, 0.3), 14.0, 1.1)
	for px in [330.0, 1570.0]:                     # the two piers of the capital service berth
		box(kit, Vector3(px, 0, -1485), Vector3(180, 110, 2790), ivory, Vector2(60, 20))
		for k in 6:
			var z := -440.0 - k * 440.0
			var tx: float = px + (240.0 if px < 900.0 else -240.0)
			bar(kit, Vector3(px, 50, z), Vector3(tx, 20, z - 80.0), 16.0, Color(0.85, 0.7, 0.2))
			lamp(Vector3(px, 80, z), Color(0.3, 1.0, 0.4), 22.0)
		windows(kit, Vector3(px + (91.0 if px < 900.0 else -91.0), 20, -300), Vector3(px + (91.0 if px < 900.0 else -91.0), 20, -2700), 14.0,
			Vector3(1.0 if px < 900.0 else -1.0, 0, 0))
	for k in 8:                                    # the berth's own lights, green: a ship is welcome
		lamp(BERTH + Vector3(-380 + (k % 2) * 760, 120, -1100 + (k / 2) * 700), Color(0.3, 1.0, 0.4), 28.0, 0.6)


# ---------------------------------------------------------------- 12 the shield pillars
func _pillars(kit: MeshKit) -> void:
	var steel := Color(0.62, 0.65, 0.7)
	for g in GENS:
		box(kit, g, Vector3(160, 1700, 160), steel, Vector2(40, 40))
		for k in 4:                                # emitter rings
			var y := -600.0 + k * 400.0
			box(kit, g + Vector3(0, y, 0), Vector3(380, 40, 380), Color(0.7, 0.74, 0.8), Vector2(40, 20))
			for s in [-1.0, 1.0]:
				lit(kit, g + Vector3(-190, y - 8, s * 191), g + Vector3(190, y - 8, s * 191), g + Vector3(190, y + 8, s * 191),
					g + Vector3(-190, y + 8, s * 191), Vector3(0, 0, s), Color(0.45, 0.75, 1.0))
		lamp(g + Vector3(0, 900, 0), Color(0.6, 0.85, 1.0), 70.0)
		lamp(g + Vector3(0, -900, 0), Color(0.45, 0.75, 1.0), 50.0)
		lamp(g, Color(0.6, 0.85, 1.0), 40.0)


# ---------------------------------------------------------------- the test range, outside the shield
func _test_range(kit: MeshKit) -> void:
	box(kit, RANGE_C + Vector3(1500, 0, 0), Vector3(120, 900, 120), Color(0.55, 0.57, 0.6), Vector2(40, 40))   # the gunnery tower
	box(kit, RANGE_C + Vector3(1500, 470, 0), Vector3(260, 60, 260), Color(0.6, 0.62, 0.66), Vector2(40, 20))
	lamp(RANGE_C + Vector3(1500, 520, 0), Color(1, 0.25, 0.2), 30.0, 0.8)
	for k in 8:
		var a := TAU * k / 8.0
		var p := RANGE_C + Vector3(cos(a) * 1240.0, 60.0 - (k % 2) * 120.0, sin(a) * 1240.0)
		blk(kit, p, Vector3(24, 24, 24), Color(0.8, 0.3, 0.25))
		lamp(p, Color(1, 0.25, 0.2), 22.0, 1.0)


# ---------------------------------------------------------------- 7 the Forge
func _forge(kit: MeshKit) -> void:
	var x0 := FORGE_X.x
	var x1 := FORGE_X.y
	var xm := (x0 + x1) * 0.5
	var L := x1 - x0
	var wy := (FORGE_TOP + FORGE_FLOOR) * 0.5
	var wh := FORGE_TOP - FORGE_FLOOR
	var steel := Color(0.6, 0.63, 0.68)
	for s in [-1.0, 1.0]:
		var zc: float = s * (FORGE_W + FORGE_WALL * 0.5)
		box(kit, Vector3(xm, wy, zc), Vector3(L, wh, FORGE_WALL), steel, Vector2(110, 40))
		for r in 4:                                # four decks of crew galleries in the inner face
			windows(kit, Vector3(x0 + 120, FORGE_FLOOR + 180 + r * 190, s * FORGE_W), Vector3(x1 - 120, FORGE_FLOOR + 180 + r * 190, s * FORGE_W),
				14.0, Vector3(0, 0, -s))
		windows(kit, Vector3(x1 - 120, 120, s * (FORGE_W + FORGE_WALL)), Vector3(x0 + 120, 120, s * (FORGE_W + FORGE_WALL)), 18.0,
			Vector3(0, 0, s))
		box(kit, Vector3(xm, FORGE_TOP + 30, s * (FORGE_W + 60.0)), Vector3(L - 200, 60, 100), Color(0.5, 0.52, 0.56), Vector2(80, 20))  # roof shutters, stowed
		kit.use("strip")                          # a light line along the wall top
		kit.kind = 1.0
		kit.tint = Color(1, 1, 1)
		var zt: float = s * (FORGE_W + FORGE_WALL - 20.0)
		kit.quad(s2g(Vector3(x0, FORGE_TOP + 1, zt - 4)), s2g(Vector3(x1, FORGE_TOP + 1, zt - 4)), s2g(Vector3(x1, FORGE_TOP + 1, zt + 4)),
			s2g(Vector3(x0, FORGE_TOP + 1, zt + 4)), Vector3(0, -1, 0), Vector2(x0, 0), Vector2(x1, 0), Vector2(x1, 1), Vector2(x0, 1))
		kit.kind = 0.0
		for k in 12:                               # construction arms reaching in from the wall
			var u := x0 + 400.0 + k * 600.0
			var a := Vector3(u, 80, s * FORGE_W)
			var b := Vector3(u + 140, 220, s * (FORGE_W - 220.0))
			var c := Vector3(u + 80, 260, s * (FORGE_W - 330.0))
			bar(kit, a, b, 22.0, Color(0.88, 0.72, 0.24))
			bar(kit, b, c, 16.0, Color(0.88, 0.72, 0.24))
			blk(kit, a, Vector3(60, 60, 30), Color(0.5, 0.52, 0.56))
			lamp(c, Color(1.0, 0.7, 0.3), 14.0, 2.0)
			var a2 := Vector3(u + 300, -200, s * FORGE_W)
			var b2 := Vector3(u + 420, -260, s * (FORGE_W - 200.0))
			var c2 := Vector3(u + 360, -230, s * (FORGE_W - 300.0))
			bar(kit, a2, b2, 18.0, Color(0.88, 0.72, 0.24))
			bar(kit, b2, c2, 14.0, Color(0.88, 0.72, 0.24))
		for k in 24:                               # floodlights along the top inner edge, red warning lamps below
			var fx: float = lerpf(x0 + 100.0, x1 - 100.0, k / 23.0)
			lamp(Vector3(fx, FORGE_TOP + 12.0, s * FORGE_W), Color(1.0, 0.95, 0.85), 26.0)
			if k % 4 == 0:
				lamp(Vector3(fx, FORGE_FLOOR + 20.0, s * FORGE_W), Color(1, 0.3, 0.2), 20.0, 0.7)
	box(kit, Vector3(xm, FORGE_FLOOR - 20, 0), Vector3(L, 40, FORGE_W * 2.0), Color(0.42, 0.44, 0.48), Vector2(140, 60))   # the floor
	# the Forge Head: control and power at the west end
	box(kit, Vector3(x0 - 230, 0, 0), Vector3(460, 1120, FORGE_W * 2.0 + FORGE_WALL * 2.0 + 80.0), Color(0.92, 0.88, 0.8), Vector2(60, 30))
	for r in 5:
		windows(kit, Vector3(x0 + 1, -360 + r * 170, -700), Vector3(x0 + 1, -360 + r * 170, 700), 20.0, Vector3(1, 0, 0), Color(1.0, 0.85, 0.6))
		windows(kit, Vector3(x0 - 461, -360 + r * 170, 700), Vector3(x0 - 461, -360 + r * 170, -700), 20.0, Vector3(-1, 0, 0), Color(1.0, 0.85, 0.6))
	for k in 6:
		lamp(Vector3(x0 - 470, -400 + k * 170, 0), Color(1.0, 0.85, 0.55), 24.0)
	lamp(Vector3(x0 - 230, 600, 0), Color(1, 0.25, 0.2), 30.0, 0.7)


## the gate's two leaves, and the four gantries rolling along the wall tops (their own nodes, so they can move)
func _gate_and_gantries() -> void:
	for s in [-1.0, 1.0]:                          # the gate's two leaves (built one each: no mirrored transforms)
		var kit := MeshKit.new()
		box(kit, Vector3(0, (FORGE_TOP + FORGE_FLOOR) * 0.5, s * (FORGE_W * 0.5 + 40.0)), Vector3(200, FORGE_TOP - FORGE_FLOOR, FORGE_W + 80.0),
			Color(0.85, 0.45, 0.18), Vector2(40, 40))
		for k in 3:
			lit(kit, Vector3(101, FORGE_FLOOR + 40 + k * 320, s * 80.0), Vector3(101, FORGE_FLOOR + 40 + k * 320, s * FORGE_W),
				Vector3(101, FORGE_FLOOR + 70 + k * 320, s * FORGE_W), Vector3(101, FORGE_FLOOR + 70 + k * 320, s * 80.0), Vector3(1, 0, 0),
				Color(0.85, 0.65, 0.2), 5.0)
		var mi := _add(kit.commit({"hull": th.hull_mat, "glow": glow_mat}), Transform3D(Basis.IDENTITY, Vector3(FORGE_X.y + 100.0, 0, 0)))
		gate.append(mi)
	var kit := MeshKit.new()
	lamp(Vector3(FORGE_X.y + 210.0, FORGE_TOP, 0), Color(1, 0.6, 0.2), 40.0, 0.5)
	kit = MeshKit.new()
	box(kit, Vector3(0, FORGE_TOP + 90, 0), Vector3(140, 120, FORGE_W * 2.0 + FORGE_WALL * 2.0 + 60.0), Color(0.92, 0.76, 0.26), Vector2(40, 30))
	for s in [-1.0, 1.0]:
		box(kit, Vector3(0, FORGE_TOP + 20, s * (FORGE_W + FORGE_WALL * 0.5)), Vector3(180, 40, 200), Color(0.6, 0.63, 0.68), Vector2(40, 20))
	box(kit, Vector3(0, FORGE_TOP - 10, 0), Vector3(80, 80, 120), Color(0.55, 0.57, 0.6), Vector2(30, 20))       # the trolley
	bar(kit, Vector3(0, FORGE_TOP - 50, 0), Vector3(0, 380, 0), 6.0, Color(0.3, 0.3, 0.32))                         # its hook line
	lit(kit, Vector3(-71, FORGE_TOP + 40, -900), Vector3(-71, FORGE_TOP + 40, 900), Vector3(-71, FORGE_TOP + 60, 900), Vector3(-71, FORGE_TOP + 60, -900),
		Vector3(-1, 0, 0), Color(0.85, 0.65, 0.2), 5.0)
	var gm := kit.commit({"hull": th.hull_mat, "glow": glow_mat})
	for gx in GANTRY_X:
		gantries.append(_add(gm, Transform3D(Basis.IDENTITY, Vector3(gx, 0, 0))))
		for s in [-1.0, 1.0]:
			lamp(Vector3(gx, FORGE_TOP + 160, s * 900.0), Color(1.0, 0.7, 0.3), 18.0, 1.6)


# ================================================================= the Prometheus in the Forge, stage by stage
## 1 keel and spine laid, 2 every rib up, 3 stern and engines in, 4 midships plated, 5 the Acropolis up, 6 prow and
## collars + the first 3 Titans, 7 painted + all 12 Titans, 8 lights on (90%), 9 finished (she is the real ship now)
func set_stage(n: int) -> void:
	if n == stage:
		return
	stage = n
	if prom_node != null:
		prom_node.queue_free()
	for l in _stage_lamps:
		th.lamps.erase(l)
	_stage_lamps.clear()
	prom_node = Node3D.new()
	prom_node.name = "PrometheusStage%d" % n
	prom_node.transform = Transform3D(Basis(Vector3.UP, PI / 2).scaled(Vector3.ONE * PROM_K), Vector3(PROM_X, 0, 0))
	yard.add_child(prom_node)
	if n >= 9:
		prom_node.visible = false                # she is G.prom now
		return
	var P = G.prom
	var pb = P.builder
	var cut_km: float = [0.0, -1.0, -1.0, 6.0, 24.0, 24.0, 99.0, 99.0, 99.0][n]
	var cut_z: float = (cut_km - 17.25) * PromBuild.K
	# the skeleton where she is not plated yet: keel, spine and ribs (sketch space in her own frame)
	var kit := MeshKit.new()
	kit.use("hull")
	var rib_from: float = cut_z if cut_km > 0.0 else pb.stern_z()
	if n <= 5:
		kit.paint(84, 88, 96)
		HB.bar(kit, Vector3(0, 30, pb.stern_z()), Vector3(0, 30, pb.bow_z()), 10.0, 6.0)          # the keel
		HB.bar(kit, Vector3(0, -44, pb.stern_z() + 160.0), Vector3(0, -44, pb.bow_z() - 20.0), 14.0, 8.0)   # the spine
		kit.paint(118, 112, 100)
		if n == 1:
			ribs(kit, pb.hull_t, pb.stern_z(), pb.stern_z() + 120.0, 24.0, 2.2)
		else:
			ribs(kit, pb.hull_t, rib_from, pb.bow_z(), 22.0, 2.0)
			stringers(kit, pb.hull_t, rib_from, pb.bow_z(), 22.0, 1.6, [1, 2, 3, 4, 5, 6, 7, 8])
		var sk := MeshInstance3D.new()
		sk.mesh = kit.commit({"hull": th.hull_mat})
		prom_node.add_child(sk)
		for k in (8 if n == 1 else 24):          # welders all along the work
			var z: float = randf_range(rib_from, pb.bow_z()) if n > 1 else randf_range(pb.stern_z(), pb.bow_z())
			var s: Array = section_of(pb.hull_t, z)
			var c: Vector2 = s[randi() % 8 + 1]
			weld(Vector3(PROM_X + z * PROM_K, -c.y * PROM_K, -c.x * PROM_K))
	var kb := MeshKit.new()                       # keel blocks she rests on, between the Titans' cradles
	for z in [-460.0, -400.0, 300.0, 380.0, 450.0]:
		kb.use("hull")
		kb.tint = Color(0.75, 0.6, 0.25)
		kb.kind = 2.0
		kb.push()
		kb.translate(0, (pb.hp(7, z) + 74.3) * 0.5, z)
		kb.box(30.0, 74.3 - pb.hp(7, z), 14.0, 24)
		kb.pop()
	var kbm := MeshInstance3D.new()
	kbm.mesh = kb.commit({"hull": th.hull_mat})
	prom_node.add_child(kbm)
	if n >= 3:                                    # her plated hull: the real mesh, cut where the plating has got to
		var hb = PromBuild.new(P)
		hb.stage = n
		var hk := MeshKit.new()
		hb.build_stage(hk, n)
		var mats: Dictionary
		if n <= 6:
			mats = {"hull": primer, "window": _dark(P.mat_window), "engine": _dark(P.mat_engine), "strip": _dark(P.mat_strip),
				"gunring": P.mat_ring.duplicate(), "bore": P.mat_bore.duplicate(), "gun": P.mat_gun, "bayin": _dark(P.mat_bayin),
				"field": _dark(P.mat_field)}
		else:
			var lit_k := 1.0 if n >= 8 else 0.0
			mats = {"hull": P.mat_hull.duplicate(), "window": P.mat_window.duplicate(), "engine": _dark(P.mat_engine),
				"strip": P.mat_strip.duplicate(), "gunring": P.mat_ring.duplicate(), "bore": P.mat_bore.duplicate(), "gun": P.mat_gun,
				"bayin": P.mat_bayin.duplicate(), "field": P.mat_field.duplicate()}
			for k in ["hull", "window", "bayin", "field"]:
				(mats[k] as ShaderMaterial).set_shader_parameter("lights", lit_k)
			(mats["strip"] as ShaderMaterial).set_shader_parameter("power", lit_k)
			(mats["gunring"] as ShaderMaterial).set_shader_parameter("charge", 0.25 if n >= 7 else 0.0)
		var mi := MeshInstance3D.new()
		mi.mesh = hk.commit(mats)
		prom_node.add_child(mi)
		if cut_km < 90.0:
			mi.set_instance_shader_parameter("cut_side", -1.0)
			mi.set_instance_shader_parameter("cut_z", cut_z)
			mi.set_instance_shader_parameter("ember", 0.0)
		mi.set_instance_shader_parameter("accent", P.accent)
		if n <= 6:
			for k in 16:
				var z: float = randf_range(pb.stern_z(), minf(cut_z, pb.bow_z()))
				var s: Array = section_of(pb.hull_t, z)
				var c: Vector2 = s[randi() % 8 + 1]
				weld(Vector3(PROM_X + z * PROM_K, -c.y * PROM_K, -c.x * PROM_K))
	_stage_titans(n)
	# the gantries carry a hull block over the work while she is still being plated
	for g in gantries:
		var blkn: Node3D = g.get_node_or_null("Block")
		if blkn != null:
			blkn.queue_free()
		if n >= 2 and n <= 6:
			var bk := MeshKit.new()
			box(bk, Vector3(0, 300, 0), Vector3(160, 90, 260), Color(0.52, 0.57, 0.5), Vector2(40, 20))
			var bmi := MeshInstance3D.new()
			bmi.name = "Block"
			bmi.mesh = bk.commit({"hull": primer})
			g.add_child(bmi)


## a copy of a material with its lights off
func _dark(m: ShaderMaterial) -> ShaderMaterial:
	var d := m.duplicate() as ShaderMaterial
	d.set_shader_parameter("lights", 0.0)
	d.set_shader_parameter("power", 0.0)
	return d


## the Titans in their cradles under her (stage 6: three, 7 on: all twelve), fins in their slots
func _stage_titans(n: int) -> void:
	var count := 0 if n < 6 else (3 if n == 6 else 12)
	if count == 0:
		return
	var ms: Array = G.titans.meshes if G.titans != null and not G.titans.meshes.is_empty() else TitanBuild.meshes(TitanBuild.materials())
	var slots: Array = G.prom.builder.titan_slots()
	var kit := MeshKit.new()
	for i in count:
		var tn := TitanBuild.make(ms, i, 0.0)
		tn.position = slots[i][0]
		tn.scale = Vector3.ONE / PROM_K
		prom_node.add_child(tn)
		# its cradle: two yellow pylons from the floor up to its keel (in her frame: sketch space, scaled by 7)
		var p: Vector3 = slots[i][0]
		var floor_y := -(FORGE_FLOOR / PROM_K)        # the Forge floor in her sketch space (y down)
		for dz in [-22.0, 22.0]:
			kit.use("hull")
			kit.tint = Color(0.88, 0.72, 0.24)
			kit.kind = 2.0
			kit.push()
			kit.translate(p.x, (-p.y + 9.0 + floor_y) * 0.5, p.z + dz)
			kit.box(4.0, floor_y - (-p.y + 9.0), 6.0, 24)
			kit.pop()
	var cm := MeshInstance3D.new()
	cm.mesh = kit.commit({"hull": th.hull_mat})
	prom_node.add_child(cm)


# ================================================================= ships in the slipways and at the quays
func _ships() -> void:
	var cm: Mesh = G.meridian.hull_mi.mesh
	var dm: Mesh = G.dd_proto.hull_mi.mesh
	var ct: Array = G.meridian.builder.hull_t
	var dt: Array = G.dd_proto.builder.hull_t
	var kit := MeshKit.new()
	kit.use("hull")
	# north row: cruisers. Slip 1 has her blocks going in, slip 2 her engines, slip 3 her turrets.
	for i in 3:
		var t := _slip_t(1, i, 34.0)
		match i:
			0:
				var mi := _add(cm, t, primer)
				mi.set_instance_shader_parameter("cut_side", -1.0)
				mi.set_instance_shader_parameter("cut_z", 60.0)
				mi.set_instance_shader_parameter("ember", 0.0)
				_in_ship(kit, t)
				kit.paint(118, 112, 100)
				ribs(kit, ct, 60.0, 530.0, 45.0, 5.0)
				stringers(kit, ct, 60.0, 530.0, 45.0, 4.0, [1, 2, 3, 4, 5, 6, 7, 8])
				kit.pop()
				for k in 4:
					weld(t * s2g(Vector3(randf_range(-100, 100), randf_range(-60, 60), randf_range(40, 120))))
			1:
				var mi := _add(cm, t)
				_own_mats(mi, G.meridian, [G.meridian.mat_hull, G.meridian.mat_window, G.meridian.mat_strip])
				for k in 3:
					weld(t * s2g(Vector3(randf_range(-60, 60), randf_range(-40, 40), -470)))
			2:
				var fit: Node3D = G.support.templates[0].duplicate()
				fit.transform = t
				yard.add_child(fit)
				_tint(fit, cm, Vector4(0.10, 0.58, 0.48, 0.9))
				for k in 3:
					weld(t * s2g(Vector3(randf_range(-80, 80), -80, randf_range(-300, 300))))
	# south row: destroyers. Slip 4 a new keel, slip 5 one under repair, slip 6 one finished.
	for i in 3:
		var t := _slip_t(-1, i, 10.0)
		match i:
			0:
				_in_ship(kit, t)
				kit.paint(84, 88, 96)
				HB.bar(kit, Vector3(0, 30, -250), Vector3(0, 30, 260), 20.0, 12.0)
				kit.paint(118, 112, 100)
				ribs(kit, dt, -250.0, 60.0, 25.0, 3.0)
				stringers(kit, dt, -250.0, 60.0, 25.0, 2.5, [2, 3, 6, 7])
				kit.pop()
				for k in 3:
					weld(t * s2g(Vector3(randf_range(-40, 40), randf_range(-30, 30), randf_range(-240, 40))))
			1:
				var rep := _add(dm, t, scorched)
				rep.set_instance_shader_parameter("cut_side", -1.0)
				rep.set_instance_shader_parameter("cut_z", 60.0)
				rep.set_instance_shader_parameter("ember", 0.25)
				var bow := _add(dm, t * Transform3D(Basis(Vector3.UP, 0.05), Vector3(14, 0, 90)))
				_own_mats(bow, G.dd_proto, [])
				bow.set_instance_shader_parameter("cut_side", 1.0)
				bow.set_instance_shader_parameter("cut_z", 60.0)
				bow.set_instance_shader_parameter("ember", 0.0)
				for k in 6:
					weld(t * Vector3(randf_range(-45, 45), randf_range(-30, 35), randf_range(55, 75)))
				th.fires.append([world(t * Vector3(30, 10, -120)), 16.0])
			2:
				var dd: Node3D = G.support.templates[1].duplicate()
				dd.transform = t
				yard.add_child(dd)
				_tint(dd, dm, Vector4(0.66, 0.10, 0.07, 0.9))
	# the quay: ESV VESPER, finished and moored, her lights on, and a destroyer beside her
	var tmpl: Node3D = G.support.templates[0]
	var ves: Node3D = tmpl.duplicate()
	ves.transform = Transform3D(Basis.IDENTITY, PIER)
	yard.add_child(ves)
	_tint(ves, cm, Vector4(0.55, 0.12, 0.40, 0.9))
	var d2: Node3D = G.support.templates[1].duplicate()
	d2.transform = Transform3D(Basis.IDENTITY, Vector3(1110, 0, 1440))
	yard.add_child(d2)
	_tint(d2, dm, Vector4(0.72, 0.42, 0.06, 0.9))
	_add(kit.commit({"hull": th.hull_mat}), Transform3D.IDENTITY)


## a slipway's transform for a ship model (its middle model_mid along its own z): bow out to the north / south
func _slip_t(row: int, i: int, model_mid: float) -> Transform3D:
	var x: float = SLIP_X[i]
	var zc := 830.0 if row > 0 else -830.0
	if row > 0:
		return Transform3D(Basis.IDENTITY, Vector3(x, 0, zc - model_mid))
	return Transform3D(Basis(Vector3.UP, PI), Vector3(x, 0, zc + model_mid))


## a copied hull uses the support fleet's copies of its model ship's materials (so it never shows that ship's
## damage), and primer where `bare` says
func _own_mats(mi: MeshInstance3D, model, bare: Array) -> void:
	var map: Dictionary = G.support.maps[model]
	for si in mi.mesh.get_surface_count():
		var sm := mi.mesh.surface_get_material(si)
		if sm in bare:
			mi.set_surface_override_material(si, primer)
		elif map.has(sm):
			mi.set_surface_override_material(si, map[sm])


## set the kit to a ship's frame (sketch space): the caller pops it
func _in_ship(kit: MeshKit, t: Transform3D) -> void:
	kit.push()
	kit.translate(t.origin.x, -t.origin.y, t.origin.z)
	var e := t.basis.get_euler()
	kit.rotate_y(e.y)


func _tint(n: Node3D, hull_mesh: Mesh, accent: Vector4) -> void:
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		if (mi as MeshInstance3D).mesh == hull_mesh:
			(mi as MeshInstance3D).set_instance_shader_parameter("accent", accent)


# ---------------------------------------------------------------- 13 the Aegis platforms (their guns: stations.gd)
func _platforms() -> void:
	var kit := MeshKit.new()
	kit.use("hull")
	kit.paint(160, 164, 172)
	kit.push()
	kit.translate(0, 0, -25)
	kit.cyl(150, 150, 50, 6)                      # the hexagonal deck (lying flat: its axis along y below)
	kit.pop()
	var deck := kit.commit({"hull": th.hull_mat})
	kit = MeshKit.new()
	kit.use("hull")
	kit.paint(140, 144, 152)
	HB.blk(kit, 0, -40, 0, 90, 80, 90, 2.0)       # the armoured block in the middle
	HB.bar(kit, Vector3(0, -80, 0), Vector3(0, -260, 0), 8.0)        # its sensor mast
	HB.blk(kit, 0, -250, 0, 40, 12, 40, 3.0)
	for side in [-1.0, 1.0]:                      # gun rings
		kit.push()
		kit.translate(side * 95.0, -12, 0)
		kit.rotate_x(-PI / 2)
		kit.cyl(40, 40, 14, 16)
		kit.pop()
	var block := kit.commit({"hull": th.hull_mat})
	kit = MeshKit.new()
	kit.use("hull")
	kit.paint(130, 134, 142)
	HB.blk(kit, 0, -20, 0, 60, 34, 66, 2.0)       # a heavy twin turret, pointing +z
	for k in [-1.0, 1.0]:
		HB.bar(kit, Vector3(k * 14.0, -22, 20), Vector3(k * 14.0, -22, 150), 9.0)
		HB.bar(kit, Vector3(k * 14.0, -22, 140), Vector3(k * 14.0, -22, 158), 13.0)
	var turret := kit.commit({"hull": th.hull_mat})
	for k in 6:
		var a := TAU * k / 6.0
		var p := SHIELD_C + Vector3(cos(a) * (SHIELD_R.x + 700.0), 350.0 if k % 2 == 0 else -350.0, sin(a) * (SHIELD_R.z + 520.0))
		var base := Transform3D(Basis(Vector3.RIGHT, PI / 2), p)
		_add(deck, base)
		_add(block, Transform3D(Basis.IDENTITY, p))
		var guns: Array = []
		for side in [-1.0, 1.0]:
			var tn := _add(turret, Transform3D(Basis.IDENTITY, p + Vector3(side * 95.0, 0, 0)))
			guns.append(tn)
		platforms.append([p, guns, [0.0, 0.0]])
		lamp(p + Vector3(0, 262, 0), Color(1, 0.22, 0.18), 30.0, 0.8)
		lamp(p + Vector3(150, 0, 0), Color(0.3, 1.0, 0.4), 18.0)
		lamp(p + Vector3(-150, 0, 0), Color(1, 0.3, 0.2), 18.0)


## the world position of a platform's gun and its yaw in world space, for stations.gd
func gun_world(pi: int, gi: int) -> Vector3:
	var pl: Array = platforms[pi]
	var tn: MeshInstance3D = pl[1][gi]
	return world(tn.position + Vector3(0, 22, 0))


func aim_gun(pi: int, gi: int, at_world: Vector3) -> void:
	var pl: Array = platforms[pi]
	var tn: MeshInstance3D = pl[1][gi]
	var d: Vector3 = B.inverse() * (at_world - world(tn.position))
	var want := atan2(d.x, d.z)
	pl[2][gi] = lerp_angle(pl[2][gi], want, 0.08)
	tn.rotation = Vector3(0, pl[2][gi], 0)


# ---------------------------------------------------------------- traffic: lit lanes in and out
func _lanes() -> void:
	var lanes := [[[Vector3(-12000, 600, 3800), Vector3(-10400, 400, 1800), Vector3(-9300, 200, 1300)], Color(1.0, 0.7, 0.3)],
		[[Vector3(2000, 500, 4200), Vector3(900, 300, 2500)], Color(0.3, 1.0, 0.4)],
		[[Vector3(-4200, 200, 1660), Vector3(-4200, 300, 2400), Vector3(-8000, 400, 2700), Vector3(-10800, 300, 1200)], Color(0.5, 0.8, 1.0)],
		[[Vector3(9700, 0, 0), Vector3(12000, 0, 0)], Color(0.5, 0.8, 1.0)],
		[[Vector3(860, 0, -2900), Vector3(860, 0, -4100)], Color(0.3, 1.0, 0.4)]]
	for ln in lanes:
		var pts: Array = ln[0]
		for i in pts.size() - 1:
			var a: Vector3 = pts[i]
			var b: Vector3 = pts[i + 1]
			var n := maxi(1, int(a.distance_to(b) / 260.0))
			for k in n:
				lamp(a.lerp(b, float(k) / n), ln[1], 12.0, 0.9)


# ---------------------------------------------------------------- tugs, rail cars and test fighters, moved every frame
func _movers() -> void:
	var kit := MeshKit.new()
	kit.use("hull")
	kit.paint(200, 170, 70)
	HB.blk(kit, 0, 0, 0, 22, 14, 38, 2.0)         # a tug: a stubby block with two engines and a grapple
	kit.paint(120, 124, 132)
	for k in [-1.0, 1.0]:
		kit.push()
		kit.translate(k * 13.0, 0, -24)
		kit.cyl(5, 6, 8, 8)
		kit.pop()
	HB.bar(kit, Vector3(0, 6, 19), Vector3(0, 6, 34), 3.0)
	var tug := kit.commit({"hull": th.hull_mat})
	var routes := [[Vector3(-8800, 120, -600), Vector3(-7900, 160, -1300)], [Vector3(-6100, 200, 1200), Vector3(-4200, 260, 1500)],
		[Vector3(-6100, 200, -1200), Vector3(-3100, 260, -1600)], [Vector3(-2000, 300, 1700), Vector3(560, 260, 2300)],
		[Vector3(-1200, 120, 900), Vector3(-400, 400, 300)], [Vector3(330, 200, -400), Vector3(1570, 200, -2600)],
		[Vector3(2100, 600, 600), Vector3(8800, 600, -500)], [Vector3(2400, 560, -600), Vector3(9000, 560, 500)],
		[Vector3(-800, 1300, 600), Vector3(2000, 700, 3200)], [Vector3(-9600, 300, 1700), Vector3(-8200, 400, 2400)]]
	for r in routes:
		_paths.append([r[0], r[1], randf_range(40.0, 75.0), randf() * TAU, 0])
	for k in 4:                                   # rail cars carrying blocks along the main line
		_paths.append([Vector3(-6000, 70, 0), Vector3(1700, 70, 0), 90.0, k * TAU / 4.0, 0])
	movers = MultiMesh.new()
	movers.transform_format = MultiMesh.TRANSFORM_3D
	movers.mesh = tug
	movers.instance_count = 14
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = movers
	mmi.visibility_range_end = 120000.0
	mmi.extra_cull_margin = 20000.0
	yard.add_child(mmi)
	for k in 4:                                   # Kestrels on the test range, flying a loop round the buoys
		_paths.append([RANGE_C, Vector3(1300.0 - k * 60.0, 200.0 + k * 40.0, 900.0 + k * 50.0), 24.0, k * 0.5, 1])
	kit = MeshKit.new()                           # a test fighter: a small dart with swept wings
	kit.use("hull")
	kit.paint(150, 156, 166)
	HB.blk(kit, 0, 0, 0, 2.4, 1.6, 9.0, 2.0)
	for k in [-1.0, 1.0]:
		kit.face_out(Vector3(0, 0, 2), Vector3(k * 5.0, 0.4, -3.5), Vector3(k * 5.0, 0.4, -4.5), Vector3(0, 0, -3), Vector3(0, -3, 0), 8.0)
		kit.face_out(Vector3(0, 0, 2), Vector3(k * 5.0, 0.4, -3.5), Vector3(k * 5.0, 0.4, -4.5), Vector3(0, 0, -3), Vector3(0, 3, 0), 8.0)
	var dart := kit.commit({"hull": th.hull_mat})
	var fm := MultiMesh.new()
	fm.transform_format = MultiMesh.TRANSFORM_3D
	fm.mesh = dart
	fm.instance_count = 4
	var fmi := MultiMeshInstance3D.new()
	fmi.multimesh = fm
	fmi.visibility_range_end = 60000.0
	fmi.extra_cull_margin = 20000.0
	fmi.name = "TestFighters"
	yard.add_child(fmi)
	for p in _paths:                              # (step() moves them, from the first frame on)
		mover_pos.append(world(p[0]))


func step(now: float) -> void:
	var fm: MultiMesh = (yard.get_node("TestFighters") as MultiMeshInstance3D).multimesh
	var nt := movers.instance_count
	for i in _paths.size():
		var p: Array = _paths[i]
		var a: Vector3 = p[0]
		var b: Vector3 = p[1]
		var ph: float = now * TAU / p[2] + p[3]
		var pos: Vector3
		var vel: Vector3
		if p[4] == 0:                             # back and forth, easing in and out at each end
			var f := 0.5 - 0.5 * cos(ph)
			pos = a.lerp(b, f)
			vel = (b - a) * sin(ph)
			if vel.length() < 0.001:
				vel = b - a
		else:                                     # a loop round the range
			pos = a + Vector3(cos(ph) * b.z, sin(ph * 2.0) * 120.0 + b.y - 200.0, sin(ph) * b.x)
			vel = Vector3(-sin(ph) * b.z, cos(ph * 2.0) * 240.0, cos(ph) * b.x)
		var bs := Basis.looking_at(-vel.normalized(), Vector3.UP)
		if i < nt:
			movers.set_instance_transform(i, Transform3D(bs, pos))
		else:
			fm.set_instance_transform(i - nt, Transform3D(bs, pos))
		mover_pos[i] = world(pos)
	for ri in rings.size():                       # the habitat rings turn, one each way
		(rings[ri] as Node3D).rotation = Vector3(0, now * (0.02 if ri == 0 else -0.028), 0)
	for gi in gantries.size():                    # the gantries roll slowly to and fro along the walls
		var g: Node3D = gantries[gi]
		g.position.x = GANTRY_X[gi] + sin(now * 0.05 + gi * 1.7) * 380.0
	for s in gate.size():                         # the gate leaves slide apart as it opens
		var gl: Node3D = gate[s]
		gl.position.z = (-1.0 if s == 0 else 1.0) * gate_open * (FORGE_W + FORGE_WALL)
