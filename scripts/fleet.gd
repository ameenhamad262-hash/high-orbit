extends Node3D
## fleet.gd - the alien fleet: humanity's last stand.
##
## J starts a jump sequence that takes about 12 seconds: five destroyers (3 km) drop out of hyperspace first, then
## three battleships (6 km), and the carrier (15 km) comes last. The battleships take station round the carrier;
## the destroyers break away and circle our ships to attack them. Every ship has its own energy shield (invisible until
## it is hit) and hull, fires plasma bolts, and can be destroyed. When the carrier dies, the escorts left jump away.
##
## The fleet is far stronger than one cruiser: the destroyers fire light plasma, the battleships and the carrier fire
## heavy bolts that the point-defence guns cannot stop, and the carrier has a beam weapon in its horn that burns
## through a shield in a couple of seconds and cuts a glowing scar along the hull behind it.
##
## Targets: -1 = the carrier, 0.. = an escort. T picks the next one; the weapons go for the picked ship (or the nearest).
## Subsystems: the carrier and the battleships have parts that can be knocked out once their shield is down - Y picks
## one on the current target and the weapons aim at it. Hull hits near a part wear it down:
##   carrier ...... BEAM HORN (no more beam), HANGAR BAYS (no more Shards), PLASMA BATTERIES (no more volleys),
##                  SHIELD GENERATOR (the shield is gone for good)
##   battleship ... PLASMA BATTERIES (it stops firing), ENGINES (it cannot move)
## The missions (mission.gd) choose what jumps in: start_fleet() takes the escorts' classes and whether the carrier
## comes, add_group() brings more ships in from any direction while the battle goes on, and the multipliers below make
## the fleet tougher or hit harder.
## The ships are hard alien metal: faceted hulls, armour slabs, blade wings, engine blocks (alien_build.gd).
## Class: Escort (in an Array).

const MeshKit = preload("res://scripts/mesh_kit.gd")
const AlienBuild = preload("res://scripts/alien_build.gd")
const CARRIER_SCALE := 3000.0 / 1400.0          # the carrier is built 1400 units long and shown 3000 long (15 km)
const CARRIER_JUMP_AT := 600                    # the carrier jumps 10 seconds after the first destroyer
const FLEET_SLOTS := [                          # where each escort sits, relative to the carrier (fleet space)
	Vector3(-1600, -200, 2600), Vector3(1600, 200, 2600), Vector3(-700, 700, 3400), Vector3(700, -700, 3400), Vector3(0, 0, 4200),
	Vector3(-2800, 300, 200), Vector3(2800, -300, 200), Vector3(0, 1600, -600)]
const JUMP_AT := [0, 30, 60, 90, 120, 260, 320, 380]
# glow points (sketch space: y down) - x, y, z, size, r, g, b
const DESTROYER_GLOW := [[-46, 16, -302, 46, 120, 255, 215], [46, 16, -302, 46, 120, 255, 215], [0, 2, 300, 30, 190, 255, 240],
	[-172, 2, -204, 14, 150, 255, 230], [172, 2, -204, 14, 150, 255, 230]]
const BATTLESHIP_GLOW := [[-48, -38, -692, 58, 120, 255, 215], [48, -38, -692, 58, 120, 255, 215], [-48, 38, -692, 58, 120, 255, 215],
	[48, 38, -692, 58, 120, 255, 215], [0, 0, 656, 52, 190, 255, 240], [0, -150, -140, 26, 150, 255, 230], [0, -150, 160, 26, 150, 255, 230]]
const CARRIER_GLOW := [[-110, 0, -772, 110, 120, 255, 215], [0, 0, -772, 120, 120, 255, 215], [110, 0, -772, 110, 120, 255, 215],
	[-360, 0, -462, 70, 120, 255, 215], [360, 0, -462, 70, 120, 255, 215], [-140, -170, -380, 24, 150, 255, 230],
	[140, -170, -380, 24, 150, 255, 230], [-140, -170, 150, 24, 150, 255, 230], [140, -170, 150, 24, 150, 255, 230],
	[0, -100, 788, 60, 190, 255, 240], [-360, 0, 304, 60, 120, 230, 255], [360, 0, 304, 60, 120, 230, 255]]
const BEAM_FROM := Vector3(0, 100, 800)         # the beam leaves the tip of the horn (carrier model space)
const CARRIER_SUBS := [["BEAM HORN", Vector3(0, 90, 690)], ["HANGAR BAYS", Vector3(0, -50, 180)],
	["PLASMA BATTERIES", Vector3(0, 60, -180)], ["SHIELD GENERATOR", Vector3(0, 110, -420)]]
const SHIP_SUBS := [["PLASMA BATTERIES", 0.34], ["ENGINES", -0.46]]     # battleship: name, where along its length
const BEAM_CHARGE := 110
const BEAM_FIRE := 270

var enemy_start := Vector3(26000, -900, -9000)   # where the fleet jumps in (about 137 km away)
var enemy_rest := Vector3(12000, 400, -3000)     # where the carrier stops (about 62 km from the warship)
var enemy_t := -1                                # frames since the carrier jumped in (-1 = not here)
var enemy_alive := false
var enemy_shield := 100.0
var enemy_hull := 100.0
var enemy_yaw := 0.0
var boom_t := -1                                 # frames since the carrier blew up
var boom_pos := Vector3.ZERO
var kill_pending := false                        # a fatal hit marks this; combat.gd destroys the carrier after its loops
var bolt_timer := 200
var fleet_t := -1                                # frames since J (-1 = no fleet coming)
var escorts: Array = []
var tgt_sel := -1
const PART0 := -10                               # target ids at and below this are TARTARUS's parts (part k = PART0 - k)
var last_hit := -2                               # which ship hits_enemy() found
var ring_angle := 0.0
var beam_t := -1                                 # -1 idle; then charging, then firing
var beam_cool := 540
var beam_tgt = null
var beam_seed := 0.0
var beam_hit := Vector3.ZERO
var face_yaw := 0.0                              # where the carrier wants to point
var with_carrier := true                         # does the carrier jump in after the escorts?
var escort_mul := 1.0                            # escorts' shield and hull
var carrier_armor := 1.0                         # the carrier's hull takes this many times less damage
var held: Array = []                             # alien arrivals held back while the ENEMIES switch is off
var carrier_pd := 1.0                            # the share of missiles that get through its point defence
var carrier_floor := 0.0                         # its hull cannot be shot below this (THROUGH THE BREACH: she must live)
var dmg_mul := 1.0                               # how hard alien plasma and the beam hit our ships
var carrier_regen := 0.0                         # shield the carrier gets back per frame, 4 s after its last hit
var _since_hit := 0
var kills := 0                                   # alien ships destroyed (the mission's score)
var carrier_subs := [100.0, 100.0, 100.0, 100.0] # its parts (CARRIER_SUBS): 0 = knocked out
var sub_sel := -1                                # the part of the current target the weapons aim at (-1 the whole ship)
var last_jump := 0                               # fleet_t when the last escort jumps in

