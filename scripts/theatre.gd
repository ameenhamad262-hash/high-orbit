extends Node3D
## theatre.gd - the map: ten places spread over a thousand kilometres of orbit, the set pieces that mark them, and
## the jump drive that takes the fleet from one to another.
##
##   OTHRYS ......... the fleet's shipyard, 100 km end to end (yard_build.gd): a production line ending in the Forge
##                    with ESV PROMETHEUS in it, a double shield and six gun platforms                      (170 km)
##   TALON RELAY .... the long-range comms array: a 2.5 km mast, three dishes, solar wings                (440 km)
##   THE GRAVEYARD .. the first battle's wrecks: broken cruisers, dead alien ships, a cloud of debris     (425 km)
##   IRONFALL ....... captured asteroids, mined for armour plate                                         (490 km)
##   THE BREACH ..... where the alien fleets drop out of their jumps                                     (900 km)
##   five more relays (SENTINEL, HALO, VIGIL, LANTERN, ECHO): sensor cover and jump beacons (stations.gd)
##
## TAB opens the map (map_view.gd). The jump drive (J on the map) spools up for four seconds and moves the ship we
## command - with her escorts, the other cruiser if she is close, and every fighter of ours in the air - to the chosen
## place. It will not engage with alien warships within 150 km, and it needs a live beacon (a relay, or the yard)
## within 400 km of where it is going. Fighters cannot jump: they have the cruise drive.

const MeshKit = preload("res://scripts/mesh_kit.gd")
const HB = preload("res://scripts/hangar_build.gd")
const YardBuild = preload("res://scripts/yard_build.gd")

const ZONES := [
	{"name": "OTHRYS", "full": "OTHRYS SHIPYARD", "pos": Vector3(-30000, 2500, -16000), "arrive": Vector3(2420, 300, 4010),
		"r": 11000.0, "blurb": "The fleet's shipyard, 100 km end to end: ore dock, foundry, block shops, six slipways, the Crown, the fighter works and the Forge, where ESV PROMETHEUS is being built. Two shield layers fed by four pillars, six Aegis platforms. Inside the shield our ships are repaired and rearmed."},
	{"name": "TALON RELAY", "full": "TALON RELAY", "pos": Vector3(72000, 3000, -52000), "arrive": Vector3(-5500, -900, 4800),
		"r": 2000.0, "blurb": "The long-range comms array: the fleet's only voice to the rest of humanity. Relay and jump beacon."},
	{"name": "THE GRAVEYARD", "full": "THE GRAVEYARD", "pos": Vector3(-64000, -2500, 56000), "arrive": Vector3(8000, 1200, -7000),
		"r": 9000.0, "blurb": "The wrecks of the first battle, still drifting. Good cover, poor sensor returns."},
	{"name": "IRONFALL", "full": "IRONFALL ASTEROIDS", "pos": Vector3(18000, 1000, 96000), "arrive": Vector3(-5000, 600, -16000),
		"r": 12000.0, "blurb": "Captured asteroids, mined for armour plate. Some of the rocks are the size of cities."},
	{"name": "THE BREACH", "full": "THE BREACH", "pos": Vector3(168000, 0, -68000), "arrive": Vector3(-30000, 0, 11000),
		"r": 14000.0, "blurb": "Where the alien fleets drop out of their jumps, 900 km out. The drive stops 150 km short."},
	{"name": "SENTINEL", "full": "SENTINEL RELAY", "pos": Vector3(-20000, 3200, 30000), "arrive": Vector3(4800, -700, -4400),
		"r": 1500.0, "blurb": "A relay and jump beacon over the inner orbit, between the shipyard and the Graveyard."},
	{"name": "HALO", "full": "HALO RELAY", "pos": Vector3(40000, 2800, 50000), "arrive": Vector3(-4600, -600, -4800),
		"r": 1500.0, "blurb": "A relay and jump beacon above the Ironfall asteroids."},
	{"name": "VIGIL", "full": "VIGIL RELAY", "pos": Vector3(-70000, 2000, -40000), "arrive": Vector3(5200, -500, 3800),
		"r": 1500.0, "blurb": "The far western relay: sensor cover and a jump beacon for the outer orbit."},
	{"name": "LANTERN", "full": "LANTERN RELAY", "pos": Vector3(120000, 2500, -20000), "arrive": Vector3(-5600, -600, -3400),
		"r": 1500.0, "blurb": "The front-line relay, 340 km from the Breach: it sees the alien fleets first."},
	{"name": "ECHO", "full": "ECHO RELAY", "pos": Vector3(-30000, 3500, -60000), "arrive": Vector3(4400, -800, 4600),
		"r": 1500.0, "blurb": "The relay that guards the shipyard's back door."},
]
const JUMP_SPOOL := 240                         # four seconds
const JUMP_CLEAR := 30000.0                     # no jump with alien warships within 150 km
const MOVE_WITH := 40000.0                      # ships and fighters of ours this close jump along

