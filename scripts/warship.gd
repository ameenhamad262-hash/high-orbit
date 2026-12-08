extends Node3D
## The human warships (1 unit = 5 m). One script, three classes:
##   variant 0 = Meridian class cruiser (ESV MERIDIAN): about 1030 units long = 5 km (cruiser_build.gd). Like the
##               flagship, its guns are part of the hull. The support fleet's two cruisers are sister ships, copied
##               from her (support.gd).
##   variant 1 = ESV DAWNBREAKER, the supercarrier at the head of the support fleet: built about 1080 units long and
##               shown three times bigger (the node is scaled by 3) = 16 km. Its main gun is inside the hull.
##   variant 2 = Lance class destroyer: 520 units = 2.6 km (destroyer_build.gd). One is built, hidden, as the model
##               the support fleet's six destroyers are copied from.
##   variant 3 = ESV PROMETHEUS, the 35 km battle carrier built in the Forge (prom_build.gd): built about 990 units long
##               and shown seven times bigger. Her main gun is PYRPHOROS, the spinal laser.
##
## Ship space is Godot's: +z forward (the main gun points that way), +y UP, x sideways. (The Processing version had
## +y pointing DOWN, so numbers copied from it have their y turned round.)
## The parts that never move are one mesh, built once by warship_build.gd / flagship_build.gd. The guns, turrets,
## blast doors, engine plumes and the shield are nodes of their own and move every frame.
## Classes: Turret, Battery, MissilePod.
##
## Damage: hits take the shield first, then the hull. A hull hit leaves a scorched crater (the hull shader draws it)
## and sometimes a fire. At zero hull the ship dies: explosions run along it for five seconds, then the reactor goes
## and the ship breaks in two. The halves are the same mesh drawn twice with a cut (see hull.gdshader); they drift
## apart and tumble, still burning.

const MeshKit = preload("res://scripts/mesh_kit.gd")
const Build = preload("res://scripts/warship_build.gd")
const FlagBuild = preload("res://scripts/flagship_build.gd")
const DestroyerBuild = preload("res://scripts/destroyer_build.gd")
const CruiserBuild = preload("res://scripts/cruiser_build.gd")
const PromBuild = preload("res://scripts/prom_build.gd")

const BASE_YAW := PI / 2                    # the Meridian starts pointing along +x
const DIE_FRAMES := 300                     # from zero hull to the reactor going

# which ship this is (set by setup() before build())
var variant := 0
var ks := 1.0                               # node scale: the flagship is shown 3 times bigger than it is built
var ship_name := "ESV MERIDIAN"
var hull_no := "07"
var ship_class := "ORBITAL DEFENCE CRUISER"
var length_km := 5
var rail_name := "BOW MACS"
var firepower := 0.45                       # how hard its weapons hit the alien fleet
var toughness := 1.0                        # how much of an alien hit gets through (less = tougher)
var regen := 0.04                           # shield regained per frame
var max_speed := 16.0
var turn_rate := 0.008
var charge_frames := 100
var cool_frames := 160                     # after a shot: frames before the main gun can charge again
var present := true                         # the flagship is not in the battle until the support fleet jumps in
var controlled := true                      # the player flies it: G.war is the controlled ship
var cut_z := -20.0                          # where it breaks in two (ship space)

# main gun and shield geometry (ship space)
var gun_y := 70.0
var gun_z0 := -330.0
var muzzle_l := Vector3(0, 70, 545)
var sh := Vector3(175, 165, 610)            # the energy shield: half sizes
var sh_cy := 30.0                           # and the height of its centre
var nav := {}
var accent := Vector4(0.16, 0.38, 0.78, 0.9)    # livery colour (rgb) and strength: the Meridian's is blue

# flight
var yaw := BASE_YAW
var speed := 0.0                            # units per frame along the heading
var climb := 0.0                            # units per frame, + is up
var yaw_rate := 0.0
var roll := 0.0
var pitch := 0.0
var thrust_vis := 0.25
var stretch := 1.0                          # stretched along its length just after a jump
# main gun: 0 ready, 1 charging, 2 cooling down (160 frames)
var cannon_state := 0
var cannon_t := 0
var cannon_charge := 0.0
var since_shot := 999
var recoil := 0.0
# energy shield (0..100): invisible until hit
var shield := 100.0
var shield_down := 0                        # frames until a collapsed shield starts to come back
var shield_flash := 0.0
var _hits: Array = []                       # Vector4(point on the unit sphere, time) for the shield shader
var _hit_next := 0
# damage
var hull := 100.0
var alive := true
var dying_t := -1                           # frames since the hull reached zero
var wrecked := false                        # broken in two
var wreck_t := 0
var burns: Array = []                       # Vector4(ship-space centre, radius + heat as the fraction)
var fires: Array = []                       # [ship-space point, size, frames left, frames at the start, seed]
var pieces: Array = []                      # the two halves of the wreck
var lights_k := 1.0
var warned := false
var ai_missile := 240                       # when we do not command it: frames to its next missile volley
var ai_gun := 600                           # and to its next main-gun shot
var _burns_dirty := false

var turrets: Array = []
var batteries: Array = []                   # bow rail cannons / secondary MACs first, then the broadside batteries
var pods: Array = []                        # missile pods; the last one is the warhead silo
var labels: Array = []
var builder

var hull_mi: MeshInstance3D
var gun: Node3D
var gun_mi: MeshInstance3D

var plumes: Array = []                      # [node, engine data]
var engine_light: OmniLight3D
var gun_light: OmniLight3D
var shield_mi: MeshInstance3D
var mat_hull: ShaderMaterial
var mat_window: ShaderMaterial
var mat_engine: ShaderMaterial
var mat_strip: ShaderMaterial
var mat_gun: StandardMaterial3D
var mat_ring: ShaderMaterial
var mat_bore: ShaderMaterial
var mat_shield: ShaderMaterial
var mat_bayin: ShaderMaterial               # the hangar rooms behind the openings (bay_build.gd)
var mat_field: ShaderMaterial               # the fields across them
var plume_mats: Array = []


# ================================================================= classes
## A point-defence gun: a ball turret on a ring at pos (ship space), its mount facing out along n.
class Turret:
	var pos: Vector3
	var n: Vector3
	var aim: Vector3
	var s: float
	var flash := 0.0
	var locked := false
	var spin := 0.0                             # the rotary gun's barrels
	var spin_v := 0.0
	var head: MeshInstance3D                    # its housing, and the gun that spins in it
	var gun: MeshInstance3D

	func _init(p: Vector3, nn: Vector3, size: float) -> void:
		pos = p
		n = nn.normalized()
		aim = (n + Vector3(0, 0, 1.4)).normalized() if absf(n.z) < 0.5 else n     # at rest: pointing forward
		s = size

	## tl = the target in ship space (or null), threat = a plasma bolt is close: shoot!
	func update(tl, threat: bool, idx: int) -> void:
		var want := (n + Vector3(0, 0, 1.4)).normalized() if absf(n.z) < 0.5 else n     # at rest: pointing forward
		locked = false
		if tl != null:
			var d: Vector3 = (tl - pos).normalized()
			if d.dot(n) > -0.02:                  # only into the half space above its mount
				want = d
				locked = true
		aim = aim.lerp(want, 0.22 if threat else 0.05).normalized()
		flash *= 0.55
		if threat and locked and (G.tick + idx * 3) % 5 == 0:
			flash = 1.0
		spin_v = lerpf(spin_v, 0.9 if threat and locked else 0.0, 0.08)     # spins up to fire, runs down after
		spin += spin_v

	## the pivot: above the barbette it turns on
	func pivot() -> Vector3:
		return pos + n * 1.5 * s


## A big gun. kind 0 = a fixed black tube that fires straight ahead (the Meridian's bow rail cannons / secondary MACs).
## kind 1 = broadside battery: a turret on the side with two black barrels that swing to the target.
## kind 2 = heavy laser turret on the flagship's deck: a long housing with twin emitters that swings to the target.
class Battery:
	var kind: int
	var pos: Vector3
	var n: Vector3
	var aim: Vector3
	var s: float
	var length := 192.0                         # kind 0: from its back end to the muzzle
	var recoil := 0.0
	var flash := 0.0
	var heat := 0.0
	var cool := 0
	var locked := false
	var side := 1
	var node: Node3D
	var barrels: Array = []
	var house: Node3D                           # kind 1: the gun house (turns on its ring) and the cradle (lifts the guns)
	var cradle: Node3D
	var bb := Basis.IDENTITY                    # kind 1: the frame of its ring: y = the axis it turns on, z = out
	var yaw := 0.0
	var pitch := 0.0

	func _init(k: int, p: Vector3, nn: Vector3, size: float) -> void:
		kind = k
		pos = p
		n = nn
		s = size
		if k == 1 and absf(n.y) < 0.5:          # on the side: the ring turns about the vertical, facing out
			var zz := Vector3(n.x, 0, n.z).normalized()
			var xx := Vector3.UP.cross(zz).normalized()
			bb = Basis(xx, zz.cross(xx), zz)
		elif k == 1 and n.y < 0.0:
			bb = Basis(Vector3(1, 0, 0), Vector3(0, -1, 0), Vector3(0, 0, -1))
		aim = Vector3(0, 0, 1) if k == 0 else _rest()
		cool = int(G.hf(p.x * 0.13 + p.z * 0.71) * 40)
		_angles()

	func pivot() -> Vector3:
		if kind == 1:
			return pos + n * s * (1.6 if absf(n.y) < 0.5 else 1.0)
		return pos + n * s * (1.6 if kind == 2 else 1.0)

	## kind 1: how far the house is turned and the guns lifted to point along aim (the guns lift -17..63 degrees;
	## a gun on the side swings no more than 100 degrees either way from straight out)
	func _angles() -> void:
		if kind != 1:
			return
		var la := bb.transposed() * aim
		yaw = atan2(la.x, la.z)
		if absf(n.y) < 0.5:
			yaw = clampf(yaw, -1.75, 1.75)
		pitch = clampf(atan2(la.y, Vector2(la.x, la.z).length()), -0.3, 1.1)

	## kind 1: the point the guns lift about, and the frame of the guns, in ship space
	func gun_frame() -> Transform3D:
		var hb := bb * Basis(Vector3.UP, yaw)
		var cp := pivot() + hb * Vector3(0, 0.95 * s, 1.05 * s)
		return Transform3D(hb * Basis(Vector3.RIGHT, -pitch), cp)

	func _rest() -> Vector3:                      # where the guns point at rest: out and forwards (deck guns: ahead)
		if absf(n.y) > 0.5:
			return Vector3(0, 0.12 * signf(n.y), 1).normalized()
		return Vector3(n.x * 0.7, 0, 0.7).normalized()

	## tl = the target in ship space (or null), rng = how far the guns reach (ship space)
	func update(tl, rng: float) -> void:
		recoil *= 0.84
		flash *= 0.6
		heat *= 0.985
		if cool > 0:
			cool -= 1
		if kind == 0:
			return
		var want := _rest()
		locked = false
		if tl != null:
			var d: Vector3 = tl - pivot()
			var dist := d.length()
			d = d.normalized()
			var dn := d.dot(n)
			if dn > -0.25:                        # the target is on this side, or ahead: swing round to it
				want = d
				if dn < 0.2:                      # but never point the barrels into the hull
					want = (want + n * (0.2 - dn)).normalized()
				locked = dist < rng
		aim = aim.lerp(want.normalized(), 0.12).normalized()
		_angles()

	## the end of the barrel that fires next, in ship space
	func muzzle() -> Vector3:
		if kind == 0:
			return Vector3(pos.x, pos.y, pos.z + length - recoil)
		var p := pivot()
		if kind == 2:                                 # a laser: the emitter that fires next
			var bx := Basis(Vector3.UP.cross(aim).normalized(), aim.cross(Vector3.UP.cross(aim).normalized()), aim)
			return p + bx * Vector3(0.62 * s * side, -0.05 * s, 7.4 * s)
		var g := gun_frame()
		return g * Vector3(0.62 * s * side, 0, 9.0 * s - recoil)