var carrier: Node3D
var halo: Node3D
var orbs: Array = []
var carrier_shield: MeshInstance3D
var carrier_shield_mat: ShaderMaterial
var carrier_hits: Array = []
var mat_alien: ShaderMaterial
var destroyer_mesh: ArrayMesh
var battleship_mesh: ArrayMesh


# ================================================================= Escort
class Escort:
	var kind: int                                # 0 destroyer, 1 battleship
	var slot: int
	var start: Vector3
	var rest: Vector3
	var pos: Vector3
	var vel := Vector3.ZERO
	var yaw: float
	var len: float
	var jump_at: int
	var t := -1
	var alive := false
	var gone := false
	var shield: float
	var hull: float
	var max_shield: float
	var max_hull: float
	var flash := 0.0
	var bolt_timer: int
	var orbit_a: float
	var orbit_r: float
	var orbit_h: float
	var boom_t := -1
	var tgt = null                               # the ship of ours it is attacking
	var retarget := 0
	var orbit_c := Vector3.ZERO
	var leaving := false
	var leave_t := 0
	var leave_fx = null
	var leave_fx_t := -1
	var subs: Array = []                         # battleships: their parts (SHIP_SUBS), 0 = knocked out
	var post := Vector3.ZERO                     # a place it is attacking (a station): it stays by it ...
	var post_on := false                         # ... and only turns on our ships that come within 225 km of it
	var post_ax := 0.0                           # a big station: circle it on an oval this size (0: the usual circle)
	var post_az := 0.0
	var post_yaw := 0.0
	var node: Node3D
	var shield_mi: MeshInstance3D
	var shield_mat: ShaderMaterial
	var hits: Array = []
	var hit_next := 0

	## k: 0 destroyer, 1 battleship. s: its place in the formation (FLEET_SLOTS). The group comes from g_start and
	## stops round g_rest; it jumps in JUMP_AT[s] frames after fleet_t = t0. n: its number in the fleet (for variety).
	func _init(k: int, s: int, fleet, g_start: Vector3, g_rest: Vector3, t0: int, n: int) -> void:
		kind = k
		slot = s
		len = 600.0 if k == 0 else 1200.0
		max_shield = (50.0 if k == 0 else 140.0) * fleet.escort_mul
		max_hull = max_shield
		shield = max_shield
		hull = max_hull
		var wrap: int = n / FLEET_SLOTS.size()
		jump_at = t0 + JUMP_AT[s] + wrap * 45
		var gy: float = atan2(g_rest.x - g_start.x, g_rest.z - g_start.z)
		var o: Vector3 = FLEET_SLOTS[s] * (1.0 + 0.25 * wrap)
		rest = fleet.fleet_point(g_rest, o, 1.0, gy)
		start = fleet.fleet_point(g_start, o, 1.3, gy)
		pos = start
		yaw = gy
		bolt_timer = 200 + n * 23
		if k == 1:
			subs = [100.0, 100.0]
		orbit_a = n * TAU / 5.0 + 0.6
		orbit_r = 2800.0 + (n % 8) * 180.0
		orbit_h = 400.0 - (n % 8) * 200.0
		for i in 8:
			hits.append(Vector4(0, 1, 0, -100))

	## inside its shield (while it has one) or its hull?
	func inside(w: Vector3) -> bool:
		var dx := w.x - pos.x
		var dz := w.z - pos.z
		var lx := dx * cos(yaw) - dz * sin(yaw)
		var lz := dx * sin(yaw) + dz * cos(yaw)
		var ly := w.y - pos.y
		var k := 1.0 if shield > 0.0 else 0.8
		return pow(lx / (len * 0.3 * k), 2) + pow(ly / (len * 0.13 * k), 2) + pow(lz / (len * 0.56 * k), 2) < 1.0

	func stretch() -> float:                     # stretched out of hyperspace for a moment
		if t < 0 or t >= 60:
			return 1.0
		return 1.0 + 5.0 * pow(1.0 - t / 60.0, 2)

	## a point in this ship's own space (sketch space: y down) -> world space
	func local(x: float, y: float, z: float) -> Vector3:
		var c := cos(yaw)
		var s := sin(yaw)
		var st := stretch()
		return Vector3(pos.x + x * c + z * st * s, pos.y - y + 6.0 * sin(G.tick * 0.02 + slot), pos.z - x * s + z * st * c)

	func update(idx: int, fleet) -> void:
		if gone:
			return
		if t < 0:
			if fleet.fleet_t < jump_at:
				return
			t = 0
			alive = true
			pos = start
			G.sfx.play_at("jump", start, 0.0 if kind == 0 else 3.0, 1.15 if kind == 0 else 0.9)
		t += 1
		flash *= 0.9
		if boom_t >= 0:                           # destroyed: the wreck has blown apart already
			boom_t += 1
			if boom_t > 30:
				gone = true
			return
		retarget -= 1
		if retarget <= 0 or not fleet.target_live(tgt):
			tgt = fleet.pick_target(pos)
			retarget = randi_range(150, 300)
		if post_on and tgt != null and tgt.position.distance_to(post) > 45000.0:
			tgt = null
		if tgt != null:
			orbit_c = tgt.position
		elif post_on:
			orbit_c = post
		if leaving:                               # jumping away after the carrier died
			leave_t += 1
			if leave_t >= 0:
				var away: Vector3 = (start - rest).normalized()
				vel = vel.lerp(away * 60.0, 0.05)
				pos += vel
				yaw = lerp_angle(yaw, atan2(away.x, away.z), 0.05)
				if leave_t >= 70:
					alive = false
					gone = true
					leave_fx = pos
					leave_fx_t = 0
				return
		if t <= 150:                              # arrival: fast out of the jump, slowing down at its station
			var e := 1.0 - pow(1.0 - t / 150.0, 3)
			var np := start.lerp(rest, e)
			vel = np - pos
			pos = np
		elif kind == 0 and t > 240:               # destroyers: break formation and circle the ship they attack
			var rr: float = orbit_r * (maxf(1.0, tgt.ks * 0.75) if tgt != null else 1.0)
			var goal: Vector3
			if tgt == null and post_on and post_ax > 0.0:     # round a big station, outside its shield
				orbit_a += 0.0022 * 3500.0 / post_ax
				goal = post + Basis(Vector3.UP, post_yaw) * Vector3(cos(orbit_a) * post_ax, orbit_h, sin(orbit_a) * post_az)
			else:
				orbit_a += 0.0022
				goal = orbit_c + Vector3(cos(orbit_a) * rr, orbit_h, sin(orbit_a) * rr)
			var want := goal - pos
			var d := want.length()
			want = want.normalized() * minf(11.0, d * 0.02 + 2.0)
			vel = vel.lerp(want, 0.03)
			pos += vel
		elif kind == 1 and subs[1] <= 0.0:           # engines knocked out: it drifts to a stop
			vel *= 0.97
			pos += vel
		elif t > 240 and (tgt != null or post_on) and pos.distance_to(orbit_c) > 15000.0:     # battleships close in when what they attack is out of reach
			vel = vel.lerp((orbit_c - pos).normalized() * 5.0, 0.01)
			pos += vel
		else:                                     # ... and otherwise hold their station
			vel *= 0.9
			pos += vel
		var face: float = atan2(vel.x, vel.z) if vel.length() > 1.5 else atan2(orbit_c.x - pos.x, orbit_c.z - pos.z)
		yaw = lerp_angle(yaw, face, 0.03)
		var aim = tgt
		if aim == null and post_on:                # no ship of ours near: plasma at the station it is attacking
			aim = G.stations.site_near(post, 6000.0)
		if t > 200 and aim != null and pos.distance_to(aim.position) < 18000.0 and (kind == 0 or subs[0] > 0.0):    # plasma at what it attacks
			bolt_timer -= 1
			if bolt_timer <= 0:
				var nose := pos + Vector3(sin(yaw), 0, cos(yaw)) * len * 0.5
				G.combat.add_bolt(nose, aim, kind == 1)
				if kind == 1:                     # the battleships fire pairs of heavy bolts
					G.combat.add_bolt(nose + G.rand_dir() * 60.0, aim, true)
				G.sfx.play_at("plasma", nose, 0.0 if kind == 0 else 3.0, 1.0 if kind == 0 else 0.8)
				G.fx.blast(nose, 60 if kind == 0 else 110, 18, Color8(120, 255, 220))
				bolt_timer = randi_range(110, 190) if kind == 0 else randi_range(100, 170)

	func destroy(idx: int, fleet) -> void:
		alive = false
		boom_t = 0
		fleet.kills += 1
		G.fx.explode(pos, 70 if kind == 0 else 140, 4 if kind == 0 else 8, 0.7 if kind == 0 else 1.0,
			500 if kind == 0 else 900, yaw, len / 1400.0)
		G.fx.blast(pos, 300 if kind == 0 else 520, 90)
		G.sfx.play_at("boom_l", pos, 2.0 if kind == 1 else 0.0)
		G.main.hit_shake = maxf(G.main.hit_shake, 4.0)
		G.main.say(fleet.target_name(idx) + " destroyed!")
		if fleet.tgt_sel == idx:
			fleet.tgt_sel = -2

	func sync() -> void:                         # moves its nodes (and its shield) to where it is
		var vis := not gone and t >= 0 and boom_t < 0
		node.visible = vis
		if not vis:
			return
		node.position = pos + Vector3(0, 6.0 * sin(G.tick * 0.02 + slot), 0)
		node.rotation = Vector3(0, yaw, 0)
		node.scale = Vector3(1, 1, stretch())
		var now := G.tick / 60.0
		var show := flash > 0.02
		for h in hits:
			if now - h.w < 2.0:
				show = true
		shield_mi.visible = show
		if show:
			shield_mat.set_shader_parameter("flash", flash)
			shield_mat.set_shader_parameter("now", now)
			shield_mat.set_shader_parameter("hits", hits)

	func glow(fx) -> void:
		if t >= 0 and t <= 80:
			fx.jump_flash(start, t, len / 1400.0)
		if leave_fx_t >= 0:
			leave_fx_t += 1
			fx.jump_flash(leave_fx, leave_fx_t, len / 1400.0)
			if leave_fx_t > 80:
				leave_fx_t = -1
		if gone or t < 0 or boom_t >= 0:
			return
		var g: Array = DESTROYER_GLOW if kind == 0 else BATTLESHIP_GLOW
		for e in g:
			fx.spr(local(e[0], e[1], e[2]), e[3], Color8(e[4], e[5], e[6]), 210, 2.2)