var roots: Array = []                           # one Node3D per zone
var lamps: Array = []                           # [world position, colour, size, blink rate (0 steady), phase]
var fires: Array = []                           # [world position, size]
var jump_t := -1                                # frames the drive has been spooling (-1 idle)
var jump_i := -1                                # where it is going
var dest := 1                                   # the place picked on the map
var flashes: Array = []                         # [position, frames, size]
var last_jump := -100000                        # G.tick of the last jump
var hull_mat: ShaderMaterial
var rock_mat: StandardMaterial3D
var metal_mat: StandardMaterial3D
var yard: YardBuild                             # OTHRYS: its model, tugs and gun platforms


# ================================================================= building (once)
func build() -> void:
	hull_mat = G.meridian.mat_hull.duplicate()
	hull_mat.set_shader_parameter("burn_n", 0)
	hull_mat.set_shader_parameter("uv_scale", 1.4)
	rock_mat = StandardMaterial3D.new()
	rock_mat.vertex_color_use_as_albedo = true
	rock_mat.roughness = 0.96
	var nt := NoiseTexture2D.new()
	nt.seamless = true
	nt.width = 256
	nt.height = 256
	var fn := FastNoiseLite.new()
	fn.noise_type = FastNoiseLite.TYPE_CELLULAR
	fn.frequency = 0.03
	nt.noise = fn
	nt.color_ramp = Gradient.new()
	nt.color_ramp.set_color(0, Color(0.55, 0.52, 0.5))
	nt.color_ramp.set_color(1, Color(1.0, 0.97, 0.93))
	rock_mat.albedo_texture = nt
	rock_mat.uv1_triplanar = true
	rock_mat.uv1_scale = Vector3(2.5, 2.5, 2.5)
	metal_mat = StandardMaterial3D.new()
	metal_mat.albedo_color = Color(0.3, 0.31, 0.33)
	metal_mat.metallic = 0.7
	metal_mat.roughness = 0.5
	for i in ZONES.size():
		var r := Node3D.new()
		r.name = "Zone%d" % i
		r.position = ZONES[i]["pos"]
		add_child(r)
		roots.append(r)
	yard = YardBuild.new(self, roots[0])
	yard.build()
	_relay(roots[1])
	_graveyard(roots[2])
	_ironfall(roots[3])
	for i in range(5, ZONES.size()):
		_relay_node(roots[i], i)


