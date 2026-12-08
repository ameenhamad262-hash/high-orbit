extends Node3D
## wing.gd - every fighter in the battle: our Kestrels (interceptors) and Anvils (heavy fighter-bombers with shields),
## and the aliens' Shards.
##
## Ours live in their ships until launched: the Dawnbreaker carries 30 Kestrels and 20 Anvils and launches them from
## the ten tubes on her forward slopes, the Meridian 6 + 4 from her side bays. L launches, SHIFT + L recalls; they
## land through the recovery bays and rearm. The alien carrier sends Shards out in waves once it has arrived.
##
## Flight: each craft turns towards where it wants to go at its own turn rate and its velocity follows its nose (with
## a little drift), banking into turns. Far from the enemy (more than 30 km) it can use the cruise drive (10 km/s).
## Every craft steers round the capital ships. Weapons: cannon (3 km), Viper missiles (Kestrel, 12 km), Shrikes
## (Anvil, 25 km, against ships), torpedoes (Anvil, 40 km) and bombs (Anvil, 2 km). Our ships' gun turrets and lasers
## shoot Shards; the aliens' flak shoots our fighters near their ships.
##
## Units: 1 = 5 m, one step = 1/60 s, so a speed of 1 is 300 m/s (a Kestrel cruises at 1.7 km/s in a fight, the
## capital ships at 3.6 to 7.2 km/s).

const FighterBuild = preload("res://scripts/fighter_build.gd")
const AlienBuild = preload("res://scripts/alien_build.gd")
const MeshKit = preload("res://scripts/mesh_kit.gd")
const PreviewModels = preload("res://scripts/preview_models.gd")

const KESTREL := 0
const ANVIL := 1
const SHARD := 2
## per type: name, top speed, boost speed, acceleration, turn per step, hull, shield, size, engine offset
const T := [
	{"name": "KESTREL", "sp": 5.6, "bst": 9.0, "acc": 0.045, "turn": 0.05, "hull": 1.0, "shield": 0.0, "r": 1.5, "eng": 1.45},
	{"name": "ANVIL", "sp": 4.0, "bst": 6.4, "acc": 0.03, "turn": 0.032, "hull": 2.0, "shield": 1.6, "r": 2.4, "eng": 2.4},
	{"name": "SHARD", "sp": 6.2, "bst": 9.2, "acc": 0.05, "turn": 0.055, "hull": 0.8, "shield": 0.0, "r": 1.2, "eng": 1.0},
]
const CRUISE := 33.0            # cruise drive, 10 km/s
const CRUISE_OFF := 6000.0      # it shuts down within 30 km of the enemy
const GUN_RANGE := 600.0        # 3 km
const VIPER_RANGE := 2400.0     # 12 km
const SHRIKE_RANGE := 5000.0    # 25 km
const TORP_RANGE := 8000.0      # 40 km
const BOMB_RANGE := 400.0       # 2 km
const FLAK_RANGE := 1200.0      # 6 km
const PD_RANGE := 1000.0        # 5 km
const CARRY := {"flag": [30, 20], "meridian": [6, 4], "prom": [40, 20]}
const PROM_RESERVE := 1140                       # the Prometheus carries 1,200 small craft: 60 fly, the rest replace losses
var prom_reserve := PROM_RESERVE

var crafts: Array = []
var rounds: Array = []
var aliens_launch := true       # the alien carrier sends out Shards (off in the training mission)
var waves := 0
var last_wave := -100000
var player = null               # the craft the player flies (pilot.gd)
var shard_kills := 0            # Shards shot down (by anyone of ours)
var player_kills := 0           # ... by the player
var _caps: Array = []           # the capital ships as capsules to steer round: [a, b, r, ship]
var _mm: Array = []             # one MultiMesh per type
var _human_ships: Array = []
var _cockpit: MeshInstance3D


class Craft:
	var type := 0
	var side := 0               # 0 ours, 1 alien
	var p := Vector3.ZERO
	var v := Vector3.ZERO
	var b := Basis.IDENTITY     # +z is its nose
	var hull := 1.0
	var shield := 0.0
	var state := "docked"       # docked, queued, launch, fly, home, land, dead
	var t := 0
	var home = null             # the ship it flies from
	var bay := 0
	var foe = null              # a craft it is fighting
	var ship := -2              # the alien ship it attacks (fleet target index)
	var human = null            # the human ship a Shard attacks
	var gun_cd := 0
	var heat := 0.0
	var msl := 0                # Vipers (Kestrel) or Shrikes (Anvil) left
	var msl_cd := 0
	var torps := 0
	var bombs := 0
	var run := 0                # attack run: 0 in, 1 bombing, 2 out
	var off := Vector3.ZERO     # its own offset, so a group spreads out
	var hunter := false         # a Shard that goes for fighters first
	var player := false
	var boost := 1.0            # boost charge
	var roll_in := 0.0          # the player's own roll (A / D)
	var boosting := false
	var cruising := false
	var speed := 0.0
	var hit_t := 0              # frames since it was last hit (shield flash)
	var aux := 0.0              # (for tests: how far it is from where it is going)
	var by_player := false      # the player's round finished it
	var cruise_ok := true       # may use the cruise drive (not on the final approach home)

	func alive() -> bool:
		return state == "fly" or state == "home" or state == "launch" or state == "land" or state == "hangar"


