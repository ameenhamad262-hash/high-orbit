extends Node
## stations.gd - the shipyard and the relays as places that fight, shelter and serve (G.stations).
##
## OTHRYS SHIPYARD (site 0) has two shield layers fed by four generator towers:
##   * the OUTER layer takes everything first. It is only as strong as the generators feeding it, and it collapses
##     for ten seconds when it is knocked down.
##   * with the outer layer down the attackers reach the generators (the one nearest them first) and the INNER layer,
##     which runs on stored power and holds even after every generator is gone, but does not come back once it falls.
##   * only then is the yard itself hurt. Its crews mend the hull and the generators when nobody is shooting.
##   Six defence platforms round the yard fire on any alien warship within 100 km of them.
##   Any ship of ours inside the shield, with no alien warship within 100 km of it, is repaired and rearmed there; a
##   carrier gets a new fighter for each one lost (one every eight seconds) and the yard sends out a new ship for each
##   escort lost (one every 25 seconds) - as long as the carrier is at the yard.
##   Alien plasma aimed at our ships stops on the yard's shield: ships can shelter inside it.
##
## The RELAYS (Talon and five more, sites 1 - 6) have one shield layer. A damaged relay is mended by any ship of ours
## within 11 km of it, when the fighting is over; a support-fleet destroyer is sent to one on its own.
## A live relay (or the yard) gives sensor cover within 450 km (300 km for the yard): the map only shows alien ships
## inside that cover or within 250 km of one of our ships. Relays are jump beacons: the jump drive needs a live
## beacon within 400 km of where it is going. The support fleet can only be called with a live relay in range.
##
## Mission damage comes in through wear() (mission.gd: the alien warships near a site wear it down). The plasma bolts
## the aliens fire at a site only light up its shield: the wear is the damage.

const YardBuild = preload("res://scripts/yard_build.gd")
const RELAY_ZONES := [1, 5, 6, 7, 8, 9]
const COVER := 90000.0                         # a relay's sensors and comms: 450 km
const YARD_COVER := 60000.0
const BEACON := 80000.0                        # the jump drive needs a beacon within 400 km of where it goes
const OWN_SENSORS := 50000.0                   # our own ships see 250 km round them
const REPAIR_R := 2200.0                       # a ship this close mends a relay ...
const QUIET_R := 25000.0                       # ... when no alien warship is this close to it
const SAFE_R := 20000.0                        # the yard repairs a ship when no alien warship is this close to it
const PLATFORM_R := 20000.0
const FIGHTER_EVERY := 480
const SHIP_EVERY := 1500


class Site:
	var site := true                           # (how a plasma bolt tells a station from a ship)
	var name := ""
	var zone := 0
	var yard := false
	var position := Vector3.ZERO               # the shield's middle (world)
	var basis := Basis.IDENTITY
	var radii := Vector3.ONE                   # the outer layer's half sizes
	var present := true                        # (the plasma bolts treat a site like a ship: a target)
	var wrecked := false
	var alive := true
	var hull := 100.0
	var shield := 100.0                        # the outer layer (a relay's only one)
	var inner := 100.0                         # the yard's inner layer
	var gens: Array = []                       # the yard's generators, 0..100 each
	var down_t := 0                            # frames until a collapsed outer layer starts to come back
	var calm := 9999                           # frames since it was last hurt
	var mended := false                        # a ship is mending it this frame
	var repairer = null                        # the destroyer sent to mend it
	var mi: MeshInstance3D
	var mat: ShaderMaterial
	var mi_in: MeshInstance3D
	var mat_in: ShaderMaterial
	var hits: Array = []
	var hits_in: Array = []
	var hn := 0
	var hn_in := 0
	var flash := 0.0
	var flash_in := 0.0

	func local(w: Vector3) -> Vector3:
		return basis.inverse() * (w - position)

	func _in(w: Vector3, k: float) -> bool:
		var l := local(w)
		return pow(l.x / (radii.x * k), 2) + pow(l.y / (radii.y * k), 2) + pow(l.z / (radii.z * k), 2) < 1.0

	func outer_up() -> bool:
		return alive and shield > 0.0 and down_t == 0

	func inner_up() -> bool:
		return alive and yard and inner > 0.0

	func gen_k() -> float:                     # the generators' share of full power
		if not yard:
			return 1.0
		var t := 0.0
		for g in gens:
			t += g
		return t / 400.0

	func damaged() -> bool:
		if hull < 99.9:
			return true
		if yard:
			for g in gens:
				if g < 99.9:
					return true
		return false

	## (a plasma bolt's target) inside the outermost layer still up, or, with every layer down, inside the structure
	func inside_shield(w: Vector3) -> bool:
		if not alive:
			return false
		if outer_up():
			return _in(w, 1.0)
		if inner_up():
			return _in(w, 0.92)
		return _in(w, 0.35 if yard else 0.45)

	func shield_struck(w: Vector3, _dmg: float) -> void:
		G.stations.ripple(self, w)
		G.fx.blast(w, 160.0 if yard else 90.0, 24, Color8(120, 200, 255))
		G.sfx.play_at("shield", w, 2.0 if yard else 0.0, 0.7)