## A pod set into the hull: launch tubes under two armoured blast doors. When it has missiles to fire the doors
## slide open, the missiles leave one after the other, and a moment later the doors close again.
## type 0 = on the deck, 1 = on a side, 2 = under the keel.
class MissilePod:
	var type: int
	var pos: Vector3
	var n: Vector3                                  # the way out
	var a: Vector3                                  # the way the doors slide
	var b: Vector3                                  # across the opening
	var wa: float
	var wb: float
	var warhead: bool
	var open := 0.0
	var queue := 0                                  # full-size missiles waiting
	var queue_small := 0                            # small barrage missiles waiting
	var timer := 0
	var hold := 0
	var doors: Array = []

	func _init(t: int, p: Vector3, wh: bool) -> void:
		type = t
		pos = p
		warhead = wh
		if t == 0:
			n = Vector3(0, 1, 0)
			a = Vector3(1, 0, 0)
			b = Vector3(0, 0, 1)
		elif t == 2:
			n = Vector3(0, -1, 0)
			a = Vector3(1, 0, 0)
			b = Vector3(0, 0, 1)
		else:
			n = Vector3(signf(p.x), 0, 0)
			a = Vector3(0, 0, 1)
			b = Vector3(0, 1, 0)
		if t == 1:
			wa = 40.0
			wb = 16.0
		else:
			wa = 26.0
			wb = 40.0
		if wh:
			wa = 30.0
			wb = 40.0

	func door_size() -> Vector3:
		return Vector3(absf(a.x) * wa * 0.5 + absf(b.x) * wb + absf(n.x) * 1.2,
			absf(a.y) * wa * 0.5 + absf(b.y) * wb + absf(n.y) * 1.2,
			absf(a.z) * wa * 0.5 + absf(b.z) * wb + absf(n.z) * 1.2)

	func update(war) -> void:
		var busy := queue > 0 or queue_small > 0 or hold > 0
		if busy and open <= 0.0:
			G.sfx.play_at("door", war.lw(pos))       # the blast doors unlock
		if busy:
			open = minf(1.0, open + 0.1)
		else:
			open = maxf(0.0, open - 0.05)
		if (queue > 0 or queue_small > 0) and open >= 1.0:
			timer -= 1
			if timer <= 0:
				launch(war, queue > 0)
				if queue > 0:
					queue -= 1
				else:
					queue_small -= 1
				timer = 1 if warhead else 5
				hold = 50 if warhead else 34
		elif hold > 0:
			hold -= 1
		for k in doors.size():                   # the doors slide apart along a and lift a little
			var sgn := -1.0 if k == 0 else 1.0
			var off := sgn * (wa * 0.25 + wa * 0.5 * open * 0.95)
			var lift := 0.8 + 1.6 * open
			doors[k].position = pos + a * off + n * lift

	func launch(war, full: bool) -> void:
		var w: Vector3 = war.lw(pos + n * 5.0)
		var local := Vector3(n.x + randf_range(-0.15, 0.15), n.y + randf_range(-0.15, 0.15), n.z + randf_range(-0.1, 0.3))
		var dir: Vector3 = (war.global_basis * local).normalized()
		G.combat.pod_launch(w, dir, full, warhead, war.firepower)


# ================================================================= which ship
func setup(v: int) -> void:
	variant = v
	if v == 1:
		ks = 3.0
		ship_name = "ESV DAWNBREAKER"
		hull_no = "01"
		ship_class = "SUPPORT FLEET FLAGSHIP"
		length_km = 16
		rail_name = "LASER TURRETS"
		firepower = 1.0
		toughness = 0.22
		regen = 0.07
		max_speed = 14.0
		turn_rate = 0.0045
		charge_frames = 143
		present = false
		controlled = false
		cut_z = -60.0
		sh = Vector3(190, 178, 630)
		sh_cy = 40.0
		accent = Vector4(0.80, 0.62, 0.26, 0.85)    # gold
	elif v == 3:
		ks = 7.0
		ship_name = "ESV PROMETHEUS"
		hull_no = "PX-01"
		ship_class = "BATTLE CARRIER"
		length_km = 35
		rail_name = "HEAVY LASERS"
		firepower = 1.1                            # her guns and missiles; PYRPHOROS hits with combat.PYRPHOROS_POWER
		toughness = 0.1
		regen = 0.1
		max_speed = 11.0
		turn_rate = 0.0028
		charge_frames = 240
		cool_frames = 1020                         # PYRPHOROS: the collars need seventeen seconds to cool
		present = false
		controlled = false
		cut_z = 40.0
		sh = Vector3(150, 120, 545)
		sh_cy = 0.0
		accent = Vector4(0.95, 0.42, 0.12, 0.0)     # (her ember stripe is lit, not painted)
	elif v == 2:
		accent = Vector4(0.66, 0.1, 0.07, 0.9)      # red chevrons
		ship_name = "DD LANCE"
		hull_no = "21"
		ship_class = "LANCE CLASS DESTROYER"
		length_km = 3
		max_speed = 24.0                            # the fastest ships of the line (7.2 km/s), and the quickest to turn
		turn_rate = 0.012
		present = false
		controlled = false
		cut_z = 0.0
		sh = Vector3(78, 70, 300)
		sh_cy = 4.0


# ================================================================= building
func build() -> void:
	_make_materials()
	if variant == 3:
		builder = PromBuild.new(self)
	else:
		builder = FlagBuild.new(self) if variant == 1 else (DestroyerBuild.new(self) if variant == 2 else CruiserBuild.new(self))
	if variant != 2:                                 # the main gun is inside the hull: its muzzle is in the bow face
		gun_y = -builder.muzzle_y()
		gun_z0 = builder.bow_z() - builder.bore_len
		muzzle_l = Vector3(0, gun_y, builder.bow_z() + 2.0)
	_place_parts()
	_keep_clear()
	nav = _nav_points()
	var kit := MeshKit.new()
	builder.build_static(kit)
	hull_mi = MeshInstance3D.new()
	hull_mi.name = "Hull"
	hull_mi.mesh = kit.commit({"hull": mat_hull, "window": mat_window, "engine": mat_engine, "strip": mat_strip,
		"gunring": mat_ring, "bore": mat_bore, "gun": mat_gun, "bayin": mat_bayin, "field": mat_field})
	add_child(hull_mi)
	hull_mi.set_instance_shader_parameter("accent", accent)
	var hv: Array = builder.holes.duplicate()        # the hangar openings cut in the plating
	var hn := hv.size() / 3
	while hv.size() < 36:
		hv.append(Vector4.ZERO)
	mat_hull.set_shader_parameter("holes", hv.slice(0, 36))
	mat_hull.set_shader_parameter("hole_n", mini(hn, 12))
	print(ship_name, " hull: ", kit.vertex_count(), " vertices")
	_build_moving_parts()
	_build_plumes()
	_build_lights()
	_build_shield()
	_build_labels()
	scale = Vector3.ONE * ks
	position = Vector3.ZERO
	rotation = Vector3(0, yaw, 0)
	visible = present


func _make_materials() -> void:
	mat_hull = ShaderMaterial.new()
	mat_hull.shader = load("res://shaders/hull.gdshader")
	mat_hull.set_shader_parameter("uv_scale", 1.0 + (ks - 1.0) * 0.6)     # the flagship: 2.2 times the detail
	mat_window = ShaderMaterial.new()
	mat_window.shader = load("res://shaders/windows.gdshader")
	mat_window.set_shader_parameter("uv_scale", 1.0 + (ks - 1.0) * 0.5)
	mat_engine = ShaderMaterial.new()
	mat_engine.shader = load("res://shaders/engine.gdshader")
	mat_strip = ShaderMaterial.new()
	mat_strip.shader = load("res://shaders/glowstrip.gdshader")
	mat_gun = StandardMaterial3D.new()               # polished black metal: it mirrors the sky and the sun
	mat_gun.albedo_color = Color(0.03, 0.032, 0.038)
	mat_gun.vertex_color_use_as_albedo = true
	mat_gun.metallic = 1.0
	mat_gun.roughness = 0.16
	mat_gun.clearcoat_enabled = true
	mat_gun.clearcoat = 0.6
	mat_gun.clearcoat_roughness = 0.05
	mat_ring = ShaderMaterial.new()
	mat_ring.shader = load("res://shaders/gunring.gdshader")
	mat_bore = ShaderMaterial.new()
	mat_bore.shader = load("res://shaders/bore.gdshader")
	# every class has its own paint, detail style and livery bands (hull.gdshader)
	mat_hull.set_shader_parameter("style", 1 if variant == 3 else variant)
	mat_hull.set_shader_parameter("band_z", [Vector4(296, 326, 340, 347), Vector4(330, 368, 382, 388),
		Vector4(150, 178, -236, -222), Vector4(0, 0, 0, 0)][variant])
	if variant == 2:                                 # the destroyers: blue-grey
		mat_hull.set_shader_parameter("paint", Color(0.33, 0.37, 0.43))
		mat_strip.set_shader_parameter("color", Color(0.75, 0.22, 0.12))
	if variant == 1:                                 # the flagship: dark gunmetal, and its main gun charges blue-white
		mat_hull.set_shader_parameter("paint", Color(0.34, 0.36, 0.40))
		mat_strip.set_shader_parameter("color", Color(0.12, 0.42, 0.75))
		mat_ring.set_shader_parameter("glow", Color(0.45, 0.72, 1.0))
		mat_bore.set_shader_parameter("glow", Color(0.6, 0.8, 1.0))
	if variant == 3:                                 # the Prometheus: her plates carry the ivory and gunmetal, an ember stripe
		mat_hull.set_shader_parameter("paint", Color(0.66, 0.66, 0.65))
		mat_strip.set_shader_parameter("color", Color(1.0, 0.42, 0.12))
		mat_ring.set_shader_parameter("glow", Color(0.45, 0.72, 1.0))
		mat_bore.set_shader_parameter("glow", Color(0.6, 0.85, 1.0))
	mat_bayin = ShaderMaterial.new()
	mat_bayin.shader = load("res://shaders/bayroom.gdshader")
	mat_field = ShaderMaterial.new()
	mat_field.shader = load("res://shaders/field.gdshader")
	mat_field.render_priority = 1
	mat_shield = ShaderMaterial.new()
	mat_shield.shader = load("res://shaders/shield.gdshader")