class Round:
	var p := Vector3.ZERO
	var v := Vector3.ZERO
	var life := 0
	var kind := 0               # 0 cannon, 1 Viper, 2 Shrike, 3 torpedo, 4 bomb, 5 Shard plasma
	var side := 0
	var dmg := 0.0
	var foe = null
	var ship := -2
	var alive := true
	var mine := false           # fired by the player


func _ready() -> void:
	var pm = PreviewModels.new()
	var meshes: Array = [pm._kestrel_mesh(), pm._anvil_mesh()]
	var kit := MeshKit.new()
	AlienBuild.shard(kit)
	var am := ShaderMaterial.new()
	am.shader = load("res://shaders/alien.gdshader")
	am.set_shader_parameter("t", 1.0)
	meshes.append(kit.commit({"a": am}))
	for i in 3:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.instance_count = [140, 90, 80][i]
		mm.visible_instance_count = 0
		mm.mesh = meshes[i]
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		mi.extra_cull_margin = 100000.0
		add_child(mi)
		_mm.append(mm)
	_cockpit = MeshInstance3D.new()
	_cockpit.mesh = pm.cockpit_mesh()
	_cockpit.visible = false
	add_child(_cockpit)
	var lamp := OmniLight3D.new()                       # the cockpit's own soft light, so the panels read in deep space
	lamp.position = Vector3(0, 0.21, 0.5)
	lamp.omni_range = 0.6
	lamp.light_energy = 0.7
	lamp.light_color = Color(0.72, 0.84, 1.0)
	lamp.shadow_enabled = false
	_cockpit.add_child(lamp)
	reset()


func reset() -> void:
	crafts.clear()
	rounds.clear()
	waves = 0
	last_wave = -100000
	player = null
	shard_kills = 0
	player_kills = 0
	prom_reserve = PROM_RESERVE
	for key in CARRY:
		var sh = _carrier(key)
		if sh == null:
			continue
		for k in CARRY[key][0] + CARRY[key][1]:
			var c := Craft.new()
			c.type = KESTREL if k < CARRY[key][0] else ANVIL
			c.home = sh
			_arm(c)
			crafts.append(c)


## the shipyard puts a new fighter aboard a ship that has lost some: the type it is shortest of. Returns the type
## (-1 = none missing).
func replace_one(sh) -> int:
	var key := "flag" if sh == G.flag else ("prom" if sh == G.prom else "meridian")
	var have := [0, 0]
	for c: Craft in crafts:
		if c.side == 0 and c.home == sh and c.state != "dead" and c.type <= ANVIL:
			have[c.type] += 1
	var need := [CARRY[key][0] - have[0], CARRY[key][1] - have[1]]
	if need[0] <= 0 and need[1] <= 0:
		return -1
	var c := Craft.new()
	c.type = KESTREL if need[0] >= need[1] else ANVIL
	c.home = sh
	_arm(c)
	crafts.append(c)
	return c.type


func _carrier(key: String):
	return G.flag if key == "flag" else (G.prom if key == "prom" else G.meridian)


## the Prometheus keeps 60 small craft ready: every one lost is replaced from the 1,140 aboard
func _prom_refill() -> void:
	if prom_reserve <= 0 or G.prom == null or not G.prom.present or G.tick % 120 != 0:
		return
	var have := 0
	for c: Craft in crafts:
		if c.side == 0 and c.home == G.prom and c.state != "dead":
			have += 1
	if have < CARRY["prom"][0] + CARRY["prom"][1]:
		var t := replace_one(G.prom)
		if t >= 0:
			prom_reserve -= 1


func _arm(c: Craft) -> void:
	c.hull = T[c.type]["hull"]
	c.shield = T[c.type]["shield"]
	c.msl = 4 if c.type == KESTREL else (6 if c.type == ANVIL else 0)
	c.torps = 2 if c.type == ANVIL else 0
	c.bombs = 4 if c.type == ANVIL else 0
	c.heat = 0.0
	c.boost = 1.0
	c.run = 0
	c.foe = null
	c.off = G.rand_dir() * randf_range(0.6, 1.2)


# ================================================================= commands
## L: every fighter that is ready goes out, one per tube every 40 frames
func launch(only_ship = null) -> int:
	var n := 0
	var per_tube := {}
	for c: Craft in crafts:
		if c.side != 0 or c.state != "docked" or c.t < 0 or c.player:
			continue
		var sh = c.home
		if only_ship != null and sh != only_ship:
			continue
		if not (sh.present and sh.alive and not sh.wrecked):
			continue
		var tubes: Array = bays(sh)["launch"]
		if tubes.is_empty():
			continue
		var k: int = per_tube.get(sh, 0)
		per_tube[sh] = k + 1
		c.bay = k % tubes.size()
		c.state = "queued"
		c.t = -int(k / tubes.size()) * 40 - randi() % 8
		n += 1
	return n