var sites: Array = []                          # 0 the yard, 1.. the relays (in RELAY_ZONES order)
var yard_b: YardBuild                          # the yard's model (its platforms' guns)
var _pl_cd: Array = []                         # each platform gun: frames to its next shot
var _fighter_t := 0
var _ship_t := 0
var in_yard := false                           # the ship we command is being serviced by the yard
var _said := {}


func build() -> void:
	var th = G.theatre
	yard_b = th.yard
	var y := Site.new()
	y.name = "OTHRYS SHIPYARD"
	y.zone = 0
	y.yard = true
	y.basis = Basis(Vector3.UP, YardBuild.YAW)
	y.position = yard_b.world(YardBuild.SHIELD_C)
	y.radii = YardBuild.SHIELD_R
	y.gens = [100.0, 100.0, 100.0, 100.0]
	_shield_meshes(y, yard_b.yard, YardBuild.SHIELD_C, 90.0)
	sites.append(y)
	for z in RELAY_ZONES:
		var r := Site.new()
		r.zone = z
		r.name = th.ZONES[z]["full"]
		var big: bool = z == 1                 # Talon's mast is 2.7 km high
		var c := Vector3(0, 300, 0) if big else Vector3(0, 160, 0)
		r.position = th.zone_pos(z) + c
		r.radii = Vector3(720, 520, 720) if big else Vector3(460, 340, 460)
		_shield_meshes(r, th.roots[z], c, 30.0)
		sites.append(r)
	for pl in yard_b.platforms:
		_pl_cd.append([randi_range(0, 90), randi_range(0, 90)])


func _shield_meshes(s: Site, parent: Node3D, at: Vector3, hex: float) -> void:
	for layer in (2 if s.yard else 1):
		var sm := SphereMesh.new()
		sm.radius = 1.0
		sm.height = 2.0
		sm.radial_segments = 96 if s.yard else 48
		sm.rings = 48 if s.yard else 24
		var m := ShaderMaterial.new()
		m.shader = load("res://shaders/shield.gdshader")
		m.set_shader_parameter("hex_scale", hex * (1.0 if layer == 0 else 0.8))
		m.set_shader_parameter("color", Vector3(0.38, 0.72, 1.0) if layer == 0 else Vector3(0.62, 0.5, 1.0))
		var mi := MeshInstance3D.new()
		mi.mesh = sm
		mi.material_override = m
		mi.position = at
		mi.scale = s.radii * (1.0 if layer == 0 else 0.92)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.visible = false
		mi.extra_cull_margin = 2000.0
		parent.add_child(mi)
		var hl: Array = []
		for i in 8:
			hl.append(Vector4(0, 1, 0, -100))
		if layer == 0:
			s.mi = mi
			s.mat = m
			s.hits = hl
		else:
			s.mi_in = mi
			s.mat_in = m
			s.hits_in = hl