# ================================================================= building the ships
func build() -> void:
	mat_alien = ShaderMaterial.new()
	mat_alien.shader = load("res://shaders/alien.gdshader")
	_build_carrier()
	var kit := MeshKit.new()
	AlienBuild.destroyer(kit)
	destroyer_mesh = kit.commit({"a": mat_alien})
	kit = MeshKit.new()
	AlienBuild.battleship(kit)
	battleship_mesh = kit.commit({"a": mat_alien})
	print("alien ships: destroyer ", destroyer_mesh.get_faces().size(), " battleship ", battleship_mesh.get_faces().size())


func _build_carrier() -> void:
	carrier = Node3D.new()
	carrier.name = "Carrier"
	carrier.visible = false
	add_child(carrier)
	var kit := MeshKit.new()
	AlienBuild.carrier(kit)
	var body := MeshInstance3D.new()
	body.mesh = kit.commit({"a": mat_alien})
	carrier.add_child(body)
	# the drive ring: armoured segments turning round the stern, with six glowing emitter crystals
	halo = Node3D.new()
	halo.position = Vector3(0, 0, -520)
	carrier.add_child(halo)
	kit = MeshKit.new()
	var crystal_kit := MeshKit.new()
	AlienBuild.carrier_ring(kit, crystal_kit)
	var ring := MeshInstance3D.new()
	ring.mesh = kit.commit({"a": mat_alien})
	halo.add_child(ring)
	var crystal_mesh := crystal_kit.commit({"a": mat_alien})
	for j in 6:
		var an := TAU * j / 6.0 + 0.26
		var o := MeshInstance3D.new()
		o.mesh = crystal_mesh
		o.position = Vector3(cos(an) * 317.0, sin(an) * 225.0, 0)
		o.rotation = Vector3(0, 0, an + PI * 0.5)
		halo.add_child(o)
		orbs.append(o)
	# the shield
	carrier_shield_mat = ShaderMaterial.new()
	carrier_shield_mat.shader = load("res://shaders/shield.gdshader")
	carrier_shield_mat.set_shader_parameter("color", Color(0.45, 1.0, 0.95))
	carrier_shield_mat.set_shader_parameter("hex_scale", 34.0)
	carrier_shield = _shield_mesh(carrier_shield_mat)
	carrier_shield.position = Vector3(0, 0, 50)
	carrier_shield.scale = Vector3(470, 250, 900)
	carrier.add_child(carrier_shield)
	for i in 8:
		carrier_hits.append(Vector4(0, 1, 0, -100))