## n fighters of one type off one ship (the missions' wingmen)
func launch_some(ship, type: int, n: int) -> int:
	var tubes: Array = bays(ship)["launch"]
	if tubes.is_empty():
		return 0
	var k := 0
	for c: Craft in crafts:
		if k >= n:
			break
		if c.side == 0 and c.home == ship and c.type == type and c.state == "docked" and c.t >= 0 and not c.player:
			c.bay = k % tubes.size()
			c.state = "queued"
			c.t = -int(k / tubes.size()) * 40 - 20
			k += 1
	return k


## SHIFT + L: everyone home to land and rearm
func recall() -> int:
	var n := 0
	for c: Craft in crafts:
		if c.side == 0 and c.state == "fly" and not c.player:
			c.state = "home"
			c.t = 0
			n += 1
	return n


func count(side: int, flying: bool) -> int:
	var n := 0
	for c: Craft in crafts:
		if c.side == side and (c.alive() if flying else c.state != "dead") and (c.home == null or c.home.present):
			n += 1
	return n


## the bays of a ship, in its own space: launch tubes and recovery bays, each [mouth, out-direction]
func bays(sh) -> Dictionary:
	if sh.has_meta("bays"):
		return sh.get_meta("bays")
	var B = sh.builder
	var out := {"launch": [], "land": []}
	if B.get("carrier_decks"):
		for s in [-1.0, 1.0]:
			var z := lerpf(B.DECK_ZF, B.RAMP_F, 0.47)
			var nf := Vector3(s * (B.RAMP_F - B.DECK_ZF), 0.0, B.hp(3, B.DECK_ZF) - B.hp(3, B.RAMP_F)).normalized()
			for r in 5:
				var v := 0.06 + r * 0.19 + 0.065
				var y := lerpf(B.hp(4, z), B.hp(5, z), v)
				out["launch"].append([Vector3(s * B.hp(3, z), -y, z) + nf * 2.0, nf])
			var za := lerpf(B.RAMP_A, B.DECK_Z0, 0.49)
			var na := Vector3(s * (B.DECK_Z0 - B.RAMP_A), 0.0, -(B.hp(3, B.DECK_Z0) - B.hp(3, B.RAMP_A))).normalized()
			var ya := lerpf(B.hp(4, za), B.hp(5, za), 0.49)
			out["land"].append([Vector3(s * B.hp(3, za), -ya, za) + na * 2.0, na])
	elif sh.variant == 3:                          # the Prometheus: a launch tube above and a recovery bay below, in
		for s in [-1.0, 1.0]:                        # each flight-deck sponson's front face
			var mx: float = (B.MOUTH_X.x + B.MOUTH_X.y) * 0.5
			out["launch"].append([Vector3(s * mx, -(B.MOUTHS[0][0] + B.MOUTHS[0][1]) * 0.5, B.SPONSON_Z.y + 2.0), Vector3(0, 0, 1)])
			out["land"].append([Vector3(s * mx, -(B.MOUTHS[1][0] + B.MOUTHS[1][1]) * 0.5, B.SPONSON_Z.y + 2.0), Vector3(0, 0, 1)])
	elif B.get("open_bays") and B.hangar_z.size() > 0:
		for s in [-1.0, 1.0]:
			var zf: float = B.hangar_z[B.hangar_z.size() - 1]
			var zb: float = B.hangar_z[0]
			out["launch"].append([Vector3(s * (B.hp(3, zf) + 2.5), -B.hangar_y, zf), Vector3(s, 0, 0)])
			out["land"].append([Vector3(s * (B.hp(3, zb) + 2.5), -B.hangar_y, zb), Vector3(s, 0, 0)])
	sh.set_meta("bays", out)
	return out


# ================================================================= the step
func step() -> void:
	_build_caps()
	_prom_refill()
	_alien_waves()
	var shards: Array = []
	var ours: Array = []
	for c: Craft in crafts:
		if c.alive():
			if c.side == 1:
				shards.append(c)
			else:
				ours.append(c)
	for c: Craft in crafts:
		c.t += 1
		c.hit_t += 1
		if c.gun_cd > 0:
			c.gun_cd -= 1
		if c.msl_cd > 0:
			c.msl_cd -= 1
		c.heat = maxf(0.0, c.heat - 0.004)
		match c.state:
			"docked":
				if c.t == 0:
					_arm(c)                           # rearmed and refuelled
			"queued":
				if c.t >= 0:
					_start_launch(c)
			"launch":
				var bay: Array = bays(c.home)["launch"][c.bay]
				var dir: Vector3 = (c.home.lw(bay[0] + bay[1]) - c.home.lw(bay[0])).normalized()
				c.speed = minf(6.0, 0.6 + c.t * 0.12)
				c.v = dir * c.speed
				c.p += c.v
				c.b = Basis.looking_at(-dir, Vector3.UP)
				if c.t > 60:
					c.state = "fly"
			"fly":
				c.cruise_ok = true
				if not c.player:
					if c.type == KESTREL:
						_ai_kestrel(c, shards)
					elif c.type == ANVIL:
						_ai_anvil(c, shards)
					else:
						_ai_shard(c, ours)
			"home":
				_go_home(c)
			"land":
				var bay: Array = bays(c.home)["land"][c.bay]
				var inward: Vector3 = (c.home.lw(bay[0]) - c.home.lw(bay[0] + bay[1])).normalized()
				c.v = inward * maxf(0.4, 2.0 - c.t * 0.04)
				c.p += c.v
				if c.t > 50:
					c.state = "docked"
					c.t = -600                         # ten seconds to rearm
		if c.alive() and c.hull <= 0.0:
			_kill(c)
	_rounds(shards, ours)
	_defences(shards, ours)
	for i in range(crafts.size() - 1, -1, -1):
		var c: Craft = crafts[i]
		if c.state == "dead" and (c.side == 1 or c.t > 1):
			crafts.remove_at(i)