func reset() -> void:
	for s: Site in sites:
		s.alive = true
		s.wrecked = false
		s.hull = 100.0
		s.shield = 100.0
		s.inner = 100.0
		s.down_t = 0
		s.calm = 9999
		s.flash = 0.0
		s.flash_in = 0.0
		s.repairer = null
		if s.yard:
			s.gens = [100.0, 100.0, 100.0, 100.0]
		for i in 8:
			s.hits[i] = Vector4(0, 1, 0, -100)
			if s.yard:
				s.hits_in[i] = Vector4(0, 1, 0, -100)
	_fighter_t = 0
	_ship_t = 0
	in_yard = false
	_said.clear()
	for a in G.support.allies:
		a.repair_at = Vector3.INF


## the site at a zone (-1: none)
func site_of_zone(z: int) -> int:
	for i in sites.size():
		if sites[i].zone == z:
			return i
	return -1


## the site nearest p (for the aliens' plasma: what they are attacking)
func site_near(p: Vector3, within: float) -> Site:
	var best: Site = null
	var bd := within
	for s: Site in sites:
		if s.alive and s.position.distance_to(p) < bd:
			bd = s.position.distance_to(p)
			best = s
	return best


# ================================================================= damage
## alien warships wear a site down (mission.gd): its shields first, then (the yard) its generators, then its hull
func wear(si: int, from: Vector3, amount: float) -> void:
	var s: Site = sites[si]
	if not s.alive or amount <= 0.0:
		return
	s.calm = 0
	if s.outer_up():
		s.shield = maxf(0.0, s.shield - amount * (0.55 if s.yard else 0.8))
		if s.shield <= 0.0:
			s.down_t = 600 if s.yard else 480
			_say(s.name + ": " + ("outer shield down" if s.yard else "shield down"))
		return
	if s.yard:
		var gi := -1                              # the generator nearest the attacker
		var gd := 1e18
		for i in 4:
			if s.gens[i] > 0.0:
				var d: float = yard_b.world(YardBuild.GENS[i]).distance_squared_to(from)
				if d < gd:
					gd = d
					gi = i
		if gi >= 0:
			s.gens[gi] = maxf(0.0, s.gens[gi] - amount * 0.8)
			if s.gens[gi] <= 0.0:
				var gp: Vector3 = yard_b.world(YardBuild.GENS[gi])
				G.fx.blast(gp, 900, 80, Color8(170, 215, 255))
				G.fx.blast(gp, 500, 60, Color8(255, 220, 180))
				G.sfx.play_at("boom_l", gp, 6.0, 0.8)
				G.main.say("OTHRYS: shield generator %d lost" % (gi + 1))
		if s.inner > 0.0:
			s.inner = maxf(0.0, s.inner - amount * 0.7)
			if s.inner <= 0.0:
				G.main.say("OTHRYS: inner shield down - the yard is open")
			return
	s.hull = maxf(0.0, s.hull - amount)
	if randf() < 0.04:                          # hits on the structure
		var at := s.position + (from - s.position).normalized() * s.radii.x * 0.25 + G.rand_dir() * s.radii.z * 0.2
		G.fx.blast(at, randf_range(160, 320), 40, Color8(255, 185, 110))
		G.sfx.play_at("boom_m", at, 2.0)
	if s.hull <= 0.0:
		_destroy(s)


func set_hull(si: int, v: float) -> void:
	sites[si].hull = v


func _destroy(s: Site) -> void:
	s.alive = false
	s.wrecked = true
	s.shield = 0.0
	s.inner = 0.0
	var big := 3.0 if s.yard else 1.0
	G.fx.blast(s.position, 1400 * big, 120, Color8(255, 235, 200))
	G.fx.blast(s.position, 800 * big, 90, Color8(150, 205, 255))
	G.fx.shards(s.position, int(90 * big), 6.0, 1.6 * big)
	G.sfx.play_at("nuke", s.position, 6.0, 0.8)
	G.theatre.fires.append([s.position, 90.0 * big])
	G.main.say(s.name + " has been destroyed")