func _shield_mesh(m: ShaderMaterial) -> MeshInstance3D:
	var sm := SphereMesh.new()
	sm.radius = 1.0
	sm.height = 2.0
	sm.radial_segments = 64
	sm.rings = 32
	var mi := MeshInstance3D.new()
	mi.mesh = sm
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visible = false
	return mi


# ================================================================= the fleet
func fleet_yaw() -> float:
	var d := enemy_rest - enemy_start
	return atan2(d.x, d.z)


func fleet_point(base: Vector3, o: Vector3, spread: float, yw: float = INF) -> Vector3:
	if yw == INF:
		yw = fleet_yaw()
	var c := cos(yw)
	var s := sin(yw)
	return Vector3(base.x + (o.x * c + o.z * s) * spread, base.y + o.y * spread, base.z + (-o.x * s + o.z * c) * spread)


## J (and the missions): the fleet jumps in. kinds = the escorts' classes (0 destroyer, 1 battleship); carrier = does
## the carrier come last (10 seconds after the first escort)?
func start_fleet(kinds: Array = [0, 0, 0, 0, 0, 1, 1, 1], carrier: bool = true) -> void:
	if G.no_enemies:                               # (the admin's ENEMIES switch: kept until it is turned back on)
		held.append(["fleet", kinds.duplicate(), carrier, enemy_start, enemy_rest])
		return
	clear_escorts()
	fleet_t = 0
	enemy_t = -1
	enemy_alive = false
	boom_t = -1
	tgt_sel = -1
	with_carrier = carrier
	last_jump = 0
	add_group(kinds, enemy_start, enemy_rest, 0)


## more ships jump in: from `start`, stopping round `rest`, `delay` frames from now. Destroyers take the front places
## of the formation, battleships the ones behind.
func add_group(kinds: Array, start: Vector3, rest: Vector3, delay: int = 0) -> void:
	if G.no_enemies:
		held.append(["group", kinds.duplicate(), start, rest, delay])
		return
	if fleet_t < 0:
		fleet_t = 0
		with_carrier = false
	var d := 0
	var b := 0
	for k in kinds:
		var s: int
		if k == 0:
			s = d % 5 if d < 5 else 5 + (d - 5) % 3
			d += 1
		else:
			s = 5 + b % 3 if b < 3 else b % 5
			b += 1
		var e := Escort.new(k, s, self, start, rest, fleet_t + delay, escorts.size())
		e.node = Node3D.new()
		add_child(e.node)
		var mi := MeshInstance3D.new()
		mi.mesh = destroyer_mesh if e.kind == 0 else battleship_mesh
		e.node.add_child(mi)
		e.shield_mat = ShaderMaterial.new()
		e.shield_mat.shader = load("res://shaders/shield.gdshader")
		e.shield_mat.set_shader_parameter("color", Color(0.45, 1.0, 0.95))
		e.shield_mi = _shield_mesh(e.shield_mat)
		e.shield_mi.scale = Vector3(e.len * 0.3, e.len * 0.13, e.len * 0.56)
		e.node.add_child(e.shield_mi)
		e.node.visible = false
		escorts.append(e)
		last_jump = maxi(last_jump, e.jump_at)


## alien ships still to fight: arrived or on their way, not destroyed and not jumping away (the carrier counts)
## the carrier jumps in now, from start to rest (a mission's last wave)
func bring_carrier(start: Vector3, rest: Vector3) -> void:
	if G.no_enemies:
		held.append(["carrier", start, rest])
		return
	enemy_start = start
	enemy_rest = rest
	with_carrier = true
	enemy_t = 0
	enemy_alive = true
	enemy_shield = 100.0
	enemy_hull = 100.0
	carrier_subs = [100.0, 100.0, 100.0, 100.0]
	boom_t = -1
	bolt_timer = 240
	beam_cool = 540
	beam_t = -1
	G.main.say("The carrier is here!")
	G.sfx.play_at("jump", enemy_start, 8.0, 0.7)


func hostiles_left() -> int:
	var n := 0
	for e in escorts:
		if not e.gone and not e.leaving and e.boom_t < 0:
			n += 1
	if with_carrier and fleet_t >= 0 and boom_t < 0 and (enemy_alive or fleet_t < CARRIER_JUMP_AT):
		n += 1
	return n