func _start_launch(c: Craft) -> void:
	var sh = c.home
	if not (sh.present and sh.alive and not sh.wrecked):
		c.state = "docked"
		return
	var bay: Array = bays(sh)["launch"][c.bay]
	c.p = sh.lw(bay[0])
	var dir: Vector3 = (sh.lw(bay[0] + bay[1]) - c.p).normalized()
	c.b = Basis.looking_at(-dir, Vector3.UP)
	c.v = dir * 0.4
	c.state = "launch"
	c.t = 0
	G.sfx.play_at("pd", c.p, -10.0, 0.6)


func _kill(c: Craft) -> void:
	c.state = "dead"
	c.t = 0
	if c.side == 1:
		shard_kills += 1
		if c.by_player:
			player_kills += 1
	G.fx.blast(c.p, 22.0 if c.type != ANVIL else 34.0, 26, Color8(255, 180, 90))
	G.fx.blast(c.p, 8.0, 14, Color8(255, 255, 230))
	if (c.p - G.cam.global_position).length() < 3000.0:
		G.sfx.play_at("boom_s", c.p, -4.0, 1.4)
	if c.player:
		G.main.say("You were shot down")


# ================================================================= the aliens' Shards
## a wave of n Shards appears round `at` (the missions send them in without a carrier)
func spawn_wave(n: int, at: Vector3, spread: float = 1500.0) -> void:
	if G.no_enemies:                               # (the admin's ENEMIES switch is off)
		return
	for k in n:
		var c := Craft.new()
		c.type = SHARD
		c.side = 1
		_arm(c)
		var d := G.rand_dir()
		c.p = at + d * spread * randf_range(0.3, 1.0)
		c.b = Basis.looking_at(-d, Vector3.UP)
		c.v = d * 1.2
		c.state = "fly"
		c.hunter = k % 5 < 2
		crafts.append(c)


func shards_alive() -> int:
	var n := 0
	for c: Craft in crafts:
		if c.side == 1 and c.alive():
			n += 1
	return n


func _alien_waves() -> void:
	var f = G.fleet
	if not aliens_launch or not f.enemy_alive or f.enemy_t < 600 or waves >= 3 or f.carrier_subs[1] <= 0.0:
		return
	if G.tick - last_wave < 2400:
		return
	waves += 1
	last_wave = G.tick
	var cp: Vector3 = f.enemy_pos()
	var r: float = f.target_len(-1) * 0.32
	for k in 24:
		var c := Craft.new()
		c.type = SHARD
		c.side = 1
		_arm(c)
		var d := G.rand_dir()
		c.p = cp + d * r
		c.b = Basis.looking_at(-d, Vector3.UP)
		c.v = d * 1.2
		c.state = "fly"
		c.hunter = k % 5 < 3
		crafts.append(c)
	if G.main.mode != "menu":
		G.main.say("Alien fighters launching")


# ================================================================= flying
## turn towards want at the type's turn rate, bank into the turn, and let the velocity follow the nose
func fly(c: Craft, want: Vector3, speed: float, avoid: bool = true) -> void:
	var st: Dictionary = T[c.type]
	if want.length() < 0.001:
		want = c.b.z
	want = want.normalized()
	if avoid:
		want = _avoid(c, want)
	var f: Vector3 = c.b.z
	var ang := f.angle_to(want)
	var turn: float = st["turn"] * (0.4 if c.cruising else 1.0)
	var nf := f
	if ang > 0.0005:
		var axis := f.cross(want)
		if axis.length() < 0.00001:
			axis = c.b.y
		nf = f.rotated(axis.normalized(), minf(ang, turn)).normalized()
	# bank: lean the up vector into the turn
	var lateral := want - f * want.dot(f)
	var want_up := (Vector3.UP + lateral * clampf(ang * 7.0, 0.0, 2.2)).normalized()
	if absf(want_up.dot(nf)) > 0.98:
		want_up = c.b.y
	var up := c.b.y.slerp(want_up, 0.05 if not c.player else 0.02).normalized()
	if c.roll_in != 0.0:
		up = c.b.y.rotated(nf, -c.roll_in * 0.05)
	if absf(up.dot(nf)) > 0.995:
		up = c.b.y
	c.b = Basis.looking_at(-nf, up).orthonormalized()
	# the cruise drive, far from the enemy
	var foe_d := _enemy_distance(c)
	c.cruising = foe_d > CRUISE_OFF and speed > st["sp"] and not c.foe and c.cruise_ok
	if c.cruising:
		speed = CRUISE
	elif c.boosting or speed > st["sp"]:
		speed = minf(speed, st["bst"]) if c.boost > 0.0 else st["sp"]
		c.boost = maxf(0.0, c.boost - 0.004)
	else:
		c.boost = minf(1.0, c.boost + 0.002)
	c.speed = lerpf(c.speed, speed, 0.03 if c.cruising else st["acc"])
	c.v = c.v.lerp(c.b.z * c.speed, st["acc"] * 1.5)
	c.p += c.v