func _mi(parent: Node3D, mesh: Mesh, pos: Vector3, rot: Vector3, sc: float = 1.0, mat: Material = null, far: float = 260000.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.position = pos
	mi.rotation = rot
	mi.scale = Vector3.ONE * sc
	if mat != null:
		mi.material_override = mat
	mi.visibility_range_end = far
	parent.add_child(mi)
	return mi


func _lamp(root: Node3D, sketch: Vector3, c: Color, size: float, rate: float = 0.0) -> void:
	lamps.append([root.position + Vector3(sketch.x, -sketch.y, sketch.z), c, size, rate, randf() * TAU])


# ---------------------------------------------------------------- TALON RELAY: the comms array
func _relay(root: Node3D) -> void:
	var kit := MeshKit.new()
	kit.use("hull")
	kit.paint(176, 178, 184)
	kit.push()                                    # the base module
	kit.translate(0, 0, -90)
	kit.cyl(56, 56, 180, 20)
	kit.pop()
	HB.blk(kit, 0, 40, 0, 90, 40, 120)
	var top := -540.0
	kit.paint(150, 154, 162)
	for dx in [-16.0, 16.0]:                      # the mast: four rails and its bracing, 2.7 km high
		for dz in [-16.0, 16.0]:
			HB.bar(kit, Vector3(dx, -40, dz), Vector3(dx, top, dz), 7.0)
	var y := -40.0
	while y > top:
		HB.bar(kit, Vector3(-16, y, -16), Vector3(16, y, -16), 4.0)
		HB.bar(kit, Vector3(-16, y, 16), Vector3(16, y, 16), 4.0)
		HB.bar(kit, Vector3(-16, y, -16), Vector3(-16, y, 16), 4.0)
		HB.bar(kit, Vector3(16, y, -16), Vector3(16, y, 16), 4.0)
		HB.bar(kit, Vector3(-16, y, -16), Vector3(16, y - 40, -16), 3.0)
		HB.bar(kit, Vector3(16, y, 16), Vector3(-16, y - 40, 16), 3.0)
		y -= 40.0
	var dishes := [[-210.0, 0.4, 95.0], [-350.0, 2.6, 80.0], [-480.0, 4.4, 70.0]]
	for d in dishes:                              # three dishes on arms, each turned to a different part of the sky
		kit.push()
		kit.translate(0, d[0], 0)
		kit.rotate_y(d[1])
		HB.bar(kit, Vector3(0, 0, 0), Vector3(0, 0, 70), 10.0)
		kit.translate(0, 0, 80)
		kit.rotate_x(-0.35)
		var prof := PackedVector2Array()
		for i in 7:
			var r: float = d[2] * i / 6.0
			prof.append(Vector2(r, r * r / (4.0 * d[2] * 0.55)))
		kit.lathe(prof, 24, true)
		kit.lathe(prof, 24, false)
		HB.pipe(kit, Vector3(0, 0, 0), Vector3(0, 0, d[2] * 0.55), 3.0, 6)
		kit.pop()
	kit.paint(36, 48, 90)                         # solar wings off the base
	for sx in [-1.0, 1.0]:
		HB.bar(kit, Vector3(sx * 56.0, 0, 0), Vector3(sx * 420.0, 0, 0), 9.0)
		for k in 3:
			HB.blk(kit, sx * (120.0 + k * 110.0), 0, 0, 100, 3, 190, 3.0)
	var mesh := kit.commit({"hull": hull_mat})
	_mi(root, mesh, Vector3.ZERO, Vector3(0, -0.5, 0))
	var b := Basis(Vector3.UP, -0.5)
	_lamp(root, b * Vector3(0, top - 8.0, 0), Color(1, 0.2, 0.15), 40.0, 1.0)
	for sx in [-1.0, 1.0]:
		_lamp(root, b * Vector3(sx * 420.0, 0, 0), Color(0.3, 1.0, 0.4) if sx > 0 else Color(1, 0.25, 0.2), 26.0, 1.0)
	for d in dishes:
		_lamp(root, b * Vector3(0, d[0], 0), Color(1, 0.85, 0.6), 16.0)


# ---------------------------------------------------------------- the other relays: smaller masts, a beacon ring
func _relay_node(root: Node3D, i: int) -> void:
	var kit := MeshKit.new()
	kit.use("hull")
	kit.paint(176, 178, 184)
	kit.push()                                    # the base module
	kit.translate(0, 0, -60)
	kit.cyl(38, 38, 120, 16)
	kit.pop()
	HB.blk(kit, 0, 30, 0, 70, 30, 90)
	var top := -320.0
	kit.paint(150, 154, 162)
	for k in 3:                                   # a three-rail mast, braced
		var a := TAU * k / 3.0
		HB.bar(kit, Vector3(cos(a) * 14.0, -30, sin(a) * 14.0), Vector3(cos(a) * 9.0, top, sin(a) * 9.0), 5.0)
	var y := -30.0
	while y > top + 10.0:
		for k in 3:
			var a0 := TAU * k / 3.0
			var a1 := TAU * (k + 1) / 3.0
			var r := lerpf(14.0, 9.0, (y + 30.0) / (top + 30.0))
			HB.bar(kit, Vector3(cos(a0) * r, y, sin(a0) * r), Vector3(cos(a1) * r, y - 30.0, sin(a1) * r), 2.5)
		y -= 30.0
	var turn := float(i) * 1.7
	for d in [[-250.0, turn, 64.0], [-130.0, turn + 2.4, 34.0]]:      # a big dish and a small one
		kit.push()
		kit.translate(0, d[0], 0)
		kit.rotate_y(d[1])
		HB.bar(kit, Vector3(0, 0, 0), Vector3(0, 0, 50), 7.0)
		kit.translate(0, 0, 58)
		kit.rotate_x(-0.4)
		var prof := PackedVector2Array()
		for k in 7:
			var r: float = d[2] * k / 6.0
			prof.append(Vector2(r, r * r / (4.0 * d[2] * 0.55)))
		kit.lathe(prof, 24, true)
		kit.lathe(prof, 24, false)
		HB.pipe(kit, Vector3(0, 0, 0), Vector3(0, 0, d[2] * 0.55), 2.0, 6)
		kit.pop()
	kit.paint(70, 96, 150)                        # the jump beacon: a ring round the mast
	var br := 120.0
	for k in 24:
		var a0 := TAU * k / 24.0
		var a1 := TAU * (k + 1) / 24.0
		HB.bar(kit, Vector3(cos(a0) * br, -180, sin(a0) * br), Vector3(cos(a1) * br, -180, sin(a1) * br), 12.0, 8.0)
	for k in 3:
		var a := TAU * k / 3.0 + 0.5
		HB.bar(kit, Vector3(cos(a) * 12.0, -180, sin(a) * 12.0), Vector3(cos(a) * br, -180, sin(a) * br), 4.0)
	kit.paint(36, 48, 90)                         # a ring of solar panels round the base
	for k in 6:
		var a := TAU * k / 6.0
		HB.bar(kit, Vector3(cos(a) * 30.0, 10, sin(a) * 30.0), Vector3(cos(a) * 110.0, 10, sin(a) * 110.0), 5.0)
		kit.push()
		kit.translate(cos(a) * 170.0, 10, sin(a) * 170.0)
		kit.rotate_y(-a + PI / 2)
		kit.box(70, 2, 110, 3.0)
		kit.pop()
	_mi(root, kit.commit({"hull": hull_mat}), Vector3.ZERO, Vector3.ZERO)
	_lamp(root, Vector3(0, top - 6.0, 0), Color(1, 0.2, 0.15), 30.0, 1.0)
	for k in 8:                                   # the beacon's lights chase round the ring
		var a := TAU * k / 8.0
		lamps.append([root.position + Vector3(cos(a) * br, 180, sin(a) * br), Color(0.45, 0.75, 1.0), 20.0, 0.5, -a])


# ---------------------------------------------------------------- THE GRAVEYARD: wrecks of the first battle
func _graveyard(root: Node3D) -> void:
	var wreck: ShaderMaterial = G.meridian.mat_hull.duplicate()  # scorched and cut in two (the hull shader does the cut)
	wreck.set_shader_parameter("burn_n", 6)
	var burns := []
	for i in 24:
		burns.append(Vector4(randf_range(-150, 150), randf_range(-80, 80), randf_range(-480, 480), 60.0 + randf() * 0.2))
	wreck.set_shader_parameter("burns", burns)
	var dead: ShaderMaterial = G.fleet.mat_alien.duplicate()
	dead.set_shader_parameter("glow", 0.0)
	dead.set_shader_parameter("hurt", 0.0)
	dead.set_shader_parameter("t", 1.0)
	var cm: Mesh = G.meridian.hull_mi.mesh
	var dm: Mesh = G.dd_proto.hull_mi.mesh
	var dk: float = G.dd_proto.ks
	var pieces := [                                # mesh, position, rotation, scale, cut side, cut z
		[cm, Vector3(-900, 300, 400), Vector3(0.3, 0.6, 0.9), 1.0, 1.0, -20.0],
		[cm, Vector3(-1500, 520, -300), Vector3(-0.5, 0.2, 2.2), 1.0, -1.0, -20.0],
		[cm, Vector3(2600, -700, 1900), Vector3(1.2, 2.4, -0.3), 1.0, 0.0, 0.0],
		[dm, Vector3(1200, 900, -2200), Vector3(0.1, -1.1, 1.6), dk, 1.0, 0.0],
		[dm, Vector3(900, 1100, -2700), Vector3(-0.8, -0.6, 0.4), dk, -1.0, 0.0],
		[dm, Vector3(-3200, -400, 2600), Vector3(2.0, 0.7, 0.2), dk, 0.0, 0.0],
	]
	for p in pieces:
		var mi := _mi(root, p[0], p[1], p[2], p[3], wreck)
		if p[4] != 0.0:
			mi.set_instance_shader_parameter("cut_side", p[4])
			mi.set_instance_shader_parameter("cut_z", p[5])
			mi.set_instance_shader_parameter("ember", 0.4)
			fires.append([root.position + p[1], 60.0])
	var aliens := [[G.fleet.destroyer_mesh, Vector3(4200, 600, -800), Vector3(0.4, 1.0, 2.9)],
		[G.fleet.destroyer_mesh, Vector3(-4600, -900, -3400), Vector3(-1.2, 2.2, 0.5)],
		[G.fleet.battleship_mesh, Vector3(600, -1600, 4800), Vector3(0.2, -2.0, -0.6)]]
	for a in aliens:
		_mi(root, a[0], a[1], a[2], 1.0, dead)
	# debris: plates and beams tumbling through the whole field
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = BoxMesh.new()
	mm.instance_count = 420
	for i in mm.instance_count:
		var b := Basis(G.rand_dir(), randf() * TAU)
		var s := randf_range(6.0, 70.0)
		b = b.scaled(Vector3(s, s * randf_range(0.05, 0.3), s * randf_range(0.3, 2.5)))
		var p := Vector3(randf_range(-1, 1), randf_range(-0.4, 0.4), randf_range(-1, 1)) * 7000.0
		mm.set_instance_transform(i, Transform3D(b, p))
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = metal_mat
	mmi.visibility_range_end = 120000.0
	root.add_child(mmi)


# ---------------------------------------------------------------- IRONFALL: captured asteroids
func _ironfall(root: Node3D) -> void:
	var meshes := [rock_mesh(11, 0.32), rock_mesh(23, 0.45), rock_mesh(37, 0.25), rock_mesh(51, 0.5)]
	var n := 70
	for k in meshes.size():                       # four shapes, scattered through a flat cloud 120 km across
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = false
		mm.mesh = meshes[k]
		mm.instance_count = n
		for i in n:
			var s := pow(randf(), 2.2) * 520.0 + 25.0
			var p := Vector3(randf_range(-1, 1), randf_range(-0.25, 0.25), randf_range(-1, 1)) * 12000.0
			mm.set_instance_transform(i, Transform3D(Basis(G.rand_dir(), randf() * TAU).scaled(Vector3.ONE * s), p))
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		mmi.material_override = rock_mat
		mmi.visibility_range_end = 160000.0
		root.add_child(mmi)
	var big := [[Vector3(0, 0, 0), 1700.0, 0], [Vector3(-5200, 900, 3800), 1100.0, 1], [Vector3(6100, -700, -2600), 900.0, 3]]
	for g in big:
		_mi(root, meshes[g[2]], g[0], Vector3(randf(), randf(), randf()) * TAU, g[1], rock_mat)
	# a mining rig dug into the biggest rock
	var kit := MeshKit.new()
	kit.use("hull")
	kit.paint(186, 160, 90)
	HB.blk(kit, 0, -1650, 0, 220, 120, 260)
	kit.push()
	kit.translate(0, -1700, -60)
	kit.cyl(40, 40, 260, 16)
	kit.pop()
	HB.bar(kit, Vector3(0, -1700, 0), Vector3(0, -1500, 0), 30.0)
	for sx in [-1.0, 1.0]:
		HB.bar(kit, Vector3(sx * 110.0, -1700, 0), Vector3(sx * 420.0, -1900, 0), 14.0)
		HB.blk(kit, sx * 430.0, -1910, 0, 60, 30, 160)
	_mi(root, kit.commit({"hull": hull_mat}), Vector3.ZERO, Vector3.ZERO)
	_lamp(root, Vector3(0, -1730, 0), Color(1, 0.75, 0.3), 40.0, 1.6)
	for sx in [-1.0, 1.0]:
		_lamp(root, Vector3(sx * 430.0, -1930, 0), Color(1, 0.3, 0.2), 30.0, 0.8)


## a lumpy rock: an icosphere (642 points) pushed in and out by noise, with darker patches
static func rock_mesh(sd: int, rough: float) -> ArrayMesh:
	var noise := FastNoiseLite.new()
	noise.seed = sd
	noise.frequency = 0.9
	noise.fractal_octaves = 4
	var t := (1.0 + sqrt(5.0)) / 2.0
	var v: Array = [Vector3(-1, t, 0), Vector3(1, t, 0), Vector3(-1, -t, 0), Vector3(1, -t, 0), Vector3(0, -1, t), Vector3(0, 1, t),
		Vector3(0, -1, -t), Vector3(0, 1, -t), Vector3(t, 0, -1), Vector3(t, 0, 1), Vector3(-t, 0, -1), Vector3(-t, 0, 1)]
	for i in v.size():
		v[i] = v[i].normalized()
	var f: Array = [[0, 11, 5], [0, 5, 1], [0, 1, 7], [0, 7, 10], [0, 10, 11], [1, 5, 9], [5, 11, 4], [11, 10, 2], [10, 7, 6], [7, 1, 8],
		[3, 9, 4], [3, 4, 2], [3, 2, 6], [3, 6, 8], [3, 8, 9], [4, 9, 5], [2, 4, 11], [6, 2, 10], [8, 6, 7], [9, 8, 1]]
	for it in 3:
		var cache := {}
		var nf: Array = []
		for tri in f:
			var m := []
			for e in 3:
				var a: int = tri[e]
				var b: int = tri[(e + 1) % 3]
				var key := Vector2i(mini(a, b), maxi(a, b))
				if not cache.has(key):
					cache[key] = v.size()
					v.append(((v[a] + v[b]) * 0.5).normalized())
				m.append(cache[key])
			nf.append([tri[0], m[0], m[2]])
			nf.append([tri[1], m[1], m[0]])
			nf.append([tri[2], m[2], m[1]])
			nf.append([m[0], m[1], m[2]])
		f = nf
	var rng := RandomNumberGenerator.new()
	rng.seed = sd
	var stretch := Vector3(rng.randf_range(0.8, 1.2), rng.randf_range(0.6, 0.9), rng.randf_range(0.9, 1.4))
	var pos := PackedVector3Array()
	var col := PackedColorArray()
	for p: Vector3 in v:
		var h := noise.get_noise_3dv(p * 1.3)
		var crater := clampf(noise.get_noise_3dv(p * 4.0 + Vector3(9, 9, 9)) * 3.0, -1.0, 1.0)
		pos.append(p * (1.0 + rough * h + 0.06 * crater) * stretch)
		var g := 0.42 + 0.18 * h - 0.1 * maxf(crater, 0.0)
		col.append(Color(g * 1.04, g, g * 0.92))
	var nrm := PackedVector3Array()
	nrm.resize(pos.size())
	var idx := PackedInt32Array()
	for tri in f:
		var a: Vector3 = pos[tri[0]]
		var b: Vector3 = pos[tri[1]]
		var c: Vector3 = pos[tri[2]]
		var n := (b - a).cross(c - a)
		if n.dot(a + b + c) > 0.0:                # counter-clockwise from outside: Godot wants clockwise
			idx.append_array([tri[0], tri[2], tri[1]])
		else:
			idx.append_array([tri[0], tri[1], tri[2]])
			n = -n
		for k in 3:
			nrm[tri[k]] += n
	for i in nrm.size():
		nrm[i] = nrm[i].normalized()
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = pos
	arr[Mesh.ARRAY_NORMAL] = nrm
	arr[Mesh.ARRAY_COLOR] = col
	arr[Mesh.ARRAY_INDEX] = idx
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return mesh


# ================================================================= the map
func zone_pos(i: int) -> Vector3:
	return ZONES[i]["pos"]


func arrival(i: int) -> Vector3:
	return ZONES[i]["pos"] + ZONES[i]["arrive"]


## a point in the shipyard's own space (yard_build.gd: x along the yard, y up) in the world
func yard_point(local: Vector3) -> Vector3:
	return ZONES[0]["pos"] + Basis(Vector3.UP, YardBuild.YAW) * local


## the place p is at (-1: open orbit)
func zone_at(p: Vector3) -> int:
	for i in ZONES.size():
		if p.distance_to(ZONES[i]["pos"]) < maxf(ZONES[i]["r"] * 3.0, 25000.0):
			return i
	return -1


func area_name(p: Vector3) -> String:
	var z := zone_at(p)
	if G.space.alien_world:
		return "TARTARUS"
	return ZONES[z]["full"] if z >= 0 else "OPEN ORBIT"


## how far the nearest alien warship is
func hostile_dist(p: Vector3) -> float:
	var f = G.fleet
	var best := 1e12
	for i in f.target_ids():
		if f.target_ok(i):
			best = minf(best, p.distance_to(f.target_pos(i)))
	return best


## why the drive cannot jump now ("" = it can)
func jump_block() -> String:
	var war = G.war
	if G.pilot != null and G.pilot.active:
		return "FIGHTERS CANNOT JUMP - USE THE CRUISE DRIVE"
	if war == null or not war.present or not war.alive or war.wrecked:
		return "NO SHIP UNDER YOUR COMMAND"
	if G.main.mode == "menu" or G.main.show_on:
		return "NOT NOW"
	if G.support.active() and G.support.called_t < G.support.HANDOVER:
		return "THE FLEET IS STILL ARRIVING"
	if jump_t >= 0:
		return "THE DRIVE IS SPOOLING"
	if G.tick - last_jump < 600:
		return "THE DRIVE IS COOLING DOWN"
	if hostile_dist(war.position) < JUMP_CLEAR:
		return "ALIEN WARSHIPS WITHIN 150 KM"
	return ""


func start_jump(i: int) -> bool:
	var why := jump_block()
	if why != "":
		G.main.say("Jump drive: " + why.to_lower())
		return false
	if G.war.position.distance_to(arrival(i)) < 20000.0:
		G.main.say("We are already at " + ZONES[i]["full"])
		return false
	if not G.stations.beacon(i):
		G.main.say("Jump drive: no live beacon near " + ZONES[i]["full"] + " - the drive cannot find a safe exit")
		return false
	jump_i = i
	jump_t = 0
	G.sfx.play_at("charge", G.war.position, -4.0, 0.55)
	G.main.say("Jump drive spooling: " + ZONES[i]["full"])
	G.main.action("jump")
	return true


func step() -> void:
	yard.step(G.tick / 60.0)
	for fl in flashes:
		fl[1] += 1
	flashes = flashes.filter(func(fl): return fl[1] <= 80)
	if jump_t < 0:
		return
	jump_t += 1
	var war = G.war
	if not war.present or not war.alive or war.wrecked:
		jump_t = -1
		return
	if hostile_dist(war.position) < JUMP_CLEAR * 0.8:
		jump_t = -1
		G.main.say("Jump aborted: alien warships closing")
		return
	if jump_t >= JUMP_SPOOL:
		_jump()


## everything of ours near the ship we command moves to the new place in one step
func _jump() -> void:
	var war = G.war
	var to := arrival(jump_i)
	var from: Vector3 = war.position
	var d := to - from
	jump_t = -1
	last_jump = G.tick
	var face: float = atan2(ZONES[jump_i]["pos"].x - to.x, ZONES[jump_i]["pos"].z - to.z)
	var turn := angle_difference(war.yaw, face)
	var pivot := Basis(Vector3.UP, turn)
	var moved := [war]
	for sh in G.ships:
		if sh != war and sh.present and sh.alive and not sh.wrecked and sh.position.distance_to(from) < MOVE_WITH:
			moved.append(sh)
	for sh in moved:                              # the formation keeps its shape, turned to face the new place
		sh.position = to + pivot * (sh.position - from)
		sh.yaw += turn
		sh.speed = minf(sh.speed, 4.0)
		sh.rotation = Vector3(0, sh.yaw, 0)
		sh.reset_physics_interpolation()
	for a in G.support.allies:
		if a.present and a.alive and a.position.distance_to(from) < MOVE_WITH:
			a.position = to + pivot * (a.position - from)
			a.yaw += turn
			a.vel = Vector3.ZERO
			a.repair_at = Vector3.INF
			a.node.position = a.position
			a.node.reset_physics_interpolation()
	for c in G.wing.crafts:
		if c.side == 0 and c.alive() and c.p.distance_to(from) < MOVE_WITH:
			c.p = to + pivot * (c.p - from)
			c.v = pivot * c.v
			c.b = pivot * c.b
	flashes.append([to, 0, war.ks])
	G.main.flash = maxf(G.main.flash, 0.6)
	G.main.hit_shake = maxf(G.main.hit_shake, 6.0)
	G.sfx.play_at("jump", to, 6.0, 0.7)
	G.cam.snap()
	G.main.say("Jump complete: " + ZONES[jump_i]["full"])


func spool() -> float:
	return clampf(float(jump_t) / JUMP_SPOOL, 0.0, 1.0) if jump_t >= 0 else -1.0


func reset() -> void:
	jump_t = -1
	jump_i = -1
	flashes.clear()
	last_jump = -100000


## blinking lamps, burning wrecks, the Breach's glow and jump flashes
func glow(fx) -> void:
	var cam: Vector3 = G.cam.global_position
	var now := G.tick / 60.0
	for l in lamps:
		var dd: float = cam.distance_to(l[0])
		if dd > 90000.0:
			continue
		var a := 1.0
		if l[3] > 0.0:
			a = 1.0 if sin(now * TAU * l[3] + l[4]) > 0.6 else 0.12
		var s: float = l[2] * maxf(1.0, dd / 9000.0)          # far off they stay a point of light
		fx.spr(l[0], s, l[1], 230.0 * a, 2.5)
	for k in yard.mover_pos.size():               # the tugs' and test fighters' lights
		var mp: Vector3 = yard.mover_pos[k]
		if cam.distance_to(mp) < 60000.0:
			var on := sin(now * 5.0 + k) > 0.3
			fx.spr(mp, 10.0 * maxf(1.0, cam.distance_to(mp) / 9000.0), Color(1.0, 0.8, 0.4) if k < 10 else Color(0.5, 1.0, 0.6), 220.0 if on else 60.0, 2.5)
	for fr in fires:
		var dd: float = cam.distance_to(fr[0])
		if dd > 60000.0:
			continue
		var fl := 0.6 + 0.4 * sin(now * 7.0 + fr[0].x)
		fx.spr(fr[0], fr[1] * (1.0 + fl * 0.4), Color8(255, 130, 50), 170.0 * fl, 2.0)
	var br: Vector3 = ZONES[4]["pos"]
	var bd: float = cam.distance_to(br)
	if bd < 400000.0:                             # the Breach: a slow alien shimmer where space has been torn
		for k in 5:
			var a := now * (0.05 + k * 0.013) + k * 1.3
			var o := Vector3(cos(a), sin(a * 0.7) * 0.3, sin(a)) * (1500.0 + k * 900.0)
			fx.spr(br + o, 5000.0 + k * 1400.0, Color8(90, 255, 210) if k % 2 == 0 else Color8(170, 90, 255), 60.0, 1.5)
	for fl in flashes:
		fx.jump_flash(fl[0], fl[1], fl[2])