## Turrets, guns and missile pods are placed once, spread all round the hull: deck edges, both sides, under the keel.
func _place_parts() -> void:
	if variant == 1:
		_place_flagship_parts()
		return
	if variant == 3:
		_place_prom_parts()
		return
	if variant == 2:
		_place_destroyer_parts()
		return
	var B = builder
	var ts := 3.5
	for s in [-1, 1]:
		for z in [-330.0, -205.0, -55.0, 95.0, 245.0]:
			turrets.append(Turret.new(Vector3(s * 76, -B.hp(2, z), z), Vector3(0, 1, 0), ts))
		for z in [-300.0, -120.0, 130.0]:
			turrets.append(Turret.new(Vector3(s * 112, -27, z), Vector3(s, 0, 0), ts))
		for z in [-400.0, -180.0, 60.0, 260.0]:
			turrets.append(Turret.new(Vector3(s * 30, -B.hp(7, z), z), Vector3(0, -1, 0), ts))
	turrets.append(Turret.new(Vector3(0, 149, -394), Vector3(0, 1, 0), ts * 1.2))    # on top of the bridge
	# two secondary MACs inside the hull: their muzzles open in the corners of the bow face, beside the main gun
	var bow: float = B.bow_z()
	for sx in [-1.0, 1.0]:
		var mac := Battery.new(0, Vector3(sx * B.mac_x, -B.muzzle_cy, bow - 120.0), Vector3(0, 0, 1), 8.0)
		mac.length = 122.0
		batteries.append(mac)
	# six broadside batteries, three on each side, between the hangars
	for s in [-1, 1]:
		for z in [-300.0, -40.0, 200.0]:
			batteries.append(Battery.new(1, Vector3(s * 118, 0, z), Vector3(s, 0, 0), 8.0))
	# and four deck turrets stepping down the bow, beside the coil trench
	for g in [[300.0, 34.0, 6.0], [365.0, 30.0, 5.4]]:
		for s in [-1, 1]:
			batteries.append(Battery.new(1, Vector3(s * g[1], -B.hp(2, g[0]), g[0]), Vector3(0, 1, 0), g[2]))
	# missile pods: on the deck, on the sides and under the keel; the warhead silo beside the tower
	for s in [-1, 1]:
		for z in [-280.0, -130.0, 20.0, 170.0]:
			pods.append(MissilePod.new(0, Vector3(s * 55, 76, z), false))
		for z in [-380.0, -210.0, 40.0]:
			pods.append(MissilePod.new(1, Vector3(s * 112, -27, z), false))
		for z in [-300.0, -60.0, 180.0]:
			pods.append(MissilePod.new(2, Vector3(s * 22, -68, z), false))
	pods.append(MissilePod.new(0, Vector3(-58, 76, -395), true))


## The flagship after her carrier refit: 4 heavy laser turrets on the deck, 36 point-defence gun turrets round the
## hull and on the flight decks, 10 broadside batteries (8 on the flight decks' outer faces, 2 on the hull aft of
## them), 26 missile pods and a warhead silo. Her two secondary MACs were removed to make room for the hangars.
func _place_flagship_parts() -> void:
	var B = builder
	var ts := 3.5
	for s in [-1, 1]:
		for z in [-400.0, -250.0, -90.0, 30.0, 170.0, 250.0, 455.0]:
			turrets.append(Turret.new(Vector3(s * (B.hp(1, z) - 12.0), -B.hp(2, z), z), Vector3(0, 1, 0), ts))
		for z in [-280.0, -120.0, 40.0, 170.0]:              # on the shoulders over the flight decks
			turrets.append(Turret.new(Vector3(s * 124.0, 59.7, z), Vector3(s * 0.6, 0.8, 0), ts))
		for z in [-200.0, 100.0]:                            # and under them
			turrets.append(Turret.new(Vector3(s * 116.0, -43.0, z), Vector3(s * 0.4, -0.92, 0), ts))
		for z in [-420.0, -260.0, -100.0, 60.0, 220.0, 360.0]:
			turrets.append(Turret.new(Vector3(s * 30, -B.hp(7, z), z), Vector3(0, -1, 0), ts))
	turrets.append(Turret.new(Vector3(0, 204, -397), Vector3(0, 1, 0), ts * 1.2))
	for z in [-160.0, 110.0]:                                # the four heavy lasers, beside the coil trench
		for s in [-1, 1]:
			batteries.append(Battery.new(2, Vector3(s * 40.0, -B.hp(2, z), z), Vector3(0, 1, 0), 11.0))
	for g in [[300.0, 38.0, 9.0], [400.0, 34.0, 8.0]]:      # and four more stepping down the bow as it narrows
		for s in [-1, 1]:
			batteries.append(Battery.new(2, Vector3(s * g[1], -B.hp(2, g[0]), g[0]), Vector3(0, 1, 0), g[2]))
	for s in [-1, 1]:
		batteries.append(Battery.new(1, Vector3(s * (B.hp(3, -435.0) + 6.0), 0, -435.0), Vector3(s, 0, 0), 9.0))
		for z in [-280.0, -140.0, 0.0, 140.0]:
			batteries.append(Battery.new(1, Vector3(s * (B.DECK_XO + 6.0), -8.0, z), Vector3(s, 0, 0), 9.0))
	for s in [-1, 1]:
		for z in [-240.0, -60.0, 30.0, 210.0, 355.0]:
			pods.append(MissilePod.new(0, Vector3(s * (52.0 if z < 300.0 else 50.0), -B.hp(2, z), z), false))
		for z in [-440.0, 300.0]:
			pods.append(MissilePod.new(1, Vector3(s * B.hp(3, z), -24, z), false))
		for z in [-350.0, -180.0, -20.0, 140.0, 300.0]:
			pods.append(MissilePod.new(2, Vector3(s * 24, -B.hp(7, z), z), false))
	pods.append(MissilePod.new(0, Vector3(-60, -B.hp(2, -300.0), -300), true))


## The Prometheus: point defence along both edges of her spine, on the engine section, the sponsons and under the
## keel; eight heavy lasers (six on the deck, two under the keel); eight broadside casemates under the flight decks;
## missile pods beside the spine and on her sides (the 80 hatches on the spine are drawn with the hull) and a warhead.
func _place_prom_parts() -> void:
	var B = builder
	var ts := 3.0
	for s in [-1, 1]:
		var z := -290.0
		while z < 470.0:
			if not (z > B.ACROPOLIS_Z.x - 12.0 and z < B.ACROPOLIS_Z.y + 12.0) and not (z > B.BANK_Z.x - 8.0 and z < B.BANK_Z.y + 8.0):
				var sp: Vector2 = B.spine_at(z)
				turrets.append(Turret.new(Vector3(s * (sp.x * 0.8 - 3.0), -sp.y, z), Vector3(0, 1, 0), ts))
			z += 46.0
		for z2 in [-450.0, -405.0]:
			turrets.append(Turret.new(Vector3(s * 38.0, -B.hp(2, z2), z2), Vector3(0, 1, 0), ts))
		for z2 in [-220.0, -60.0, 100.0]:
			turrets.append(Turret.new(Vector3(s * 90.0, -B.SPONSON_Y.x, z2), Vector3(0, 1, 0), ts))
		for z2 in [-430.0, 330.0, 420.0]:
			turrets.append(Turret.new(Vector3(s * 20.0, -B.hp(7, z2), z2), Vector3(0, -1, 0), ts))
	for z in [-278.6, -207.1]:
		for s in [-1, 1]:
			batteries.append(Battery.new(2, Vector3(s * 50.0, -B.hp(2, z), z), Vector3(0, 1, 0), 10.0))
	for s in [-1, 1]:
		batteries.append(Battery.new(2, Vector3(s * 36.0, -B.hp(2, 330.0), 330.0), Vector3(0, 1, 0), 8.0))
	batteries.append(Battery.new(2, Vector3(0, -B.hp(7, -407.0), -407.0), Vector3(0, -1, 0), 9.0))
	batteries.append(Battery.new(2, Vector3(0, -B.hp(7, 358.6), 358.6), Vector3(0, -1, 0), 7.0))
	for s in [-1, 1]:
		for z in [-199.0, -102.0, -4.0, 93.0]:
			batteries.append(Battery.new(1, Vector3(s * (B.hp(3, z) + 6.0), -20.6, z), Vector3(s, 0, 0), 8.0))
	for s in [-1, 1]:
		for z in [70.0, 130.0, 190.0, 250.0]:
			pods.append(MissilePod.new(0, Vector3(s * 50.0, -B.hp(2, z), z), false))
		for z in [200.0, 255.0, 310.0]:
			pods.append(MissilePod.new(1, Vector3(s * B.hp(3, z), 0.0, z), false))
		pods.append(MissilePod.new(2, Vector3(s * 24.0, -B.hp(7, 380.0), 380.0), false))
	pods.append(MissilePod.new(0, Vector3(-48, -B.hp(2, -340.0), -340.0), true))