func _enemy_distance(c: Craft) -> float:
	var best := 1e12
	if c.side == 0:
		var f = G.fleet
		for i in f.target_ids():
			if f.target_ok(i):
				best = minf(best, c.p.distance_to(f.target_pos(i)))
	else:
		for h in _human_ships:
			best = minf(best, c.p.distance_to(h.position))
	return best


## the capital ships as capsules (a line and a radius) so fighters can steer round them
func _build_caps() -> void:
	_caps.clear()
	_human_ships = G.fleet.humans()
	for sh in G.ships:
		if sh.present and not sh.wrecked:
			var ht: Array = sh.builder.hull_t
			var z0: float = ht[0][0]
			var z1: float = ht[ht.size() - 1][0]
			var r := 0.0
			for row in ht:
				r = maxf(r, row[3])
			_caps.append([sh.lw(Vector3(0, 0, z0 + r * 0.5)), sh.lw(Vector3(0, 0, z1 - r * 0.5)), r * sh.ks + 40.0, sh])
	if G.support != null:
		for a in G.support.allies:
			if G.fleet.target_live(a):
				_caps.append([a.position, a.position, 700.0, a])
	var f = G.fleet
	for i in f.target_ids():
		if f.target_ok(i):
			var p: Vector3 = f.target_pos(i)
			_caps.append([p, p, f.target_len(i) * 0.36, null])


func _avoid(c: Craft, want: Vector3) -> Vector3:
	var look := c.speed * 45.0 + 150.0
	for cap in _caps:
		if c.state == "home" and cap[3] == c.home:
			continue
		var a: Vector3 = cap[0]
		var ab: Vector3 = cap[1] - a
		var t := 0.0
		if ab.length_squared() > 1.0:
			t = clampf((c.p - a).dot(ab) / ab.length_squared(), 0.0, 1.0)
		var q: Vector3 = a + ab * t
		var away := c.p - q
		var d := away.length()
		var r: float = cap[2]
		if d < r + look:
			var k := clampf((r + look - d) / look, 0.0, 1.0)
			want = (want + away.normalized() * k * 2.5).normalized()
	return want


# ================================================================= the pilots
func _ai_kestrel(c: Craft, shards: Array) -> void:
	if c.hull < 0.35:
		c.state = "home"
		c.t = 0
		return
	if c.foe == null or not c.foe.alive() or c.foe.p.distance_to(c.p) > 9000.0:
		c.foe = _nearest(shards, c.p, 8000.0)
		if c.foe == null and c.home != null:
			c.foe = _nearest(shards, c.home.position, 6000.0)
	if c.foe != null:
		_dogfight(c, c.foe)
		return
	# nothing to fight: fly with the Anvils, or patrol round the home ship
	var lead = null
	var bd := 1e12
	for o: Craft in crafts:
		if o.type == ANVIL and o.side == 0 and o.state == "fly":
			var d: float = o.p.distance_to(c.p)
			if d < bd:
				bd = d
				lead = o
	var to: Vector3
	if lead != null:
		to = lead.p - lead.b.z * 180.0 + c.off * 260.0
	else:
		var hp: Vector3 = c.home.position if c.home != null else Vector3.ZERO
		var a := G.tick * 0.002 + c.off.x * 3.0
		to = hp + Vector3(cos(a), 0.3 * c.off.y, sin(a)) * 2600.0
	var dist := c.p.distance_to(to)
	fly(c, to - c.p, T[c.type]["bst"] if dist > 1500.0 else T[c.type]["sp"] * 0.9)