## the admin's ENEMIES switch. Off: every alien ship there is jumps away (the Shards just vanish) and new ones are
## held back. On: the ones held back arrive after all, in order, so a mission carries on where it was.
func set_enemies(on: bool) -> void:
	G.no_enemies = not on
	if not on:
		for i in escorts.size():
			var e = escorts[i]
			if e.alive and e.boom_t < 0 and not e.leaving and e.t >= 0:
				e.leaving = true
				e.leave_t = -1 - i * 8
			elif e.t < 0:
				e.gone = true
		if enemy_alive:
			G.theatre.flashes.append([enemy_pos(), 0, 2.0])
			enemy_alive = false
			kill_pending = false
			beam_t = -1
			beam_tgt = null
			carrier.visible = false
		for c in G.wing.crafts:
			if c.side == 1 and c.alive():
				c.state = "dead"
		G.main.say("ENEMIES OFF: the aliens have jumped away")
		return
	var h: Array = held.duplicate()
	held.clear()
	for x in h:
		match x[0]:
			"fleet":
				enemy_start = x[3]
				enemy_rest = x[4]
				start_fleet(x[1], x[2])
			"group":
				callv("add_group", x.slice(1))
			"carrier":
				callv("bring_carrier", x.slice(1))
	G.main.say("ENEMIES ON" + (": the aliens that were held back are coming" if h.size() > 0 else ""))


func clear_escorts() -> void:
	for e in escorts:
		e.node.queue_free()
	escorts.clear()


func fleet_active() -> bool:
	if fleet_t < 0:
		return false
	if enemy_alive or (with_carrier and fleet_t < CARRIER_JUMP_AT) or fleet_t <= last_jump:
		return true
	for e in escorts:
		if not e.gone:
			return true
	return false


func enemy_pos() -> Vector3:
	if enemy_t < 0:
		return enemy_start
	var p := clampf(enemy_t / 150.0, 0.0, 1.0)
	return enemy_start.lerp(enemy_rest, 1.0 - pow(1.0 - p, 3))


func enemy_stretch() -> float:                   # the carrier is stretched along its path just after the jump
	if enemy_t < 0 or enemy_t >= 60:
		return 1.0
	return 1.0 + 5.0 * pow(1.0 - enemy_t / 60.0, 2)


func step() -> void:
	ring_angle += 0.012
	if enemy_t >= 0:
		enemy_t += 1
	if boom_t >= 0 and boom_t < 2000:
		boom_t += 1
	if fleet_t >= 0:
		fleet_t += 1
		if fleet_t == 1:
			G.main.say("Hyperspace contacts! Alien ships jumping in")
		if fleet_t == CARRIER_JUMP_AT and with_carrier:   # the carrier comes last
			enemy_t = 0
			enemy_alive = true
			enemy_shield = 100.0
			enemy_hull = 100.0
			carrier_subs = [100.0, 100.0, 100.0, 100.0]
			boom_t = -1
			bolt_timer = 240
			beam_cool = 540
			beam_t = -1
			G.main.say("The carrier is here!")
			G.sfx.play_at("jump", enemy_start, 8.0, 0.7)
		for i in escorts.size():
			escorts[i].update(i, self)
	if boom_t == 150:                              # the carrier is gone: the escorts that are left jump away
		var any := false
		for i in escorts.size():
			var e = escorts[i]
			if e.alive and not e.leaving:
				e.leaving = true
				e.leave_t = -1 - i * 25
				any = true
			elif e.t < 0:                          # still on its way: it never arrives
				e.gone = true
		if any:
			G.main.say("The alien fleet is retreating!")
	# the carrier fires volleys of heavy plasma, and every few seconds its beam
	_since_hit += 1
	if enemy_alive and carrier_regen > 0.0 and _since_hit > 240 and enemy_shield < 100.0 and carrier_subs[3] > 0.0:
		enemy_shield = minf(100.0, enemy_shield + carrier_regen)
	if enemy_alive and enemy_t >= 300:
		bolt_timer -= 1
		if bolt_timer <= 0:
			if carrier_subs[2] > 0.0:
				launch_volley()
			bolt_timer = randi_range(170, 250)
		if carrier_subs[0] > 0.0:
			_beam_step()
		elif beam_t >= 0:
			_beam_end()
	elif beam_t >= 0:
		beam_t = -1
	if boom_t == 22 or boom_t == 48 or boom_t == 78:            # more explosions after the carrier dies
		var c := boom_pos + Vector3(randf_range(-700, 700), randf_range(-320, 320), randf_range(-700, 700))
		G.fx.explode(c, 50, 2, 1.2, 1200, enemy_yaw, CARRIER_SCALE)
		G.sfx.play_at("boom_l", c, 3.0, 0.8)
	# the carrier turns to face the ship it is fighting after it arrives
	var arr := enemy_rest - enemy_start
	var yaw_a := atan2(arr.x, arr.z)
	var aim = beam_tgt if beam_t >= 0 and beam_tgt != null else pick_target(enemy_rest, false)
	var fp: Vector3 = aim.position if aim != null else G.war.position
	var want := atan2(fp.x - enemy_rest.x, fp.z - enemy_rest.z)
	face_yaw = want if enemy_t <= 150 else lerp_angle(face_yaw, want, 0.012)
	var k := clampf((enemy_t - 150) / 200.0, 0.0, 1.0)
	enemy_yaw = lerp_angle(yaw_a, face_yaw, k * k * (3.0 - 2.0 * k))


func launch_bolt() -> void:                       # one heavy bolt from the carrier at the ship we fly
	var from := enemy_pos()
	var t = G.war if target_live(G.war) else pick_target(from)
	G.combat.add_bolt(from, t, true)
	G.fx.blast(from, 120, 20, Color8(120, 255, 220))
	G.sfx.play_at("plasma", from, 3.0, 0.8)


func launch_volley() -> void:                     # three heavy bolts from the flanks of the carrier
	var t = pick_target(enemy_pos())
	if t == null:
		return
	for i in 3:
		var from := carrier_point(Vector3((i - 1) * 180.0, -20.0, 300.0 - absi(i - 1) * 200.0))
		G.combat.add_bolt(from, t, true)
		G.fx.blast(from, 140, 20, Color8(120, 255, 220))
	G.sfx.play_at("plasma", enemy_pos(), 4.0, 0.7)


## a point of the carrier (in its model space, y up) -> world space
func carrier_point(l: Vector3) -> Vector3:
	return enemy_pos() + Basis(Vector3.UP, enemy_yaw) * (l * CARRIER_SCALE)