## a bolt reached a site's shield: light it up where it hit
func ripple(s: Site, w: Vector3) -> void:
	var l := s.local(w)
	var inner := not s.outer_up() and s.inner_up()
	var k := 0.92 if inner else 1.0
	var u := Vector3(l.x / (s.radii.x * k), l.y / (s.radii.y * k), l.z / (s.radii.z * k)).normalized()
	var h := Vector4(u.x, u.y, u.z, G.tick / 60.0)
	var fl := 0.3 if s.yard else 1.0              # the yard's shell is huge: only the patch round the hit lights up
	if inner:
		s.hits_in[s.hn_in] = h
		s.hn_in = (s.hn_in + 1) % 8
		s.flash_in = fl
	elif s.outer_up():
		s.hits[s.hn] = h
		s.hn = (s.hn + 1) % 8
		s.flash = fl


## plasma aimed at one of our ships that runs into a site's shield stops there (from_site: the site the bolt was
## fired inside, which it may leave). Returns the site that stopped it, or -1.
func stops(p: Vector3, from_site: int) -> int:
	for i in sites.size():
		if i == from_site:
			continue
		var s: Site = sites[i]
		if s.outer_up() and s._in(p, 1.0):
			return i
		if s.inner_up() and s._in(p, 0.92):
			return i
	return -1


func inside_any(p: Vector3) -> int:
	for i in sites.size():
		var s: Site = sites[i]
		if (s.outer_up() and s._in(p, 1.0)) or (s.inner_up() and s._in(p, 0.92)):
			return i
	return -1


func absorb(si: int, p: Vector3, dmg: float) -> void:
	var s: Site = sites[si]
	ripple(s, p)
	G.fx.blast(p, 140, 24, Color8(120, 200, 255))
	G.sfx.play_at("shield", p, 0.0, 0.8)
	s.calm = mini(s.calm, 60)
	if s.outer_up():
		s.shield = maxf(0.0, s.shield - dmg * 0.25)
		if s.shield <= 0.0:
			s.down_t = 600 if s.yard else 480
			_say(s.name + ": " + ("outer shield down" if s.yard else "shield down"))
	elif s.inner_up():
		s.inner = maxf(0.0, s.inner - dmg * 0.2)


# ================================================================= cover, beacons, the support call
func linked(p: Vector3) -> bool:
	for s: Site in sites:
		if s.alive and s.position.distance_to(p) < (YARD_COVER if s.yard else COVER):
			return true
	return false


## can the map show something at p?
func seen(p: Vector3) -> bool:
	if linked(p):
		return true
	for sh in G.ships:
		if sh.present and sh.alive and not sh.wrecked and sh.position.distance_to(p) < OWN_SENSORS:
			return true
	for a in G.support.allies:
		if a.present and a.alive and a.position.distance_to(p) < OWN_SENSORS:
			return true
	return false


## is there a live beacon within reach of a zone?
func beacon(z: int) -> bool:
	var p: Vector3 = G.theatre.zone_pos(z)
	for s: Site in sites:
		if s.alive and s.position.distance_to(p) < BEACON:
			return true
	return false


# ================================================================= every frame
func step() -> void:
	var y: Site = sites[0]
	for s: Site in sites:
		s.calm += 1
		s.mended = false
		s.flash *= 0.93
		s.flash_in *= 0.93
		if not s.alive:
			continue
		var k := s.gen_k()
		if s.down_t > 0:
			s.down_t -= 1
		elif s.shield < 100.0 * k:
			s.shield = minf(100.0 * k, s.shield + (0.012 if s.calm > 120 else 0.003) * (k if s.yard else 0.8))
		elif s.shield > 100.0 * k:
			s.shield = 100.0 * k
		if s.yard and s.calm > 600:                # the yard's crews: generators, then the hull
			for i in 4:
				if s.gens[i] < 100.0:
					s.gens[i] = minf(100.0, s.gens[i] + 0.006)
			s.hull = minf(100.0, s.hull + 0.002)
	if not G.mission.running or not G.mission.is_campaign():     # (the campaign's missions wear their sites themselves)
		_auto_wear()
	_mend()
	if G.tick % 120 == 0:
		_dispatch()
	_platforms()
	_services(y)