func _ai_anvil(c: Craft, shards: Array) -> void:
	if c.hull < 0.5 or (c.bombs == 0 and c.torps == 0 and c.msl == 0):
		c.state = "home"
		c.t = 0
		return
	var f = G.fleet
	if not f.target_ok(c.ship):
		c.ship = f.current_target()
		c.run = 0
	if c.ship == -2:
		_ai_kestrel(c, shards)                  # nothing to strike: fly cover
		return
	var tp: Vector3 = f.target_pos(c.ship)
	var hr: float = f.target_len(c.ship) * 0.36
	var to_t := tp - c.p
	var d := to_t.length() - hr
	# a Shard in front gets the twin guns on the way
	var sh = _nearest(shards, c.p, GUN_RANGE)
	if sh != null and c.b.z.dot((sh.p - c.p).normalized()) > 0.97:
		_guns(c, sh.p + sh.v * (sh.p.distance_to(c.p) / 36.0))
	match c.run:
		0:                                          # in: torpedoes, then Shrikes, then the bombing run
			if c.torps > 0 and d < TORP_RANGE and c.msl_cd <= 0:
				_fire(c, 3, null, c.ship)
				c.torps -= 1
				c.msl_cd = 45
			elif c.msl > 0 and d < SHRIKE_RANGE and c.msl_cd <= 0:
				_fire(c, 2, null, c.ship)
				c.msl -= 1
				c.msl_cd = 30
			if c.bombs > 0 and d < 1500.0:
				c.run = 1
			elif c.bombs == 0 and d < 3000.0:
				c.run = 2
				c.t = 0
			fly(c, to_t, T[ANVIL]["bst"] if d > 2500.0 else T[ANVIL]["sp"], d > hr + 600.0)
		1:                                          # the bombing run: straight at the hull, bombs away, pull out
			var aim := tp + (c.p - tp).normalized() * hr * 0.6
			fly(c, aim - c.p, T[ANVIL]["sp"] * 1.2, false)
			if d < BOMB_RANGE and c.msl_cd <= 0 and c.bombs > 0:
				_fire(c, 4, null, c.ship)
				c.bombs -= 1
				c.msl_cd = 6
			if c.bombs == 0 or d < 150.0:
				c.run = 2
				c.t = 0
		2:                                          # out: away from the ship, then round again
			var away := (c.p - tp).normalized() + c.off * 0.4
			fly(c, away, T[ANVIL]["bst"])
			if c.t > 300:
				c.run = 0


func _ai_shard(c: Craft, ours: Array) -> void:
	if c.hunter or c.foe != null:
		if c.foe == null or not c.foe.alive() or c.foe.p.distance_to(c.p) > 9000.0:
			c.foe = _nearest(ours, c.p, 7000.0)
		if c.foe != null:
			_dogfight(c, c.foe)
			return
	if c.human == null or not G.fleet.target_live(c.human):
		c.human = _nearest_ship(c.p)
		c.run = 0
	if c.human == null:
		fly(c, G.fleet.enemy_pos() - c.p, T[SHARD]["sp"])
		return
	var hp: Vector3 = c.human.position
	var hr: float = 450.0 if c.human == G.meridian else (1400.0 if c.human == G.flag else 300.0)
	var d := c.p.distance_to(hp) - hr
	if c.run == 0:                                  # strafing run: plasma into the hull, then pull away
		var aim := hp + (c.p - hp).normalized() * hr * 0.5
		fly(c, aim - c.p, T[SHARD]["bst"] if d > 2000.0 else T[SHARD]["sp"], d > 500.0)
		if d < 1600.0 and c.gun_cd <= 0 and c.b.z.dot((aim - c.p).normalized()) > 0.96:
			_fire(c, 5, null, -2)
			c.gun_cd = 10
		if d < 400.0:
			c.run = 1
			c.t = 0
	else:
		fly(c, (c.p - hp).normalized() + c.off * 0.5, T[SHARD]["bst"])
		if c.t > 200:
			c.run = 0


## chase another craft: lead the shot, guns when lined up, a missile when the seeker has it
func _dogfight(c: Craft, foe: Craft) -> void:
	var to: Vector3 = foe.p - c.p
	var dist := to.length()
	var lead: Vector3 = foe.p + (foe.v - c.v) * (dist / 36.0)
	var want := lead - c.p
	if dist < 150.0:                                # too close: break away
		want = c.b.z + (c.p - foe.p).normalized() * 1.5 + c.off
	var sp: float = T[c.type]["bst"] if dist > 1500.0 else maxf(T[c.type]["sp"] * 0.8, foe.speed + 0.5)
	fly(c, want, sp)
	var ang := c.b.z.angle_to(want)
	if dist < GUN_RANGE and ang < 0.12:
		_guns(c, lead)
	if c.type == KESTREL and c.msl > 0 and c.msl_cd <= 0 and dist < VIPER_RANGE and dist > 400.0 and ang < 0.3:
		_fire(c, 1, foe, -2)
		c.msl -= 1
		c.msl_cd = 120


func _go_home(c: Craft) -> void:
	var sh = c.home
	if sh == null or not (sh.present and sh.alive and not sh.wrecked):
		c.state = "fly"                             # nowhere to land: keep fighting
		return
	var land: Array = bays(sh)["land"]
	if land.is_empty():
		c.state = "fly"
		return
	c.bay = 0 if sh.wl(c.p).x * land[0][1].x > 0.0 else min(1, land.size() - 1)
	var bay: Array = land[c.bay]
	var mouth: Vector3 = sh.lw(bay[0])
	var outd: Vector3 = (sh.lw(bay[0] + bay[1]) - mouth).normalized()
	var gate := mouth + outd * 1200.0
	var d_gate := c.p.distance_to(gate)
	c.cruise_ok = d_gate > 9000.0                   # the cruise drive brings it most of the way, then it slows for the approach
	c.aux = d_gate if c.run != 7 else -c.p.distance_to(mouth)
	if c.run != 7:
		fly(c, gate - c.p, T[c.type]["bst"] if d_gate > 1500.0 else T[c.type]["sp"] * 0.8)
		if d_gate < 220.0:
			c.run = 7                               # on the approach
	else:
		var d := c.p.distance_to(mouth)
		fly(c, mouth - c.p, clampf(d / 80.0, 0.8, 6.0), false)
		if d < 30.0:
			c.state = "land"
			c.t = 0