## A Lance class destroyer: 16 point-defence turrets, twin rail guns along the ram bow, two deck turrets, 9 pods.
func _place_destroyer_parts() -> void:
	var B = builder
	var ts := 2.6
	for s in [-1, 1]:
		for z in [-60.0, 60.0, 160.0]:
			turrets.append(Turret.new(Vector3(s * (B.hp(1, z) - 6.0), -B.hp(2, z), z), Vector3(0, 1, 0), ts))
		for z in [-205.0, -20.0]:
			turrets.append(Turret.new(Vector3(s * B.hp(3, z), 4, z), Vector3(s, 0, 0), ts))
		for z in [-200.0, -40.0, 100.0]:
			turrets.append(Turret.new(Vector3(s * 12, -B.hp(7, z), z), Vector3(0, -1, 0), ts))
	for sx in [-1.0, 1.0]:                                     # twin rail guns along the flanks of the ram
		batteries.append(Battery.new(0, Vector3(sx * 14, 0, 70), Vector3(0, 0, 1), 6.0))
	for z in [95.0, 28.0]:                                     # two deck turrets, one behind the other
		batteries.append(Battery.new(1, Vector3(0, -B.hp(2, z), z), Vector3(0, 1, 0), 5.5))
	for s in [-1, 1]:
		for z in [-65.0, -15.0]:
			pods.append(MissilePod.new(0, Vector3(s * 16, -B.hp(2, z), z), false))
		for z in [-130.0, 140.0]:
			pods.append(MissilePod.new(1, Vector3(s * B.hp(3, z), -6, z), false))
	pods.append(MissilePod.new(0, Vector3(0, -B.hp(2, 165.0), 165), true))


## places where the small parts must not go (sketch space: y turned round)
func _keep_clear() -> void:
	var B = builder
	for t in turrets:
		B.no_parts(t.pos.x - 13, t.pos.x + 13, -t.pos.y - 13, -t.pos.y + 13, t.pos.z - 13, t.pos.z + 13)
	for b in batteries:
		if b.kind == 2:
			B.no_parts(b.pos.x - 34, b.pos.x + 34, -b.pos.y - 40, -b.pos.y + 6, b.pos.z - 34, b.pos.z + 34)
		elif b.kind == 1:
			B.no_parts(b.pos.x - b.n.x * 6, b.pos.x + b.n.x * 32, -b.pos.y - 18, -b.pos.y + 18, b.pos.z - 24, b.pos.z + 24)
		elif not B.ext_gun:                           # a MAC inside the hull: nothing on top of its tube
			B.no_parts(b.pos.x - 17, b.pos.x + 17, -b.pos.y - 17, -b.pos.y + 17, b.pos.z - 10, B.bow_z())
	for p in pods:
		var ex: float = absf(p.a.x) * p.wa + absf(p.b.x) * (p.wb * 0.5 + 3) + absf(p.n.x) * 3
		var ey: float = absf(p.a.y) * p.wa + absf(p.b.y) * (p.wb * 0.5 + 3) + absf(p.n.y) * 3
		var ez: float = absf(p.a.z) * p.wa + absf(p.b.z) * (p.wb * 0.5 + 3) + absf(p.n.z) * 3
		B.no_parts(p.pos.x - ex, p.pos.x + ex, -p.pos.y - ey, -p.pos.y + ey, p.pos.z - ez, p.pos.z + ez)
	if variant == 1:
		B.no_parts(-64, 64, -215, -88, -468, -290)                  # the tower and its flight-control gallery
		for s in [-1, 1]:
			B.no_parts(s * 96, s * 158, -60, 40, B.RAMP_A - 6, B.DECK_Z0 + 6)       # the recovery bays
			B.no_parts(s * 96, s * 158, -60, 40, B.DECK_ZF - 6, B.RAMP_F + 6)       # the launch tubes
			B.no_parts(s * 145, s * 160, -26, 2, -150, 30)                          # the name
	elif variant == 3:
		pass                                                        # (prom_build.gd keeps its own places clear)
	elif variant == 2:
		B.no_parts(-22, 22, -130, -30, -245, -80)                   # the tower and the fin
		B.no_parts(-30, 30, -60, -30, 10, 115)                      # the deck turrets
		for s in [-1, 1]:
			B.no_parts(s * 40, s * 60, -14, 12, 30, 120)            # the name
	else:
		B.no_parts(-44, 44, -160, -60, -440, -340)
		for s in [-1, 1]:
			B.no_parts(s * 108, s * 120, -48, -20, -20, 160)
	var hh: float = B.hangar_size.x * 0.5 + 4.0
	var hl: float = B.hangar_size.y * 0.5 + 4.0
	for s in [-1, 1]:
		for z in B.hangar_z:
			var x: float = B.hp(3, z)
			B.no_parts(s * (x - 4), s * (x + 8), B.hangar_y - hh, B.hangar_y + hh, z - hl, z + hl)
		for w in B.window_z:
			var zm: float = (w[0] + w[1]) * 0.5
			var y1: float = B.hp(4, zm)
			var y2: float = B.hp(5, zm)
			B.no_parts(s * (B.hp(3, zm) - 4), s * (B.hp(3, zm) + 8), lerpf(y1, y2, B.window_s.x) - 2,
				lerpf(y1, y2, B.window_s.y) + 2, w[0], w[1])
	for d in B.domes_t:
		var y: float = B.hp(2, d[1])
		B.no_parts(d[0] - 16, d[0] + 16, y - 30, y + 10, d[1] - 16, d[1] + 16)


## where the running lights and beacons sit (ship space)
func _nav_points() -> Dictionary:
	var B = builder
	if variant == 2:
		return {"side": Vector3(B.hp(3, -40.0) + 1.0, 0, -40), "bow_z": 200.0, "bow_y": 0.0, "mast": Vector3(-4, 132, -130),
			"stern": Vector3(0, 38, -252), "tip": Vector3(0, 2, 272), "bridge": Vector3(0, 92, -112)}
	if variant == 3:
		return {"side": Vector3(100.6, 5, -60), "bow_z": 470.0, "bow_y": 0.0, "mast": Vector3(0, 120.6, -64),
			"stern": Vector3(0, 50, -490), "tip": Vector3(0, 1.1, 500), "bridge": Vector3(0, 92, -64)}
	if variant == 1:
		return {"side": Vector3(150.6, 20, 80), "bow_z": 430.0, "bow_y": 20.0, "mast": Vector3(-16, 294, -404),
			"stern": Vector3(0, 84, -482), "tip": Vector3(0, 41, B.prow_tip + 2.0), "bridge": Vector3(0, 194, -355)}
	return {"side": Vector3(113, 0, 40), "bow_z": 330.0, "bow_y": 30.0, "mast": Vector3(-14, 228, -404),
		"stern": Vector3(0, 66, -472), "tip": Vector3(0, -B.prow_top.y + 1.0, B.prow_tip + 2.0), "bridge": Vector3(0, 140, -366)}


func _build_moving_parts() -> void:
	var mats := {"hull": mat_hull, "gun": mat_gun, "gunring": mat_ring, "bore": mat_bore}
	# the main gun (the flagship's is part of the hull: its node stays empty)
	var kit := MeshKit.new()
	builder.build_main_gun(kit)
	gun = Node3D.new()
	gun.name = "MainGun"
	gun_mi = MeshInstance3D.new()
	gun_mi.mesh = kit.commit(mats)
	gun.add_child(gun_mi)
	add_child(gun)
	# bow rail cannons / secondary MACs (one mesh, four nodes)
	kit = MeshKit.new()
	builder.build_rail(kit)
	var rail_mesh := kit.commit(mats)
	var bs := 9.0
	for b in batteries:
		if b.kind == 1:
			bs = b.s
	kit = MeshKit.new()
	builder.build_battery_head(kit, bs)
	var head_mesh := kit.commit(mats)
	kit = MeshKit.new()
	builder.build_battery_cradle(kit, bs)
	var cradle_mesh := kit.commit(mats)
	kit = MeshKit.new()
	builder.build_battery_barrel(kit, bs)
	var barrel_mesh := kit.commit(mats)
	kit = MeshKit.new()
	builder.build_battery_base(kit, bs, true)
	var sponson_mesh := kit.commit(mats)
	kit = MeshKit.new()
	builder.build_battery_base(kit, bs, false)
	var ring_mesh := kit.commit(mats)
	var laser_mesh: ArrayMesh = null
	for b in batteries:
		if b.kind == 2 and laser_mesh == null:
			kit = MeshKit.new()
			builder.build_laser_head(kit, b.s)
			laser_mesh = kit.commit({"hull": mat_hull, "gun": mat_gun, "strip": mat_strip})
	for b in batteries:
		b.node = Node3D.new()
		add_child(b.node)
		var mi := MeshInstance3D.new()
		if b.kind == 1:                           # fixed ring (and sponson) -> house -> cradle -> two barrels
			mi.mesh = sponson_mesh if absf(b.n.y) < 0.5 else ring_mesh
			b.node.add_child(mi)
			b.house = Node3D.new()
			b.node.add_child(b.house)
			var hm := MeshInstance3D.new()
			hm.mesh = head_mesh
			b.house.add_child(hm)
			b.cradle = Node3D.new()
			b.cradle.position = Vector3(0, 0.95 * bs, 1.05 * bs)
			b.house.add_child(b.cradle)
			var cm := MeshInstance3D.new()
			cm.mesh = cradle_mesh
			b.cradle.add_child(cm)
			for k in [-1, 1]:
				var bar := MeshInstance3D.new()
				bar.mesh = barrel_mesh
				bar.position = Vector3(k * 0.62 * bs, 0, 0.4 * bs)
				b.cradle.add_child(bar)
				b.barrels.append(bar)
			continue
		mi.mesh = rail_mesh if b.kind == 0 else laser_mesh
		b.node.add_child(mi)
	# point-defence turrets: a housing and a rotary gun each (one mesh of each, shared)
	kit = MeshKit.new()
	builder.build_turret_head(kit)
	var pd_head := kit.commit(mats)
	kit = MeshKit.new()
	builder.build_turret_gun(kit)
	var pd_gun := kit.commit(mats)
	for tu in turrets:
		tu.head = MeshInstance3D.new()
		tu.head.mesh = pd_head
		add_child(tu.head)
		tu.gun = MeshInstance3D.new()
		tu.gun.mesh = pd_gun
		add_child(tu.gun)
	# blast doors: two per pod
	for i in pods.size():
		var p = pods[i]
		var size: Vector3 = p.door_size()
		for k in 2:
			kit = MeshKit.new()
			builder.build_door(kit, size, G.hf(i * 3.7 + k + variant * 51.0))
			var d := MeshInstance3D.new()
			d.mesh = kit.commit(mats)
			add_child(d)
			p.doors.append(d)
		p.update(self)