## outside the campaign: alien warships attacking a station (posted on it) wear it down
func _auto_wear() -> void:
	for e in G.fleet.escorts:
		if not e.post_on or not e.alive or e.boom_t >= 0 or e.leaving:
			continue
		var s: Site = site_near(e.post, 6000.0)
		if s != null and e.pos.distance_to(s.position) < 30000.0:
			wear(sites.find(s), e.pos, 0.004 * (2.0 if e.kind == 1 else 1.0))


## ships of ours close to a damaged site mend it, when no alien warship is near it
func _mend() -> void:
	for s: Site in sites:
		if not s.alive or not s.damaged():
			continue
		if G.theatre.hostile_dist(s.position) < QUIET_R:
			continue
		var rate := 0.0
		for sh in G.ships:
			if sh.present and sh.alive and not sh.wrecked and _near(s, sh.position):
				rate += 0.02
		for a in G.support.allies:
			if a.present and a.alive and _near(s, a.position):
				rate += 0.04 if a.kind == 1 else 0.02
		if rate <= 0.0:
			continue
		s.mended = true
		if s.hull < 100.0:
			s.hull = minf(100.0, s.hull + rate)
		elif s.yard:
			for i in 4:
				if s.gens[i] < 100.0:
					s.gens[i] = minf(100.0, s.gens[i] + rate)
					break
		if not s.damaged():
			G.main.say(s.name + ": repairs complete")
			if s.repairer != null:
				s.repairer.repair_at = Vector3.INF
				s.repairer = null


func _near(s: Site, p: Vector3) -> bool:
	if s.yard:
		return s._in(p, 1.15)
	return s.position.distance_to(p) < REPAIR_R + s.radii.x


## a damaged relay, the fighting over: the nearest healthy support destroyer goes to mend it
func _dispatch() -> void:
	var flag = G.flag
	var calm_fleet: bool = flag.present and flag.alive and G.support.nearest_alien(flag.position) == -2
	for i in range(1, sites.size()):
		var s: Site = sites[i]
		var r = s.repairer
		if r != null and r.repair_at == Vector3.INF:     # it jumped away with the fleet
			s.repairer = null
			r = null
		if r != null and (not r.alive or not s.damaged() or not s.alive or not calm_fleet):
			r.repair_at = Vector3.INF
			s.repairer = null
			r = null
		if r != null or not s.alive or not s.damaged() or not calm_fleet:
			continue
		if G.theatre.hostile_dist(s.position) < QUIET_R:
			continue
		var best = null
		var bd := 60000.0
		for a in G.support.allies:
			if a.kind == 1 and a.present and a.alive and a.t > 200 and a.hull > 50.0 and a.repair_at == Vector3.INF:
				var d: float = a.position.distance_to(s.position)
				if d < bd:
					bd = d
					best = a
		if best != null:
			var off: Vector3 = best.position - s.position
			off.y = 0.0
			best.repair_at = s.position + off.normalized() * (s.radii.x + 900.0) + Vector3(0, 200, 0)
			s.repairer = best
			G.main.say("%s detached to repair %s" % [best.name, s.name.to_lower().capitalize()])


## the yard's six defence platforms: two heavy guns each, at any alien warship within 100 km
func _platforms() -> void:
	var y: Site = sites[0]
	if not y.alive:
		return
	var f = G.fleet
	for pi in yard_b.platforms.size():
		for gi in 2:
			var gp: Vector3 = yard_b.gun_world(pi, gi)
			var ti: int = G.support.nearest_alien(gp)
			if ti == -2:
				continue
			var tp: Vector3 = f.target_pos(ti)
			if gp.distance_to(tp) > PLATFORM_R:
				continue
			yard_b.aim_gun(pi, gi, tp)
			_pl_cd[pi][gi] -= 1
			if _pl_cd[pi][gi] <= 0:
				var dir := (tp - gp).normalized() + G.rand_dir() * 0.006
				G.combat.ally_rail(gp + dir * 160.0, dir, 0.12)
				_pl_cd[pi][gi] = randi_range(120, 170)