func _guns(c: Craft, at: Vector3) -> void:
	if c.gun_cd > 0 or c.heat > 0.95:
		return
	_fire(c, 0 if c.side == 0 else 5, null, -2, at)
	c.gun_cd = 3 if c.type == KESTREL else (5 if c.type == ANVIL else 6)
	c.heat += 0.012


## a round leaves the craft: kind 0 cannon, 1 Viper, 2 Shrike, 3 torpedo, 4 bomb, 5 Shard plasma
func _fire(c: Craft, kind: int, foe, ship: int, at = null) -> void:
	var r := Round.new()
	r.kind = kind
	r.side = c.side
	r.foe = foe
	r.ship = ship
	r.mine = c.player
	var f: Vector3 = c.b.z
	var dir := f
	if at != null:
		dir = (at - c.p).normalized()
		if dir.dot(f) < 0.97:
			dir = f
	var side := c.b.x * (0.6 if (G.tick % 2) == 0 else -0.6) * (2.0 if c.type == ANVIL else 1.0)
	r.p = c.p + f * T[c.type]["r"] + side
	match kind:
		0:
			r.v = c.v + dir * 36.0 + Vector3(randf_range(-0.3, 0.3), randf_range(-0.3, 0.3), randf_range(-0.3, 0.3))
			r.life = 17
			r.dmg = 0.08 if c.type == KESTREL else 0.1
		1:
			r.v = c.v + f * 1.0
			r.life = 130
			r.dmg = 0.9
		2:
			r.v = c.v + f * 1.0 - c.b.y * 0.6
			r.life = 210
			r.dmg = 0.35
		3:
			r.v = c.v - c.b.y * 0.8
			r.life = 400
			r.dmg = 1.4
		4:
			r.v = c.v * 1.05 - c.b.y * 0.5
			r.life = 100
			r.dmg = 0.9
		5:
			r.v = c.v + dir * 30.0
			r.life = 22
			r.dmg = 0.11
	rounds.append(r)
	if kind != 0 and kind != 5 and c.p.distance_to(G.cam.global_position) < 2500.0:
		G.sfx.play_at("missile", c.p, -8.0, 1.4)


# ================================================================= rounds in flight
func _rounds(shards: Array, ours: Array) -> void:
	var f = G.fleet
	for r: Round in rounds:
		r.life -= 1
		if r.life <= 0:
			r.alive = false
			continue
		match r.kind:
			1:                                          # Viper: chases its craft
				if r.foe != null and r.foe.alive():
					var lead: Vector3 = r.foe.p + r.foe.v * minf(40.0, r.p.distance_to(r.foe.p) / 20.0)
					r.v = r.v.lerp((lead - r.p).normalized() * 20.0, 0.09)
				else:
					r.v = r.v.lerp(r.v.normalized() * 20.0, 0.05)
			2, 3:                                       # Shrike and torpedo: home on their ship
				if f.target_ok(r.ship):
					var sp := 26.0 if r.kind == 2 else 22.0
					r.v = r.v.lerp((f.target_pos(r.ship) - r.p).normalized() * sp, 0.04 if r.kind == 2 else 0.025)
		var seg: Vector3 = r.v
		r.p += seg
		# craft hits
		if r.kind <= 1 or r.kind == 5:
			var targets: Array = shards if r.side == 0 else ours
			for c: Craft in targets:
				if not c.alive():
					continue
				var rad: float = T[c.type]["r"] + (5.0 if r.kind == 1 else 1.6)
				if _seg_hit(r.p - seg, r.p, c.p, rad):
					r.alive = false
					_hurt(c, r.dmg)
					if r.mine and c.hull <= 0.0:
						c.by_player = true
					G.fx.blast(r.p, 6.0 if r.kind != 1 else 16.0, 10, Color8(255, 210, 140))
					break
			if not r.alive:
				continue
		# ship hits
		if r.side == 0:
			if (r.kind >= 2 or (G.tick + r.life) % 2 == 0) and f.hits_enemy(r.p):
				r.alive = false
				G.combat.missile_hit(r.p, [0.04, 0.2, 0.35, 1.6, 0.9][r.kind])
		elif r.kind == 5:
			for h in _human_ships:
				if h.inside_shield(r.p):
					r.alive = false
					h.shield_struck(r.p, 0.9)
					break
	for i in range(rounds.size() - 1, -1, -1):
		if not rounds[i].alive:
			rounds.remove_at(i)


static func _seg_hit(a: Vector3, b: Vector3, c: Vector3, r: float) -> bool:
	var ab := b - a
	var l2 := ab.length_squared()
	var t := 0.0 if l2 < 0.0001 else clampf((c - a).dot(ab) / l2, 0.0, 1.0)
	return (a + ab * t).distance_squared_to(c) < r * r


func _hurt(c: Craft, dmg: float) -> void:
	c.hit_t = 0
	if c.shield > 0.0:
		c.shield = maxf(0.0, c.shield - dmg)
		return
	c.hull -= dmg