## engine exhaust: three glowing cones per engine (core, middle, outer sheath); their length follows the throttle
func _build_plumes() -> void:
	var layers := [[0.38, 0.12, 0.55, Color(0.85, 0.92, 1.0), 2.2, 1.0], [0.85, 0.55, 0.85, Color(0.45, 0.62, 1.0), 0.9, 0.6],
		[1.05, 1.5, 1.0, Color(0.22, 0.32, 0.9), 0.35, 0.0]]
	for l in layers:
		var m := ShaderMaterial.new()
		m.shader = load("res://shaders/plume.gdshader")
		m.set_shader_parameter("color", l[3])
		m.set_shader_parameter("intensity", l[4])
		m.set_shader_parameter("diamonds", l[5])
		plume_mats.append(m)
	var sz: float = builder.stern_z()
	for e in builder.engines_t:
		var node := Node3D.new()
		node.position = Vector3(e[0], -e[1], sz - e[4] + 2.0)
		add_child(node)
		for li in layers.size():
			var l: Array = layers[li]
			var mi := MeshInstance3D.new()
			mi.mesh = cone(e[3] * l[0], e[3] * l[1], l[2], 24)
			mi.material_override = plume_mats[li]
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			node.add_child(mi)
		plumes.append([node, e])


## an open cone from radius r0 at z = 0 to r1 at z = -len (UV.y: 0 at the nozzle, 1 at the far end)
static func cone(r0: float, r1: float, length: float, seg: int) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in seg:
		var a0 := TAU * i / seg
		var a1 := TAU * (i + 1) / seg
		var p := [Vector3(cos(a0) * r0, sin(a0) * r0, 0), Vector3(cos(a1) * r0, sin(a1) * r0, 0),
			Vector3(cos(a1) * r1, sin(a1) * r1, -length), Vector3(cos(a0) * r1, sin(a0) * r1, -length)]
		var uv := [Vector2(float(i) / seg, 0), Vector2(float(i + 1) / seg, 0), Vector2(float(i + 1) / seg, 1), Vector2(float(i) / seg, 1)]
		var nr := [Vector3(cos(a0), sin(a0), 0), Vector3(cos(a1), sin(a1), 0), Vector3(cos(a1), sin(a1), 0), Vector3(cos(a0), sin(a0), 0)]
		for idx in [0, 1, 2, 0, 2, 3]:
			st.set_normal(nr[idx])
			st.set_uv(uv[idx])
			st.add_vertex(p[idx])
	return st.commit()


## the lights are placed in world space every frame (top_level), so the ship's scale never changes their reach
func _build_lights() -> void:
	engine_light = OmniLight3D.new()
	engine_light.top_level = true
	engine_light.light_color = Color(0.55, 0.66, 1.0)
	engine_light.omni_range = 1100.0 * ks
	engine_light.omni_attenuation = 1.2
	engine_light.light_cull_mask = 1
	add_child(engine_light)
	gun_light = OmniLight3D.new()
	gun_light.top_level = true
	gun_light.light_color = Color(1.0, 0.6, 0.25) if variant == 0 else Color(0.55, 0.75, 1.0)
	gun_light.omni_range = 700.0 * ks
	gun_light.light_energy = 0.0
	gun_light.light_cull_mask = 1
	add_child(gun_light)


func _build_shield() -> void:
	var sm := SphereMesh.new()
	sm.radius = 1.0
	sm.height = 2.0
	sm.radial_segments = 64
	sm.rings = 32
	shield_mi = MeshInstance3D.new()
	shield_mi.mesh = sm
	shield_mi.material_override = mat_shield
	shield_mi.scale = sh
	shield_mi.position = Vector3(0, sh_cy, 0)
	shield_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	shield_mi.visible = false
	add_child(shield_mi)
	for i in 8:
		_hits.append(Vector4(0, 1, 0, -100))


## the ship's name on both sides and its hull number on the bow shoulders
func _build_labels() -> void:
	var B = builder
	var name_pos := Vector3(112.7, 34.5, 70)
	var num_z := 262.0
	if variant == 1:
		name_pos = Vector3(B.DECK_XO + 0.7, 14, -60)
		num_z = 400.0
	elif variant == 3:
		name_pos = Vector3(B.SPONSON_X.y + 0.7, 2.0, -30)
		num_z = 420.0
	elif variant == 2:                               # where the side is straight, so the name lies flat on it
		name_pos = Vector3(B.hp(3, 75.0) + 0.8, 0, 75)     # (turned to follow the side as it narrows to the bow)
		num_z = 120.0
	for s in [-1, 1]:
		var l := Label3D.new()
		l.text = ship_name
		l.font_size = 96
		l.pixel_size = 0.17
		l.modulate = Color(0.86, 0.88, 0.9)
		l.shaded = true
		l.double_sided = false
		l.alpha_cut = Label3D.ALPHA_CUT_OPAQUE_PREPASS
		l.outline_size = 0
		var x_axis := Vector3(0, 0, -s)
		var z_axis := Vector3(s, 0, 0)
		if variant == 2:
			var zz := name_pos.z
			x_axis = Vector3(s * (B.hp(3, zz - 10.0 * s) - B.hp(3, zz + 10.0 * s)), 0, -20.0 * s).normalized()
			z_axis = x_axis.cross(Vector3.UP).normalized()
		l.basis = Basis(x_axis, z_axis.cross(x_axis), z_axis)
		l.position = Vector3(s * name_pos.x, name_pos.y, name_pos.z)
		add_child(l)
		labels.append(l)
		# the number sits on the sloping face between the deck and the side
		var pd := Vector2(B.hp(1, num_z), -B.hp(2, num_z))
		var pk := Vector2(B.hp(3, num_z), -B.hp(4, num_z))
		var e := pk - pd
		var nz := Vector3(s * -e.y, e.x, 0).normalized()
		var mid := (pd + pk) * 0.5
		var num := Label3D.new()
		num.text = hull_no
		num.font_size = 128
		num.pixel_size = 0.16
		num.modulate = Color(0.85, 0.87, 0.9)
		num.shaded = true
		num.alpha_cut = Label3D.ALPHA_CUT_OPAQUE_PREPASS
		var nx := Vector3(0, 0, -s)
		num.basis = Basis(nx, nz.cross(nx), nz)
		num.position = Vector3(s * mid.x, mid.y, num_z) + nz * 0.5
		add_child(num)
		labels.append(num)


# ================================================================= every frame
func step() -> void:
	if not present:
		return
	if wrecked:
		_drift_wreck()
		_age_damage()
		return
	if dying_t >= 0:
		_dying()
	_fly()
	_update_cannon()
	if alive and not controlled and following():
		_ai_fight()
	for p in pods:
		p.update(self)
	if shield_down > 0:
		shield_down -= 1
	elif alive:
		shield = minf(100.0, shield + regen)
	shield_flash *= 0.93
	_age_damage()


## W/S speed, A/D turn, R/F up and down (only for the ship the player commands); the autopilot in the show
func _fly() -> void:
	var m = G.main
	if not alive:                                 # dying: no power, it drifts and starts to roll
		speed *= 0.992
		climb *= 0.95
		roll += 0.0005 * (1.0 + dying_t / 100.0)
		pitch += 0.00012
		position += forward() * speed + Vector3(0, climb, 0)
		rotation = Vector3(pitch, yaw, roll)
		thrust_vis = lerpf(thrust_vis, 0.0, 0.03)
		return
	var keys: bool = controlled and not m.typing and not G.menu.visible and m.mode != "menu"
	var kw := keys and (Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP))
	var ks_ := keys and (Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN))
	var ka := keys and (Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT))
	var kd := keys and (Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT))
	var kr := keys and Input.is_key_pressed(KEY_R)
	var kf := keys and Input.is_key_pressed(KEY_F)
	if controlled and m.auto_pilot:
		var target := yaw
		if m.fire_t >= 0 or m.show_on:
			var ft: int = G.fleet.current_target()
			if ft != -2:
				target = yaw_to(G.fleet.target_pos(ft))
			elif G.fleet.enemy_t >= 0:
				target = yaw_to(G.fleet.enemy_rest)
		yaw = lerp_angle(yaw, target, 0.03 if variant == 1 else (0.02 if variant == 3 else 0.045))
		speed *= 0.95
		climb *= 0.9
		yaw_rate = 0.0
	elif not controlled and following():          # it keeps station on the flagship's flank
		_follow()
	elif not controlled:                          # holding station
		speed *= 0.97
		climb *= 0.9
		yaw_rate *= 0.9
	else:
		var turn := (1.0 if ka else 0.0) - (1.0 if kd else 0.0)
		yaw_rate = lerpf(yaw_rate, turn * turn_rate, 0.06)
		yaw += yaw_rate
		speed += ((1.0 if kw else 0.0) - (1.0 if ks_ else 0.0)) * 0.12
		speed *= 0.992
		speed = clampf(speed, -4.0, max_speed)
		climb = lerpf(climb, ((1.0 if kr else 0.0) - (1.0 if kf else 0.0)) * 4.5, 0.08)
	var p := position + forward() * speed
	p.y = clampf(p.y + climb, -6000.0, 8000.0)       # within 30-40 km of the fleet's orbit
	p.x = clampf(p.x, -230000.0, 230000.0)           # and within the map (theatre.gd: 1150 km each way)
	p.z = clampf(p.z, -230000.0, 230000.0)
	position = p
	rotation = Vector3(pitch, yaw, roll)
	var thr := 1.0 if kw else (0.1 if ks_ else 0.25)
	if not controlled:
		thr = clampf(0.25 + speed / max_speed, 0.25, 1.0)
	thrust_vis = lerpf(thrust_vis, thr, 0.1)