## repairs, rearming, new fighters and new ships for the fleet at the yard
func _services(y: Site) -> void:
	in_yard = false
	if not y.alive:
		return
	var th = G.theatre
	for sh in G.ships:
		if not (sh.present and sh.alive and not sh.wrecked) or not y._in(sh.position, 1.15):
			continue
		if th.hostile_dist(sh.position) < SAFE_R:
			continue
		if sh.dying_t < 0 and sh.hull < 100.0:
			sh.hull = minf(100.0, sh.hull + 0.012)
		if sh == G.war:
			in_yard = true
			G.combat.missile_ammo = minf(168.0, G.combat.missile_ammo + 0.4)
	for a in G.support.allies:
		if a.present and a.alive and a.hull < 100.0 and y._in(a.position, 1.15) and th.hostile_dist(a.position) >= SAFE_R:
			a.hull = minf(100.0, a.hull + 0.02)
	var flag = G.flag
	var home: bool = flag.present and flag.alive and not flag.wrecked and y._in(flag.position, 1.15)
	if not home or th.hostile_dist(flag.position) < SAFE_R:
		_fighter_t = 0
		_ship_t = 0
		return
	_fighter_t += 1
	if _fighter_t >= FIGHTER_EVERY:
		_fighter_t = 0
		var t: int = G.wing.replace_one(flag)
		if t >= 0:
			G.main.say("OTHRYS: a new %s is aboard %s" % ["Kestrel" if t == 0 else "Anvil", flag.ship_name])
	_ship_t += 1
	if _ship_t >= SHIP_EVERY:
		_ship_t = 0
		var nm: String = G.support.replace_lost(yard_b.world(Vector3(560, 300, 2500)), YardBuild.YAW)
		if nm != "":
			G.main.say("OTHRYS: %s is out of the slips and rejoining the fleet" % nm)


func _say(s: String) -> void:
	if _said.get(s, -1000) > G.tick - 300:
		return
	_said[s] = G.tick
	G.main.say(s)


## the shields' pictures (also while the clock is stopped)
func sync() -> void:
	var now := G.tick / 60.0
	for s: Site in sites:
		_show(s.mi, s.mat, s.hits, s.flash, now, s.outer_up() or s.flash > 0.05)
		if s.yard:
			_show(s.mi_in, s.mat_in, s.hits_in, s.flash_in, now, s.inner_up())


func _show(mi: MeshInstance3D, m: ShaderMaterial, hl: Array, fl: float, now: float, up: bool) -> void:
	var vis := fl > 0.01
	for h in hl:
		if now - h.w < 2.0:
			vis = true
	mi.visible = vis and up
	if mi.visible:
		m.set_shader_parameter("flash", fl)
		m.set_shader_parameter("now", now)
		m.set_shader_parameter("hits", hl)


# ================================================================= words for the HUD and the map
func status(si: int) -> String:
	var s: Site = sites[si]
	if not s.alive:
		return "DESTROYED"
	if s.yard:
		var g := 0
		for v in s.gens:
			if v > 0.0:
				g += 1
		return "SHIELDS %d / %d   GENERATORS %d/4   HULL %d%%" % [roundi(s.shield), roundi(s.inner), g, roundi(s.hull)]
	return "SHIELD %d%%   HULL %d%%" % [roundi(s.shield), roundi(s.hull)]


## the site whose area p is in (-1: none)
func site_at(p: Vector3) -> int:
	for i in sites.size():
		var s: Site = sites[i]
		if s.position.distance_to(p) < (30000.0 if s.yard else 12000.0):
			return i
	return -1