# ================================================================= the carrier's beam
func _beam_step() -> void:
	if beam_t < 0:
		beam_cool -= 1
		if beam_cool > 0:
			return
		beam_tgt = G.war if target_live(G.war) and randf() < 0.7 else pick_target(enemy_pos())
		if beam_tgt == null:
			beam_cool = 60
			return
		beam_t = 0
		beam_seed = randf() * 100.0
		G.sfx.play_at("charge", carrier_point(BEAM_FROM), 10.0, 0.5)
		if beam_tgt == G.war:
			G.main.say("Warning: the alien carrier is charging its beam!")
		return
	beam_t += 1
	if not target_live(beam_tgt):
		_beam_end()
		return
	var from := carrier_point(BEAM_FROM)
	if beam_t >= BEAM_CHARGE:
		var f := beam_t - BEAM_CHARGE
		beam_hit = beam_tgt.beam_point(float(f) / BEAM_FIRE, beam_seed, from)
		beam_tgt.beam_burn(beam_hit, f)
		if f % 95 == 0:
			G.sfx.play_at("beam", from, 6.0)
			G.sfx.play_at("beam", beam_hit, 4.0, 0.8)
		if f >= BEAM_FIRE:
			_beam_end()


func _beam_end() -> void:
	beam_t = -1
	beam_cool = randi_range(420, 560)
	beam_tgt = null


func beam_firing() -> bool:
	return beam_t >= BEAM_CHARGE


## the beam: a charge of light gathering in the horn, then a column of green fire to the target
func _draw_beam(fx) -> void:
	if beam_t < 0 or not carrier.visible:
		return
	var from := carrier.to_global(BEAM_FROM)
	var sc := CARRIER_SCALE
	if beam_t < BEAM_CHARGE:
		var k := float(beam_t) / BEAM_CHARGE
		fx.spr(from, (60 + 260 * k) * sc, Color8(120, 255, 210), 230 * k, 2.6)
		fx.spr(from, (20 + 80 * k) * sc, Color8(255, 255, 255), 255 * k, 4.0)
		fx.spr(from, (400 - 300 * k) * sc, Color8(150, 255, 230), 160 * k, 2.0, 1)
		for i in 12:                                # light flowing into the horn
			var d: Vector3 = fx.jump_dirs[i]
			var r := (900.0 * (1.0 - fmod(k * 3.0 + i * 0.083, 1.0)) + 80.0) * sc
			fx.ribbon(from + d * r, from + d * (r * 0.75), 10.0 * sc, Color8(150, 255, 230), 200 * k, 3.0)
		return
	var fl := 0.85 + 0.15 * sin(G.tick * 1.7) * sin(G.tick * 0.9)
	var to := beam_hit
	fx.ribbon(from, to, 520 * fl, Color8(60, 255, 190), 70, 2.0)
	fx.ribbon(from, to, 200 * fl, Color8(120, 255, 210), 170, 2.6)
	fx.ribbon(from, to, 66 * fl, Color8(235, 255, 245), 255, 4.0)
	for i in 8:                                    # pulses running down the beam
		var u := fmod(G.tick * 0.03 + i / 8.0, 1.0)
		fx.spr(from.lerp(to, u), 190 * fl, Color8(170, 255, 225), 200, 3.0)
	fx.spr(from, 300 * sc * fl, Color8(140, 255, 220), 240, 3.0)
	fx.spr(to, 520 * fl, Color8(150, 255, 220), 230, 3.0)
	fx.spr(to, 200 * fl, Color8(255, 255, 255), 255, 4.0)
	fx.spr(to, 800 * fl, Color8(255, 170, 90), 120, 2.0, 2, G.tick * 0.01)


# ================================================================= who to shoot at
## our ships that can be attacked
func humans() -> Array:
	var l: Array = []
	for s in G.ships:
		if target_live(s):
			l.append(s)
	if G.support != null:
		for a in G.support.allies:
			if target_live(a):
				l.append(a)
	return l


func target_live(t) -> bool:
	return t != null and t.present and t.alive and not t.wrecked


## one of our ships, near `from` (with some chance, so they do not all go for the same one); null = none left
func pick_target(from: Vector3, rand: bool = true) -> Variant:
	var best = null
	var bd := 1e18
	for h in humans():
		var d: float = from.distance_to(h.position) / sqrt(h.ks) * (randf_range(0.6, 1.4) if rand else 1.0)
		if d < bd:
			bd = d
			best = h
	return best


## moves every alien node to where the game says it is (once per frame, after the update)
func sync() -> void:
	var t := G.tick / 60.0
	mat_alien.set_shader_parameter("t", t)
	carrier.visible = enemy_alive and enemy_t >= 0
	if carrier.visible:
		var ep := enemy_pos()
		carrier.position = Vector3(ep.x, ep.y - 8.0 * sin(G.tick * 0.02), ep.z)
		carrier.rotation = Vector3(0, enemy_yaw, 0)
		carrier.scale = Vector3(CARRIER_SCALE, CARRIER_SCALE, CARRIER_SCALE * enemy_stretch())
		halo.rotation = Vector3(0, 0, -ring_angle)
		for j in orbs.size():
			var pulse := 1.0 + 0.1 * sin(G.tick * 0.1 + j * 10)
			orbs[j].scale = Vector3(1.0, pulse, 1.0)
		var now := G.tick / 60.0
		var show := shield_flash_amount > 0.02
		for h in carrier_hits:
			if now - h.w < 2.0:
				show = true
		carrier_shield.visible = show
		if show:
			carrier_shield_mat.set_shader_parameter("flash", shield_flash_amount)
			carrier_shield_mat.set_shader_parameter("now", now)
			carrier_shield_mat.set_shader_parameter("hits", carrier_hits)
		mat_alien.set_shader_parameter("hurt", clampf(1.0 - enemy_hull / 60.0, 0.0, 1.0) if enemy_shield <= 0.0 else 0.0)
	shield_flash_amount *= 0.9
	for e in escorts:
		e.sync()


var shield_flash_amount := 0.0


## a ship's shield is hit at `at`: it lights up there (i = -1 the carrier, 0.. an escort)
func flash_shield(i: int, at: Vector3, amount: float) -> void:
	var now := G.tick / 60.0
	if i == -1:
		_since_hit = 0
		shield_flash_amount = maxf(shield_flash_amount, amount)
		if enemy_shield > 0.0 or amount >= 1.0:
			var l: Vector3 = carrier_shield.to_local(at)
			carrier_hits.push_front(Vector4(l.normalized().x, l.normalized().y, l.normalized().z, now))
			carrier_hits.pop_back()
	elif i >= 0 and i < escorts.size():
		var e = escorts[i]
		e.flash = maxf(e.flash, amount)
		var l: Vector3 = e.shield_mi.to_local(at).normalized()
		e.hits[e.hit_next] = Vector4(l.x, l.y, l.z, now)
		e.hit_next = (e.hit_next + 1) % e.hits.size()