## when the player commands the flagship, the Meridian (if she survived) joins it; when the player commands the
## Prometheus, the Dawnbreaker does too
func following() -> bool:
	var l = G.war
	if l == self or not (l.present and l.alive) or l.wrecked:
		return false
	if l == G.flag:
		return variant == 0
	return l == G.prom and (variant == 0 or variant == 1)


## her station on the flagship we command
func _station() -> Vector3:
	if G.war == G.prom:
		return Vector3(9000, -900, -2500) if variant == 0 else Vector3(-10500, 700, -3500)
	return Vector3(3600, -400, -500)


## sail to a station on the flagship's left flank and keep it: turn towards it while far away, then hold the
## flagship's heading and speed
func _follow() -> void:
	var f = G.war
	var goal: Vector3 = f.position + Basis(Vector3.UP, f.yaw) * _station()
	var to := goal - position
	var d := Vector2(to.x, to.z).length()
	var fwd := Vector3(sin(f.yaw), 0, cos(f.yaw))
	var right := Vector3(cos(f.yaw), 0, -sin(f.yaw))   # (a bigger yaw turns towards this side)
	var want_yaw: float
	var want_speed: float
	if d > 1500.0:                                # far away: head for the station
		want_yaw = yaw_to(goal)
		want_speed = max_speed if absf(angle_difference(yaw, want_yaw)) < 0.6 else max_speed * 0.4
	else:                                         # close: hold the flagship's heading, nudge sideways and along
		want_yaw = f.yaw + clampf(to.dot(right) / 3000.0, -0.35, 0.35)
		want_speed = clampf(f.speed + clampf(to.dot(fwd) * 0.006, -6.0, 6.0), 0.0, max_speed)
	yaw = lerp_angle(yaw, want_yaw, 0.02)
	speed = lerpf(speed, want_speed, 0.03)
	climb = lerpf(climb, clampf(to.y * 0.01, -4.0, 4.0), 0.05)
	yaw_rate = 0.0


## fighting on her own: broadsides at the nearest alien ship, missile volleys from the pods, and the main gun
## when the target happens to be ahead
func _ai_fight() -> void:
	var ti: int = G.support.nearest_alien(position)
	if ti == -2:
		return
	var tp: Vector3 = G.fleet.target_pos(ti)
	if position.distance_to(tp) > 20000.0:
		return
	var tl := wl(tp)
	for b in batteries:
		b.update(tl, 20000.0 / ks)
		if b.kind == 1 and b.locked and b.cool <= 0:
			G.combat._fire_at(b, tp, self)
			b.cool = randi_range(70, 110)
	for i in turrets.size():
		turrets[i].update(tl, false, i)
	ai_missile -= 1
	if ai_missile <= 0:
		for i in 6:
			pods[randi() % (pods.size() - 1)].queue += 1
		ai_missile = randi_range(360, 520)
	ai_gun -= 1
	if ai_gun <= 0 and cannon_state == 0 and absf(angle_difference(yaw, yaw_to(tp))) < 0.2:
		start_cannon()
		ai_gun = randi_range(900, 1300)


func _update_cannon() -> void:
	if cannon_state == 1:
		if not alive:
			cannon_state = 0
			return
		cannon_t += 1
		cannon_charge = float(cannon_t) / charge_frames
		if cannon_t >= charge_frames:
			G.combat.fire_cannon(self)
			since_shot = 0
			cannon_state = 2
			cannon_t = 0
	elif cannon_state == 2:
		cannon_t += 1
		cannon_charge = clampf(1.0 - cannon_t / 40.0, 0.0, 1.0)
		if cannon_t >= cool_frames:
			cannon_state = 0
			cannon_t = 0
	else:
		cannon_charge = 0.0
	if since_shot < 5000:
		since_shot += 1
	var kick := 42.0 if builder.ext_gun else 0.0  # a gun inside the hull has no barrel to slide back
	recoil = kick * exp(-since_shot / 14.0) if since_shot < 160 else 0.0


func start_cannon() -> void:
	if not alive:
		return
	if cannon_state == 1:
		G.main.say("Main gun is already charging")
		return
	if cannon_state == 2:
		G.main.say("Main gun is cooling down")
		return
	cannon_state = 1
	cannon_t = 0
	G.sfx.play_at("charge", muzzle_world(), 3.0 if variant == 1 else 0.0, 0.7 if variant == 1 else 1.0)


# ================================================================= damage
## is this world point inside our shield (or, with the shield down, inside the hull)?
func inside_shield(w: Vector3) -> bool:
	if not present or wrecked:
		return false
	var l := wl(w)
	if shield_up():
		return pow(l.x / sh.x, 2) + pow((l.y - sh_cy) / sh.y, 2) + pow(l.z / sh.z, 2) < 1.0
	return pow(l.x / (sh.x * 0.72), 2) + pow((l.y - sh_cy) / (sh.y * 0.62), 2) + pow(l.z / (sh.z * 0.82), 2) < 1.0


func shield_up() -> bool:
	return shield > 0.0 and alive and shield_down == 0


## something hit us at w: the shield lights up there. With the shield gone the hull takes the hit; what the shield
## could not hold goes through as well.
func shield_struck(w: Vector3, dmg: float) -> void:
	if not present or wrecked:
		return
	dmg *= toughness
	if shield_up():
		var take := minf(shield, dmg)
		shield -= take
		_ripple(w, 1.0)
		G.sfx.play_at("shield", w, 2.0, 0.8 if variant == 0 else 0.6)
		G.fx.blast(w, 110 * sqrt(ks), 26, Color8(120, 200, 255))
		if shield <= 0.0:
			_shield_failed()
			if dmg - take > 0.5:
				hull_hit(w, dmg - take)
	else:
		hull_hit(w, dmg)


func _shield_failed() -> void:
	shield = 0.0
	shield_down = 360 if variant == 0 else 300
	shield_flash = 1.0
	G.main.say(ship_name + ": shield down!")
	if controlled:
		G.sfx.play_at("alarm", G.cam.global_position, 0.0)


## the shield bubble lights up round w (and a ripple runs from there)
func _ripple(w: Vector3, amount: float) -> void:
	shield_flash = maxf(shield_flash, amount)
	var l := wl(w) - Vector3(0, sh_cy, 0)
	var u := Vector3(l.x / sh.x, l.y / sh.y, l.z / sh.z).normalized()
	_hits[_hit_next] = Vector4(u.x, u.y, u.z, G.tick / 60.0)
	_hit_next = (_hit_next + 1) % _hits.size()


## a hit on the bare hull: a crater, an explosion, maybe a fire. dmg is already reduced by the armour.
func hull_hit(w: Vector3, dmg: float) -> void:
	var sp := surface_local(wl(w))
	var at := lw(sp)
	add_burn(sp, clampf(10.0 + dmg * 2.2, 12.0, 34.0))
	G.fx.blast(at, (90.0 + dmg * 14.0) * sqrt(ks), 34, Color8(255, 185, 110))
	G.fx.shards(at, 6, 3.0 * sqrt(ks), 1.0 * sqrt(ks))
	G.sfx.play_at("boom_m", at, 2.0)
	if controlled:
		G.main.hit_shake = maxf(G.main.hit_shake, 6.0 + dmg)
	if randf() < 0.45:
		add_fire(sp, randf_range(14.0, 26.0))
	if not alive:
		return
	hull = maxf(0.0, hull - dmg)
	if hull <= 0.0:
		start_dying()
	elif hull < 35.0 and not warned:
		warned = true
		G.main.say(ship_name + ": hull integrity critical!")
		if controlled:
			G.sfx.play_at("alarm", G.cam.global_position, 0.0)


## the nearest point on the hull to a point in ship space (on the box round each slice of the hull)
func surface_local(l: Vector3) -> Vector3:
	var B = builder
	var z := clampf(l.z, B.stern_z() + 8.0, B.bow_z() - 12.0)
	var top: float = -B.hp(2, z)
	var bot: float = -B.hp(7, z)
	var w: float = B.hp(3, z)
	var cy := (top + bot) * 0.5
	var d := Vector2(l.x, l.y - cy)
	if d.length() < 0.01:
		d = Vector2(0, 1)
	var sx := w / maxf(absf(d.x), 0.001)
	var sy := ((top - cy) if d.y > 0.0 else (cy - bot)) / maxf(absf(d.y), 0.001)
	var s := minf(sx, sy)
	return Vector3(d.x * s, cy + d.y * s, z)


func random_surface_local() -> Vector3:
	var B = builder
	var z := randf_range(B.stern_z() + 30.0, B.bow_z() - 40.0)
	var a := randf() * TAU
	return surface_local(Vector3(cos(a) * 400.0, sh_cy + sin(a) * 400.0, z))


## a scorched crater (radius in ship units). A new one close to an old one makes the old one bigger and hotter.
func add_burn(p: Vector3, r: float) -> void:
	for i in burns.size():
		var b: Vector4 = burns[i]
		var c := Vector3(b.x, b.y, b.z)
		var br := floorf(b.w)
		if c.distance_to(p) < br * 0.6:
			burns[i] = Vector4(b.x, b.y, b.z, minf(br + r * 0.25, 60.0) + 0.99)
			_burns_dirty = true
			return
	if burns.size() >= 24:
		var coolest := 0
		for i in burns.size():
			if fmod(burns[i].w, 1.0) < fmod(burns[coolest].w, 1.0):
				coolest = i
		burns.remove_at(coolest)
	burns.append(Vector4(p.x, p.y, p.z, floorf(r) + 0.99))
	_burns_dirty = true


func add_fire(p: Vector3, size: float) -> void:
	if fires.size() > 40:
		fires.pop_front()
	var life := randi_range(700, 1600)
	fires.append([p, size, life, life, randf()])


## craters cool down; fires burn out
func _age_damage() -> void:
	if G.tick % 6 == 0 and burns.size() > 0:
		for i in burns.size():
			var b: Vector4 = burns[i]
			var heat := fmod(b.w, 1.0)
			var floor_heat := 0.3 if wrecked or dying_t >= 0 else 0.12
			if heat > floor_heat:
				burns[i] = Vector4(b.x, b.y, b.z, floorf(b.w) + maxf(floor_heat, heat - 0.012))
		_burns_dirty = true
	for i in range(fires.size() - 1, -1, -1):
		fires[i][2] -= 1
		if fires[i][2] <= 0:
			fires.remove_at(i)