## our ships' gun turrets against Shards close by, and the aliens' flak against our fighters near their ships
func _defences(shards: Array, ours: Array) -> void:
	if G.tick % 6 == 0:
		for cap in _caps:
			if cap[3] == null:
				continue
			for c: Craft in shards:
				if not c.alive():
					continue
				var d := _cap_dist(cap, c.p)
				if d < PD_RANGE and randf() < 0.1:
					_hurt(c, 0.14)
					if randf() < 0.5:
						var from: Vector3 = c.p + (_cap_point(cap, c.p) - c.p).normalized() * minf(d, 400.0)
						G.fx.blast(c.p + G.rand_dir() * 6.0, 5.0, 8, Color8(255, 230, 160))
						G.combat.beams.append([from, c.p + G.rand_dir() * 4.0, 2])
	if G.tick % 8 == 4:
		for cap in _caps:
			if cap[3] != null:
				continue
			for c: Craft in ours:
				if not c.alive() or c.state == "launch" or c.state == "hangar":
					continue
				var d := _cap_dist(cap, c.p)
				if d < FLAK_RANGE and randf() < 0.07:
					_hurt(c, 0.12)
					G.fx.blast(c.p + G.rand_dir() * 12.0, 14.0, 16, Color8(140, 255, 220))


func _cap_point(cap: Array, p: Vector3) -> Vector3:
	var a: Vector3 = cap[0]
	var ab: Vector3 = cap[1] - a
	var t := 0.0
	if ab.length_squared() > 1.0:
		t = clampf((p - a).dot(ab) / ab.length_squared(), 0.0, 1.0)
	return a + ab * t


func _cap_dist(cap: Array, p: Vector3) -> float:
	return p.distance_to(_cap_point(cap, p)) - cap[2]


func _nearest(list: Array, from: Vector3, rng: float):
	var best = null
	var bd := rng
	for c: Craft in list:
		if c.alive() and c.state != "launch" and c.state != "hangar":
			var d: float = c.p.distance_to(from)
			if d < bd:
				bd = d
				best = c
	return best


func _nearest_ship(from: Vector3):
	var best = null
	var bd := 1e12
	for h in _human_ships:
		var d: float = h.position.distance_to(from)
		if d < bd:
			bd = d
			best = h
	return best


## the nearest live Shard to a point (the lasers use this)
func nearest_shard(from: Vector3, rng: float):
	var best = null
	var bd := rng
	for c: Craft in crafts:
		if c.side == 1 and c.alive():
			var d: float = c.p.distance_to(from)
			if d < bd:
				bd = d
				best = c
	return best


func hurt(c, dmg: float) -> void:
	_hurt(c, dmg)


# ================================================================= drawing
func sync() -> void:
	var n := [0, 0, 0]
	for c: Craft in crafts:
		if not c.alive() or (c.player and G.cam.pilot_view == 1):
			continue
		var mm: MultiMesh = _mm[c.type]
		if n[c.type] >= mm.instance_count:
			continue
		mm.set_instance_transform(n[c.type], Transform3D(c.b, c.p))
		n[c.type] += 1
	for i in 3:
		_mm[i].visible_instance_count = n[i]
	_cockpit.visible = player != null and player.alive() and G.cam.pilot_view == 1
	if _cockpit.visible:
		_cockpit.transform = Transform3D(player.b, player.p)


func draw(fx) -> void:
	var cp: Vector3 = G.cam.global_position
	for c: Craft in crafts:
		if not c.alive():
			continue
		var d := c.p.distance_to(cp)
		if d > 60000.0:
			continue
		var e: Vector3 = c.p - c.b.z * T[c.type]["eng"]
		var k := 1.0 + (1.2 if c.speed > T[c.type]["sp"] * 1.05 else 0.0) + (3.0 if c.cruising else 0.0)
		var col := Color8(120, 190, 255) if c.side == 0 else Color8(90, 255, 210)
		fx.spr(e, (0.9 + k * 0.5) * clampf(d / 900.0, 0.35, 60.0), col, 220, 2.2)   # (bigger far away, so they still show)
		if c.cruising:
			fx.ribbon(e, e - c.v * 2.0, 1.2, col, 120, 1.5)
		if c.shield > 0.0 and c.hit_t < 12:
			fx.spr(c.p, T[c.type]["r"] * 3.4, Color8(140, 200, 255), 200 * (1.0 - c.hit_t / 12.0), 1.6)
	for r: Round in rounds:
		match r.kind:
			0:
				fx.ribbon(r.p - r.v * 0.6, r.p, 0.4, Color8(255, 220, 140), 230, 3.0)
			5:
				fx.ribbon(r.p - r.v * 0.6, r.p, 0.7, Color8(90, 255, 210), 230, 3.0)
			1, 2:
				fx.ribbon(r.p - r.v * 2.0, r.p, 0.7, Color8(255, 200, 140), 160, 1.8)
				fx.spr(r.p, 2.5, Color8(255, 230, 190), 240, 3.0)
			3:
				fx.ribbon(r.p - r.v * 2.5, r.p, 1.6, Color8(160, 200, 255), 170, 2.0)
				fx.spr(r.p, 6.0, Color8(200, 225, 255), 240, 3.5)
			4:
				fx.spr(r.p, 1.5, Color8(255, 160, 90), 200, 2.0)