func glow(fx) -> void:
	fx.jump_flash(enemy_start, enemy_t, CARRIER_SCALE * 0.8)
	if carrier.visible:
		for g in CARRIER_GLOW:
			fx.spr(carrier.to_global(Vector3(g[0], -g[1], g[2])), g[3] * CARRIER_SCALE, Color8(g[4], g[5], g[6]), 200, 2.2)
		for o in orbs:
			fx.spr(o.global_position, 50 * CARRIER_SCALE, Color8(120, 255, 230), 150, 1.6)
	if boom_t >= 0 and boom_t < 120:              # the expanding shock wave after the carrier is destroyed
		var k := boom_t / 120.0
		fx.spr(boom_pos, k * 9000.0, Color8(255, 200, 140), 200 * (1.0 - k), 2.0, 1)
	for e in escorts:
		e.glow(fx)
	_draw_beam(fx)


# ================================================================= damage
func hurt_enemy(shield_dmg: float, hull_dmg: float, at: Vector3 = Vector3.INF) -> void:
	if not enemy_alive:
		return
	_since_hit = 0
	if enemy_shield > 0.0:
		enemy_shield = maxf(0.0, enemy_shield - shield_dmg)
	else:
		if at != Vector3.INF:
			_hit_parts(-1, at, hull_dmg)
		enemy_hull = maxf(carrier_floor, enemy_hull - hull_dmg / carrier_armor)
		if enemy_hull <= 0.0:
			kill_pending = true


func destroy_enemy() -> void:
	var c := enemy_pos()
	kill_pending = false
	enemy_alive = false
	enemy_shield = 0.0
	enemy_hull = 0.0
	beam_t = -1
	beam_tgt = null
	boom_t = 0
	boom_pos = c
	kills += 1
	G.combat.carrier_died()
	G.fx.explode(c, 300, 16, 1.7, 2600, enemy_yaw, CARRIER_SCALE)
	G.fx.blast(c, 1700, 150)
	G.sfx.play_at("nuke", c, 8.0, 0.8)
	G.main.say("Carrier destroyed!")


## a hit on escort i: the shield takes it while it lasts, then the hull
func escort_strike(i: int, at: Vector3, shield_dmg: float, hull_dmg: float) -> void:
	if i <= PART0:
		G.tartarus.strike(PART0 - i, at, maxf(shield_dmg, hull_dmg))
		return
	var e = escorts[i]
	if not e.alive:
		return
	if e.shield > 0.0:
		e.shield = maxf(0.0, e.shield - shield_dmg)
		flash_shield(i, at, 1.0)
		G.fx.blast(at, 60, 20, Color8(130, 255, 255))
		G.sfx.play_at("shield", at, -2.0, 1.1)
		if e.shield <= 0.0:
			G.main.say(target_name(i) + ": shield down")
	else:
		_hit_parts(i, at, hull_dmg)
		e.hull -= hull_dmg
		G.fx.blast(at, 90, 28, Color8(255, 190, 110))
		G.sfx.play_at("boom_s", at)
		if e.hull <= 0.0:
			e.destroy(i, self)


## the same without effects (the point-defence guns chip away at it every frame)
func escort_damage(i: int, shield_dmg: float, hull_dmg: float) -> void:
	if i <= PART0:
		G.tartarus.strike(PART0 - i, Vector3.INF, maxf(shield_dmg, hull_dmg))
		return
	var e = escorts[i]
	if not e.alive:
		return
	if e.shield > 0.0:
		e.shield = maxf(0.0, e.shield - shield_dmg)
	else:
		e.hull -= hull_dmg
		if e.hull <= 0.0:
			e.destroy(i, self)


# ================================================================= subsystems
func part_names(i: int) -> Array:
	if i == -1:
		return CARRIER_SUBS.map(func(s): return s[0])
	if i >= 0 and i < escorts.size() and escorts[i].kind == 1:
		return SHIP_SUBS.map(func(s): return s[0])
	return []


func part_hp(i: int) -> Array:
	if i == -1:
		return carrier_subs
	if i >= 0 and i < escorts.size():
		return escorts[i].subs
	return []


## where part k of ship i is, in the world
func part_point(i: int, k: int) -> Vector3:
	if i <= PART0:
		return target_pos(i)
	if i == -1:
		return carrier_point(CARRIER_SUBS[k][1])
	var e = escorts[i]
	return e.pos + Vector3(sin(e.yaw), 0, cos(e.yaw)) * e.len * SHIP_SUBS[k][1] + Vector3(0, e.len * 0.04, 0)


## a hull hit at `at` wears down the parts of ship i close to it (they go much faster than the hull)
func _hit_parts(i: int, at: Vector3, dmg: float) -> void:
	var hp: Array = part_hp(i)
	var reach: float = 520.0 if i == -1 else escorts[i].len * 0.22
	for k in hp.size():
		if hp[k] <= 0.0:
			continue
		var d: float = at.distance_to(part_point(i, k))
		if d < reach:
			hp[k] = maxf(0.0, hp[k] - dmg * 4.0 * (1.0 - 0.6 * d / reach))
			if hp[k] <= 0.0:
				_part_lost(i, k)


func _part_lost(i: int, k: int) -> void:
	var p := part_point(i, k)
	G.fx.blast(p, 520 if i == -1 else 260, 60, Color8(255, 200, 120))
	G.fx.shards(p, 30, 5.0, 1.4)
	G.sfx.play_at("boom_m", p, 2.0, 0.9)
	G.main.say("%s: %s knocked out" % [target_name(i), part_names(i)[k].to_lower()])
	if i == -1 and k == 3:                       # the shield generator: the shield is gone for good
		enemy_shield = 0.0
		carrier_regen = 0.0
	if i == tgt_sel and k == sub_sel:
		sub_sel = -1