## the alien beam: where it hits us (world space). k 0..1 = how far it has swept along its scar
func beam_point(k: float, sd: float, from: Vector3) -> Vector3:
	if shield_up():                     # it stops on the shield, on the side facing the gun
		var d := (wl(from) - Vector3(0, sh_cy, 0))
		var u := Vector3(d.x / sh.x, d.y / sh.y, d.z / sh.z).normalized()
		return lw(Vector3(u.x * sh.x, sh_cy + u.y * sh.y, u.z * sh.z) * 0.98)
	var lf := wl(from)
	var side := signf(lf.x) if absf(lf.x) > 1.0 else 1.0
	var B = builder
	var za: float = lerpf(B.stern_z() + 120.0, B.bow_z() - 260.0, G.hf(sd))
	var zb := za + 220.0 * (1.0 if G.hf(sd + 1.0) < 0.5 else -1.0)
	var z := lerpf(za, zb, k)
	var ya := lerpf(-30.0, 60.0, G.hf(sd + 2.0))
	return lw(surface_local(Vector3(side * 500.0, ya + 40.0 * sin(k * 5.0), z)))


## one frame of the alien beam on us
func beam_burn(at: Vector3, frame: int) -> void:
	if not present or wrecked:
		return
	var dm: float = G.fleet.dmg_mul
	if shield_up():
		shield = maxf(0.0, shield - 0.85 * toughness * dm)
		shield_flash = maxf(shield_flash, 0.55)
		if frame % 6 == 0:
			_ripple(at, 0.7)
		if frame % 10 == 0:
			G.fx.blast(at, 160 * sqrt(ks), 22, Color8(150, 255, 230))
		if frame % 45 == 0:
			G.sfx.play_at("shield", at, 4.0, 0.6)
		if shield <= 0.0:
			_shield_failed()
		return
	var l := surface_local(wl(at))
	if frame % 9 == 0:
		add_burn(l, 22.0)
	if frame % 7 == 0:
		G.fx.blast(at, randf_range(110, 220) * sqrt(ks), 30, Color8(255, 190, 120))
		G.fx.shards(at, 4, 4.0 * sqrt(ks), 1.2 * sqrt(ks))
	if frame % 30 == 0:
		G.sfx.play_at("boom_m", at, 3.0, randf_range(0.8, 1.0))
		add_fire(l, randf_range(18.0, 30.0))
	if controlled:
		G.main.hit_shake = maxf(G.main.hit_shake, 3.5)
	if alive:
		hull = maxf(0.0, hull - 0.22 * toughness * dm)
		if hull <= 0.0:
			start_dying()
		elif hull < 35.0 and not warned:
			warned = true
			G.main.say(ship_name + ": hull integrity critical!")


func start_dying() -> void:
	if not alive:
		return
	alive = false
	dying_t = 0
	shield = 0.0
	cannon_state = 0
	G.main.say(ship_name + ": reactor breach - all hands abandon ship!")
	G.sfx.play_at("alarm", G.cam.global_position, 2.0)
	for p in pods:
		p.queue = 0
		p.queue_small = 0


## five seconds of explosions running along the hull, the lights failing, the engines dying
func _dying() -> void:
	dying_t += 1
	lights_k = clampf(1.0 - dying_t / 260.0, 0.0, 1.0) * (0.3 + 0.7 * float(randf() > 0.25))
	var every := 14 if dying_t < 150 else 7
	if dying_t % every == 0:
		var l := random_surface_local()
		var at := lw(l)
		G.fx.blast(at, randf_range(120, 280) * sqrt(ks), 40, Color8(255, 180, 100))
		G.fx.shards(at, 10, 4.5 * sqrt(ks), 1.6 * sqrt(ks))
		G.sfx.play_at("boom_l" if randf() < 0.4 else "boom_m", at, 2.0, randf_range(0.8, 1.05))
		add_burn(l, randf_range(18, 34))
		if randf() < 0.6:
			add_fire(l, randf_range(18, 32))
		G.main.hit_shake = maxf(G.main.hit_shake, 3.0 if not controlled else 7.0)
	if dying_t >= DIE_FRAMES:
		_break_up()


## the reactor goes: a huge flash, and the ship breaks in two
func _break_up() -> void:
	wrecked = true
	wreck_t = 0
	dying_t = -1
	var core := lw(Vector3(0, 0, cut_z))
	G.fx.blast(core, 1600 * ks, 140, Color8(255, 240, 220))
	G.fx.blast(core, 900 * ks, 110, Color8(140, 200, 255))
	G.fx.blast(core, 420 * ks, 70, Color8(255, 255, 255))
	G.fx.shards(core, 260, 9.0 * sqrt(ks), 2.4 * sqrt(ks))
	G.fx.explode(core, 0, 10, 1.4, 900 * ks, yaw, 0.55 * ks)
	G.sfx.play_at("nuke", core, 8.0, 0.75)
	G.main.flash = maxf(G.main.flash, 0.9)
	G.main.hit_shake = maxf(G.main.hit_shake, 22.0)
	G.main.say(ship_name + " has been destroyed")
	for side in [1, -1]:
		pieces.append(_make_piece(side))
	visible = false
	for f in fires:                                # the fires keep burning on the halves
		f[2] = maxi(f[2], 900)
	for i in 10:
		add_fire(Vector3(randf_range(-60, 60), randf_range(-40, 50), cut_z + randf_range(-30, 30)), randf_range(24, 40))


func _make_piece(side: int) -> Dictionary:
	var B = builder
	var cz: float = (cut_z + B.bow_z()) * 0.5 if side > 0 else (B.stern_z() + cut_z) * 0.5
	var center := Vector3(0, 0, cz)
	var pivot := Node3D.new()
	G.main.add_child(pivot)
	pivot.global_transform = global_transform * Transform3D(Basis.IDENTITY, center)
	var content := Node3D.new()
	content.position = -center
	pivot.add_child(content)
	var mi := MeshInstance3D.new()
	mi.mesh = hull_mi.mesh
	content.add_child(mi)
	mi.set_instance_shader_parameter("cut_side", float(side))
	mi.set_instance_shader_parameter("cut_z", cut_z)
	mi.set_instance_shader_parameter("ember", 1.0)
	mi.set_instance_shader_parameter("accent", accent)
	if side > 0 and builder.ext_gun:               # a gun lying on the deck tears loose with the front half
		var g := MeshInstance3D.new()
		g.mesh = gun_mi.mesh
		g.transform = gun.transform
		content.add_child(g)
	for l: Node3D in labels:
		if (l.position.z > cut_z) == (side > 0):
			var t := l.transform
			remove_child(l)
			content.add_child(l)
			l.transform = t
	var b := global_basis
	var vel := forward() * speed + (b * Vector3(0.0, 0.12 * side, float(side))).normalized() * (1.5 if side > 0 else 1.1) * ks
	var axis := (b * (Vector3(1.0, 0.25, 0.1) if side > 0 else Vector3(-0.5, 1.0, 0.3))).normalized()
	pivot.reset_physics_interpolation()
	return {"pivot": pivot, "mi": mi, "center": center, "vel": vel, "axis": axis,
		"spin": 0.0011 if side > 0 else -0.0008, "side": side}


func _drift_wreck() -> void:
	wreck_t += 1
	var mid := Vector3.ZERO
	for p in pieces:
		var pv: Node3D = p["pivot"]
		pv.position += p["vel"]
		p["vel"] *= 0.9975
		pv.rotate(p["axis"], p["spin"])
		mid += pv.position * 0.5
		if wreck_t % 20 == 0:
			p["mi"].set_instance_shader_parameter("ember", maxf(0.3, 1.0 - wreck_t / 2400.0))
	position = mid                                 # the camera keeps looking at the wreck
	if wreck_t % 37 == 0 and wreck_t < 1500:       # now and then something else goes up
		var l := random_surface_local()
		var at := local_to_world(l)
		G.fx.blast(at, randf_range(80, 200) * sqrt(ks), 36, Color8(255, 170, 90))
		G.fx.shards(at, 5, 3.0 * sqrt(ks), 1.2 * sqrt(ks))
		G.sfx.play_at("boom_m", at, -2.0, 0.85)


## a point in ship space -> world space, also when the ship lies in two pieces
func local_to_world(p: Vector3) -> Vector3:
	if not wrecked or pieces.is_empty():
		return lw(p)
	var piece: Dictionary = pieces[0] if p.z > cut_z else pieces[1]
	return piece["pivot"].global_transform * (p - piece["center"])


# ================================================================= the picture
## moves the nodes of the moving parts to where the game says they are (after the weapons have been updated)
func sync_visuals() -> void:
	if not present:
		return
	var t := G.tick / 60.0
	if _burns_dirty:
		_burns_dirty = false
		var arr: Array = []
		for b in burns:
			arr.append(b)
		while arr.size() < 24:
			arr.append(Vector4.ZERO)
		mat_hull.set_shader_parameter("burns", arr)
		mat_hull.set_shader_parameter("burn_n", burns.size())
	if wrecked:
		return
	scale = Vector3(ks, ks, ks * stretch)
	var lk := lights_k if (not alive or variant == 3) else 1.0
	mat_hull.set_shader_parameter("lights", lk)
	mat_window.set_shader_parameter("lights", lk)
	mat_strip.set_shader_parameter("power", lk)
	mat_bayin.set_shader_parameter("lights", lk)
	mat_field.set_shader_parameter("lights", lk)
	mat_engine.set_shader_parameter("power", lk if not alive else 1.0)
	gun.position = Vector3(0, gun_y, gun_z0 - recoil)
	mat_ring.set_shader_parameter("charge", cannon_charge)
	mat_bore.set_shader_parameter("charge", cannon_charge)
	gun_light.global_position = lw(muzzle_l + Vector3(0, 0, 20))
	gun_light.light_energy = 10.0 * cannon_charge * cannon_charge
	for b in batteries:
		if b.kind == 0:
			b.node.position = Vector3(b.pos.x, b.pos.y, b.pos.z - b.recoil)
		elif b.kind == 1:
			b.node.transform = Transform3D(b.bb, b.pivot())
			b.house.rotation = Vector3(0, b.yaw, 0)
			b.cradle.rotation = Vector3(-b.pitch, 0, 0)
			for k in b.barrels.size():
				var sgn := -1 if k == 0 else 1
				var r: float = b.recoil if sgn == b.side else b.recoil * 0.3
				b.barrels[k].position = Vector3(sgn * 0.62 * b.s, 0, 0.4 * b.s - r)
		else:
			b.node.transform = Transform3D(basis_toward(b.aim, Vector3.UP), b.pivot())
	for tu in turrets:
		var bs: Basis = basis_toward(tu.aim, tu.n) * Basis.from_scale(Vector3.ONE * tu.s)
		var pv: Vector3 = tu.pivot()
		tu.head.transform = Transform3D(bs, pv)
		tu.gun.transform = Transform3D(bs * Basis(Vector3(0, 0, 1), tu.spin), pv + bs * Vector3(0, -0.12, 1.0))
	var pulse := 1.0 + 0.08 * sin(G.tick * 0.2)
	var dead_k := 1.0 if alive else (0.0 if randf() < 0.3 else thrust_vis)
	for pl in plumes:
		var e: Array = pl[1]
		var big: float = e[3] / 27.0
		var length: float = (110.0 + 360.0 * thrust_vis) * pulse * sqrt(big) * dead_k
		pl[0].visible = length > 1.0
		pl[0].scale = Vector3(1, 1, maxf(length, 0.01))
	for m in plume_mats:
		m.set_shader_parameter("t", t)
	mat_engine.set_shader_parameter("thrust", thrust_vis)
	mat_engine.set_shader_parameter("t", t)
	mat_strip.set_shader_parameter("t", t)
	engine_light.global_position = lw(Vector3(0, 0, builder.stern_z() - 130.0))
	engine_light.light_energy = (2.0 + 6.0 * thrust_vis) * (1.0 if alive else dead_k * 0.5)
	shield_mi.visible = shield_flash > 0.01 or _recent_hit(t)
	if shield_mi.visible:
		mat_shield.set_shader_parameter("flash", shield_flash)
		mat_shield.set_shader_parameter("now", t)
		mat_shield.set_shader_parameter("hits", _hits)


func _recent_hit(t: float) -> bool:
	for h in _hits:
		if t - h.w < 2.0:
			return true
	return false


## a basis whose +z points along f (the up_hint decides how it is rolled)
static func basis_toward(f: Vector3, up_hint: Vector3) -> Basis:
	var z := f.normalized()
	var h := up_hint.normalized()
	if absf(z.dot(h)) > 0.98:
		h = Vector3(0, 0, 1) if absf(z.z) < 0.9 else Vector3(1, 0, 0)
	var x := h.cross(z).normalized()
	var y := z.cross(x)
	return Basis(x, y, z)


# ================================================================= helpers used by everything else
func forward() -> Vector3:
	return Vector3(sin(yaw), 0, cos(yaw))


## ship space -> world space
func lw(v: Vector3) -> Vector3:
	return global_transform * v


## world space -> ship space
func wl(w: Vector3) -> Vector3:
	return global_transform.affine_inverse() * w


func yaw_to(target: Vector3) -> float:
	return atan2(target.x - position.x, target.z - position.z)


## where PYRPHOROS' beam starts and which way it goes (combat.gd lances)
func beam_from() -> Vector3:
	return muzzle_world()


func beam_dir() -> Vector3:
	return forward()


func muzzle_world() -> Vector3:
	return lw(muzzle_l)


## the ship's length in world units (for the camera, the radar and the aliens' aim)
func world_len() -> float:
	return 950.0 * ks


## lights that are not part of a mesh: running lights, beacons, nozzle glows, tracers, muzzle flashes, fires
func glow(fx) -> void:
	if not present:
		return
	_draw_fires(fx)
	if wrecked:
		return
	var k := ks
	var power := (lights_k if variant == 3 else 1.0) if alive else lights_k
	var pulse := 1.0 + 0.08 * sin(G.tick * 0.2)
	var sz: float = builder.stern_z()
	var eng_k := 1.0 if alive else (0.0 if randf() < 0.4 else thrust_vis)
	for e in builder.engines_t:
		var a := lw(Vector3(e[0], -e[1], sz - e[4]))
		fx.spr(a, (40.0 * pulse + 10.0) * e[3] / 62.0 * k, Color8(170, 205, 255), 200 * eng_k, 1.2)
		fx.spr(a, e[3] * 3.0 * k, Color8(100, 140, 255), 50 * eng_k, 0.6)
	if power > 0.2:
		var sd: Vector3 = nav["side"]
		if G.tick % 80 < 40:                      # red on the left (port) side, green on the right
			fx.spr(lw(Vector3(-sd.x, sd.y, sd.z)), 9 * k, Color8(255, 50, 50), 230 * power, 3.0)
			fx.spr(lw(sd), 9 * k, Color8(50, 255, 90), 230 * power, 3.0)
		var bz: float = nav["bow_z"]
		for s in [-1, 1]:
			var w := lw(Vector3(s * (builder.hp(3, bz) + 1), nav["bow_y"], bz))
			fx.spr(w, 12 * k, Color8(255, 50, 50) if s < 0 else Color8(50, 255, 90), 235 * power, 2.5)
		_strobe(fx, lw(nav["mast"]), Color8(255, 60, 60), 70, 0, k)
		_strobe(fx, lw(nav["stern"]), Color8(255, 255, 255), 90, 20, k)
		_strobe(fx, lw(nav["tip"]), Color8(255, 255, 255), 80, 40, k)
		fx.spr(lw(nav["bridge"]), 22 * k, Color8(255, 236, 200), 120 * power, 1.5)
	if cannon_charge > 0.0:                       # the muzzle glows while the main gun charges
		var m := muzzle_world()
		if variant == 0:
			fx.spr(m, 40 + 140 * cannon_charge, Color8(255, 170, 80), 220 * cannon_charge, 2.5)
		else:
			fx.spr(m, (60 + 160 * cannon_charge) * k, Color8(150, 200, 255), 230 * cannon_charge, 2.8)
			fx.spr(m, 30 * k * cannon_charge, Color8(255, 255, 255), 255 * cannon_charge, 4.0)
	if since_shot < 30:                           # the main gun's muzzle flash
		var f := 1.0 - since_shot / 30.0
		var m := muzzle_world()
		var c := Color8(255, 200, 120) if variant == 0 else Color8(170, 215, 255)
		fx.spr(m, 260 * k * f, c, 255 * f, 3.0)
		fx.spr(m + forward() * 160 * k * (1.0 - f), 160 * k * f, Color8(255, 255, 255), 220 * f, 3.0, 2, 0.3)
	for t in turrets:                             # point-defence tracers
		if t.flash < 0.25:
			continue
		var a := lw(t.pos + t.aim * 4.5 * t.s)
		var l := randf_range(700, 1400) if G.combat.guns_hot else randf_range(260, 520)
		var b := lw(t.pos + t.aim * l / k)
		fx.ribbon(a, b, 3.2 * k, Color8(255, 215, 120), 230 * t.flash, 2.5)
		fx.spr(a, 16 * t.flash * k, Color8(255, 235, 180), 230 * t.flash, 2.5)
	for b in batteries:                           # muzzle flashes and hot barrels
		if b.kind == 0 and b.heat > 0.03:
			fx.spr(lw(b.muzzle()), (10 + 14 * b.heat) * k, Color8(120, 190, 255), 200 * b.heat, 2.0)
		if b.flash < 0.12:
			continue
		var w := lw(b.muzzle())
		if b.kind == 0:
			fx.spr(w, 75 * b.flash * k, Color8(150, 205, 255), 230 * b.flash, 3.0)
			fx.spr(w, 26 * b.flash * k, Color8(255, 255, 255), 255 * b.flash, 4.0)
		else:
			fx.spr(w, 50 * b.flash * k, Color8(255, 190, 110), 230 * b.flash, 3.0)
			fx.spr(w, 17 * b.flash * k, Color8(255, 250, 235), 255 * b.flash, 4.0)


## the fires on a burning hull: flickering fireballs, with a bright heart
func _draw_fires(fx) -> void:
	var k := sqrt(ks)
	for f in fires:
		var fade: float = clampf(f[2] / 120.0, 0.0, 1.0) * clampf((f[3] - f[2]) / 20.0, 0.0, 1.0)
		var w: Vector3 = local_to_world(f[0])
		var fl := 0.8 + 0.3 * sin(G.tick * 0.37 + f[4] * 40.0) * sin(G.tick * 0.23 + f[4] * 17.0)
		var size: float = f[1] * ks * fl
		fx.spr(w, size * 2.2, Color8(255, 120, 40), 150 * fade, 2.0, 2, f[4] + G.tick * 0.004)
		fx.spr(w, size * 0.9, Color8(255, 210, 140), 220 * fade, 3.0)
		if G.tick % 3 == 0 and randf() < 0.15:
			fx.spr(w + G.rand_dir() * size, 8.0 * k, Color8(255, 220, 160), 255 * fade, 3.0)


func _strobe(fx, w: Vector3, c: Color, period: int, offset: int, k: float) -> void:
	var t := (G.tick + offset) % period
	var on := 1.0 if (t < 4 or (t > 9 and t < 13)) else 0.1
	fx.spr(w, (9 + 12 * on) * k, c, 240 * on, 3.0)


# ================================================================= starting again
func reset() -> void:
	for p in pieces:                               # the wreck goes; the name comes back to the ship
		var pv: Node3D = p["pivot"]
		for l: Node3D in labels:
			if l.get_parent() != self and is_instance_valid(l):
				var t := l.transform
				l.get_parent().remove_child(l)
				add_child(l)
				l.transform = t
		pv.queue_free()
	pieces.clear()
	position = Vector3.ZERO
	yaw = BASE_YAW
	roll = 0.0
	pitch = 0.0
	stretch = 1.0
	rotation = Vector3(0, yaw, 0)
	speed = 0.0
	climb = 0.0
	yaw_rate = 0.0
	cannon_state = 0
	cannon_t = 0
	cannon_charge = 0.0
	since_shot = 999
	recoil = 0.0
	shield = 100.0
	shield_down = 0
	shield_flash = 0.0
	hull = 100.0
	alive = true
	dying_t = -1
	wrecked = false
	warned = false
	lights_k = 1.0
	thrust_vis = 0.25
	burns.clear()
	fires.clear()
	_burns_dirty = true
	for i in _hits.size():
		_hits[i] = Vector4(0, 1, 0, -100)
	for p in pods:
		p.queue = 0
		p.queue_small = 0
	if variant == 1 or variant == 3:
		present = false
		controlled = false
	else:
		present = true
		controlled = true
	visible = present
	scale = Vector3.ONE * ks
	reset_physics_interpolation()