## Y: the next part of the current target still working (then back to the whole ship)
func next_part() -> void:
	var cur := current_target()
	var hp: Array = part_hp(cur)
	if hp.is_empty():
		sub_sel = -1
		G.main.say("No parts to pick on " + (target_name(cur) if cur != -2 else "this target"))
		return
	for k in range(1, hp.size() + 2):
		var j := sub_sel + k
		if j >= hp.size():
			sub_sel = -1
			G.main.say("Target: the whole of " + target_name(cur))
			return
		if hp[j] > 0.0:
			sub_sel = j
			G.main.say("Target: %s, %s" % [target_name(cur), part_names(cur)[j].to_lower()])
			return


# ================================================================= targets
## every target id there is now: the carrier, the escorts, and TARTARUS's parts in the last mission
func target_ids() -> Array:
	var l: Array = range(-1, escorts.size())
	if G.tartarus != null and G.tartarus.active:
		for k in G.tartarus.parts.size():
			l.append(PART0 - k)
	return l


func target_ok(i: int) -> bool:
	if i <= PART0:
		return G.tartarus != null and G.tartarus.targetable(PART0 - i)
	if i == -1:
		return enemy_alive and enemy_t >= 30 and boom_t < 0
	if i < 0 or i >= escorts.size():
		return false
	var e = escorts[i]
	return e.alive and e.t >= 30 and not e.leaving


## a target our shots can hurt now (not one of TARTARUS's parts while something still guards it)
func target_hurtable(i: int) -> bool:
	if not target_ok(i):
		return false
	return i > PART0 or G.tartarus.vulnerable(G.tartarus.parts[PART0 - i])


func target_pos(i: int) -> Vector3:
	if i <= PART0:
		return G.tartarus.parts[PART0 - i].pos
	if i == tgt_sel and sub_sel >= 0:            # aiming at a part of it
		var hp: Array = part_hp(i)
		if sub_sel < hp.size() and hp[sub_sel] > 0.0:
			return part_point(i, sub_sel)
	return enemy_pos() if i == -1 else escorts[i].pos


func target_len(i: int) -> float:
	if i <= PART0:
		return G.tartarus.parts[PART0 - i].r * 2.5
	return 3000.0 if i == -1 else escorts[i].len


func target_name(i: int) -> String:
	if i <= PART0:
		return G.tartarus.parts[PART0 - i].name
	if i == -1:
		return "ALIEN CARRIER"
	var k: int = escorts[i].kind
	var n := 1
	for j in i:
		if escorts[j].kind == k:
			n += 1
	return ("DESTROYER %d" % n) if k == 0 else ("BATTLESHIP %d" % n)


## the ship the weapons go for: the one the player picked, or else the nearest (-2 = nothing there)
func current_target() -> int:
	if target_ok(tgt_sel):
		return tgt_sel
	var best := -2
	var bd := 1e12
	var wp: Vector3 = G.war.position
	for i in target_ids():
		if not target_hurtable(i):
			continue
		var d := wp.distance_to(target_pos(i))
		if d < bd:
			bd = d
			best = i
	if best != -2:
		tgt_sel = best
	return best


func next_target() -> void:                      # T
	var ids: Array = target_ids()
	var n := ids.size()
	var at: int = maxi(ids.find(tgt_sel), 0)
	for k in range(1, n + 1):
		var i: int = ids[(at + k) % n]
		if target_ok(i):
			tgt_sel = i
			sub_sel = -1
			G.main.say("Target: " + target_name(i))
			return
	G.main.say("No targets")


## is the world point inside an alien ship (its shield while it has one, otherwise its hull)? last_hit says which
func hits_enemy(w: Vector3) -> bool:
	if hits_carrier(w):
		return true
	for i in escorts.size():
		var e = escorts[i]
		if e.alive and e.t >= 0 and e.inside(w):
			last_hit = i
			return true
	if G.tartarus != null and G.tartarus.active:
		var k: int = G.tartarus.inside(w)
		if k >= 0:
			last_hit = PART0 - k
			return true
	return false


func hits_carrier(w: Vector3) -> bool:
	last_hit = -2
	if enemy_alive and enemy_t >= 0 and boom_t < 0:
		var ep := enemy_pos()
		var s := CARRIER_SCALE
		var dx := w.x - ep.x
		var dz := w.z - ep.z
		var lx := dx * cos(enemy_yaw) - dz * sin(enemy_yaw)
		var lz := dx * sin(enemy_yaw) + dz * cos(enemy_yaw)
		var ly := w.y - ep.y
		var e: float
		if enemy_shield > 0.0:
			e = pow(lx / (470 * s), 2) + pow(ly / (250 * s), 2) + pow((lz - 50 * s) / (900 * s), 2)
		else:
			e = pow(lx / (300 * s), 2) + pow(ly / (130 * s), 2) + pow((lz - 20 * s) / (780 * s), 2)
		if e < 1.0:
			last_hit = -1
			return true
	return false


## the ship nearest to the line a shot is flying along (target assist for shells and rail rounds)
func target_ahead(p: Vector3, dir: Vector3, min_dot: float) -> int:
	var best := -2
	var bd := min_dot
	for i in target_ids():
		if not target_ok(i):
			continue
		var d := (target_pos(i) - p).normalized().dot(dir)
		if d > bd:
			bd = d
			best = i
	return best


func reset() -> void:
	enemy_t = -1
	enemy_alive = false
	fleet_t = -1
	with_carrier = true
	escort_mul = 1.0
	carrier_armor = 1.0
	held.clear()
	carrier_floor = 0.0
	carrier_pd = 1.0
	dmg_mul = 1.0
	carrier_regen = 0.0
	_since_hit = 0
	kills = 0
	last_jump = 0
	carrier_subs = [100.0, 100.0, 100.0, 100.0]
	sub_sel = -1
	enemy_start = Vector3(26000, -900, -9000)
	enemy_rest = Vector3(12000, 400, -3000)
	clear_escorts()
	tgt_sel = -1
	kill_pending = false
	boom_t = -1
	enemy_shield = 100.0
	enemy_hull = 100.0
	beam_t = -1
	beam_tgt = null
	beam_cool = 540
	shield_flash_amount = 0.0
	for i in carrier_hits.size():
		carrier_hits[i] = Vector4(0, 1, 0, -100)
