extends Node
## combat.gd - everything that flies and hits, and what a hit does.
##   ours:   Missile (from the pods), Slug (main-gun shell), RailShot (bow rails, broadsides, secondary MACs), Warhead
##   theirs: Bolt (green plasma from the alien ships; heavy bolts from the big ships cannot be shot down)
## The player's weapons belong to G.war, the ship the player commands. How hard they hit depends on that ship's
## firepower: the Meridian barely scratches the alien fleet, the flagship tears into it.
## The point-defence turrets shoot the plasma down; with G held they shoot at the target instead.
## A hit always takes the shield first; only when the shield is down does the hull take damage.
##
##   V rail cannons / secondary MACs   hold B broadsides   click / M missile salvo   P pod barrage   N warhead
##   SPACE main gun

const RAIL_COOLDOWN := 100
const POD_COOLDOWN := 420
const NUKE_COOLDOWN := 600
const GUN_RANGE := 1000.0                   # how close a ship must be for the point-defence guns to hurt it
const GUN_DAMAGE := 0.03

var broadside_range := 40000.0              # 200 km
const LASER_RANGE := 3000.0                 # 15 km: the flagship's laser turrets
const LASER_FOCUS := 360                    # V on the flagship: every laser on your target for 6 s
var laser_focus_t := 0
var lasers_on := 0
var beams: Array = []                       # laser beams being drawn: [from, to, frames left]
# the great beams: PYRPHOROS (the Prometheus' spinal laser) and the Titans' lances. Each is a Dictionary:
# src (anything with beam_from() and beam_dir()), t (frames left), frames, len, r (how close it burns), power, w (width), col
var lances: Array = []
const PYRPHOROS_FRAMES := 150
const PYRPHOROS_POWER := 2.4                    # (only a beam this strong can hurt the Hive Throne's eye)
const PYRPHOROS_RANGE := 60000.0             # 300 km
var broadside_targets := 0                  # how many different ships the broadsides are firing on
var missiles: Array = []
var slugs: Array = []
var rails: Array = []
var warheads: Array = []
var bolts: Array = []
var missile_ammo := 168.0
var salvo_left := 0
var salvo_timer := 0
var rail_reload := 0
var pod_reload := 0
var nuke_reload := 0
var rail_queue := 0
var rail_timer := 0
var broadside_hot := false                  # B is held down
var broadside_t := 0                        # typed "broadside": they fire for this many frames
var broadside_locked := 0
var guns_hot := false                       # G is held down
var gun_in_range := false
var nuke_flash_t := -1


# ================================================================= classes
## Leaves its pod straight out, then turns and homes in on its target (it picks a new one if that one dies).
class Missile:
	var p: Vector3
	var v: Vector3
	var fwd: Vector3
	var alive := true
	var age := 0
	var speed := 4.0
	var trail: Array = []
	var small := false
	var dmg := 1.0
	var tgt := -2

	func _init(start: Vector3, dir: Vector3, sm: bool, power: float) -> void:
		p = start
		fwd = dir.normalized()
		v = dir.normalized()
		small = sm
		dmg = (0.45 if sm else 1.0) * power
		tgt = G.fleet.current_target()
		for i in 22:
			trail.append(start)

	func update() -> void:
		age += 1
		trail.pop_front()
		trail.append(p)
		if age < (9 if small else 14):
			speed += 1.0 if small else 0.6         # cold launch: straight out of the pod first
		else:
			var f = G.fleet
			if not f.target_ok(tgt):
				tgt = f.current_target()
			var want: Vector3 = (f.target_pos(tgt) - p) if tgt != -2 else fwd
			v = v.lerp(want.normalized(), 0.09 if small else 0.07).normalized()
			speed = minf(speed + (2.8 if small else 2.4), 64.0 if small else 120.0)
		p += v * speed
		if G.fleet.hits_enemy(p):
			alive = false
			G.combat.missile_hit(p, dmg)
		if age > ((440 if small else 700) if tgt != -2 else 160):
			alive = false

	func draw(fx) -> void:
		var k := 0.6 if small else 1.0
		var n := trail.size()
		for i in range(1, n):
			var f := float(i) / n
			fx.ribbon(trail[i - 1], trail[i], (3.0 + 9.0 * f) * k, Color8(255, 190, 110), 210 * f, 1.6)
		fx.spr(p, 26 * k, Color8(255, 225, 170), 235, 2.5)
		fx.spr(p, 9 * k, Color8(255, 255, 255), 255, 4.0)


## A main-gun shell: very fast. Aimed close to a ship, it bends the last bit towards it (target assist).
## big = the flagship's: a blue-white bolt three times the size.
class Slug:
	var p: Vector3
	var v: Vector3
	var alive := true
	var age := 0
	var power := 1.0
	var big := false
	var sp := 220.0

	func _init(from: Vector3, dir: Vector3, pw: float, b: bool) -> void:
		p = from
		power = pw
		big = b
		sp = 260.0 if b else 220.0
		v = dir.normalized() * sp

	func update() -> void:
		age += 1
		var f = G.fleet
		for i in 4:                               # four small steps, so it cannot skip through a shield
			var dir := v.normalized()
			var ti: int
			if G.main.scripted_kill:              # in the show it only looks for the carrier
				ti = -1 if f.target_ok(-1) else -2
				if ti == -1 and (f.enemy_pos() - p).normalized().dot(dir) < 0.99:
					ti = -2
			else:
				ti = f.target_ahead(p, dir, 0.99)
			if ti != -2:
				dir = dir.lerp((f.target_pos(ti) - p).normalized(), 0.05).normalized()
				v = dir * sp
			p += v * 0.25
			var hit: bool = f.hits_carrier(p) if G.main.scripted_kill else f.hits_enemy(p)
			if hit:
				alive = false
				G.combat.cannon_hit(p, power, big)
				return
		if age > (480 if big else 320):          # 600 km for the flagship's main gun, 350 km for the Meridian's
			alive = false

	func draw(fx) -> void:
		var tail := p - v * 0.55
		if big:
			fx.ribbon(p - v * 0.9, p, 220, Color8(80, 150, 255), 120, 2.0)
			fx.ribbon(tail, p, 80, Color8(170, 215, 255), 210, 3.0)
			fx.ribbon(tail, p, 28, Color8(255, 255, 255), 255, 5.0)
			fx.spr(p, 200, Color8(200, 230, 255), 240, 3.0)
			return
		fx.ribbon(tail, p, 70, Color8(255, 130, 50), 130, 2.0)
		fx.ribbon(tail, p, 28, Color8(255, 205, 130), 210, 3.0)
		fx.ribbon(tail, p, 10, Color8(255, 250, 235), 255, 5.0)
		fx.spr(p, 70, Color8(255, 235, 200), 235, 3.0)


## A gun round. kind 0 = bow rail cannon (blue-white), 1 = broadside battery (orange), 2 = secondary MAC (heavy).
class RailShot:
	var p: Vector3
	var v: Vector3
	var alive := true
	var age := 0
	var kind := 0
	var power := 1.0

	func _init(from: Vector3, dir: Vector3, pw: float, k: int) -> void:
		p = from
		v = dir.normalized() * [190.0, 150.0, 240.0][k]
		power = pw
		kind = k

	func update() -> void:
		age += 1
		var f = G.fleet
		var sp := v.length()
		for i in 4:
			var d := v.normalized()
			var ti: int = f.target_ahead(p, d, 0.985)
			if ti != -2:
				v = d.lerp((f.target_pos(ti) - p).normalized(), 0.06).normalized() * sp
			p += v * 0.25
			if f.hits_enemy(p):
				alive = false
				G.combat.rail_hit(p, power, kind == 2)
				return
		if age > [300, 280, 300][kind]:          # bow rails 285 km, broadsides 210 km, secondary MACs 360 km
			alive = false

	func draw(fx) -> void:
		var tail := p - v * (0.9 if kind != 1 else 0.6)
		if kind == 2:
			fx.ribbon(tail, p, 70, Color8(90, 170, 255), 130, 2.0)
			fx.ribbon(tail, p, 24, Color8(200, 235, 255), 230, 3.0)
			fx.ribbon(tail, p, 9, Color8(255, 255, 255), 255, 5.0)
			fx.spr(p, 100, Color8(170, 215, 255), 230, 3.0)
		elif kind == 0:
			fx.ribbon(tail, p, 26, Color8(90, 170, 255), 120, 2.0)
			fx.ribbon(tail, p, 9, Color8(200, 235, 255), 230, 3.0)
			fx.ribbon(tail, p, 3.5, Color8(255, 255, 255), 255, 5.0)
			fx.spr(p, 40, Color8(170, 215, 255), 220, 3.0)
		else:
			fx.ribbon(tail, p, 30, Color8(255, 150, 60), 120, 2.0)
			fx.ribbon(tail, p, 11, Color8(255, 225, 160), 230, 3.0)
			fx.spr(p, 38, Color8(255, 225, 170), 220, 3.0)


## The warhead: leaves its silo slowly, straight out, then turns and homes in. It goes off on the shield.
class Warhead:
	var p: Vector3
	var v: Vector3
	var fwd: Vector3
	var alive := true
	var age := 0
	var speed := 2.0
	var trail: Array = []
	var tgt := -2
	var power := 1.0

	func _init(start: Vector3, dir: Vector3, pw: float) -> void:
		tgt = G.fleet.current_target()
		p = start
		v = dir.normalized()
		fwd = G.war.forward()
		power = pw
		for i in 44:
			trail.append(start)

	func update() -> void:
		age += 1
		trail.pop_front()
		trail.append(p)
		var f = G.fleet
		if age < 45:
			speed += 0.35
		else:
			if not f.target_ok(tgt):
				tgt = f.current_target()
			var want: Vector3 = (f.target_pos(tgt) - p) if tgt != -2 else fwd
			v = v.lerp(want.normalized(), 0.035).normalized()
			speed = minf(speed + 0.8, 110.0)
		p += v * speed
		if f.hits_enemy(p):
			alive = false
			G.combat.nuke_hit(p, power)
		if alive and age > (950 if tgt != -2 else 220):
			alive = false
			G.fx.blast(p, 260, 50, Color8(255, 230, 190))
			G.sfx.play_at("boom_m", p)

	func draw(fx) -> void:
		var n := trail.size()
		for i in range(1, n):
			var f := float(i) / n
			fx.ribbon(trail[i - 1], trail[i], 6.0 + 22.0 * f, Color8(200, 220, 255), 170 * f, 1.6)
			fx.ribbon(trail[i - 1], trail[i], 2.0 + 8.0 * f, Color8(255, 255, 255), 220 * f, 2.5)
		var pulse := 0.85 + 0.15 * sin(age * 0.5)
		fx.spr(p, 120 * pulse, Color8(160, 205, 255), 220, 2.5)
		fx.spr(p, 46, Color8(255, 255, 255), 255, 5.0)


## Green plasma from an alien ship, fired at one of our ships (tgt). It bends towards it. The point-defence guns can
## shoot down the light bolts of the destroyers; the heavy bolts of the battleships and the carrier get through.
class Bolt:
	var p: Vector3
	var v: Vector3
	var alive := true
	var age := 0
	var tgt
	var heavy := false
	var dmg := 6.0
	var sp := 40.0
	var home := -1                              # the station shield it was fired inside (it may leave that one)

	func _init(from: Vector3, target, hv: bool) -> void:
		p = from
		tgt = target
		heavy = hv
		home = G.stations.inside_any(from)
		dmg = (8.0 if hv else 4.5) * G.fleet.dmg_mul
		sp = 34.0 if hv else 40.0
		var to: Vector3 = target.position + G.rand_dir() * 120.0
		v = (to - from).normalized() * sp

	func update() -> void:
		age += 1
		var live: bool = tgt != null and tgt.present and not tgt.wrecked
		if live:
			var dir := v.normalized().lerp((tgt.position - p).normalized(), 0.02).normalized()
			v = dir * sp
		p += v
		if live and tgt.inside_shield(p):           # reached the ship: the shield (or the hull) takes it
			alive = false
			tgt.shield_struck(p, dmg)
			return
		if age % 2 == 0 and (tgt == null or tgt.get("site") != true):     # a station's shield in the way stops it
			var si: int = G.stations.stops(p, home)
			if si >= 0:
				alive = false
				G.stations.absorb(si, p, dmg)
				return
		if not heavy:
			for sh in G.ships:                     # shot down by the guns of one of our capital ships
				if sh.alive and sh.present and p.distance_to(sh.position) < 1200.0 * sh.ks and randf() < 0.07:
					alive = false
					G.fx.blast(p, 90, 24, Color8(255, 235, 170))
					G.sfx.play_at("boom_s", p, -6.0, 1.3)
					break
		if age > (1650 if heavy else 800):         # heavy plasma 280 km, light 160 km
			alive = false

	func draw(fx) -> void:
		var tail := p - v * 7.0
		if heavy:
			fx.ribbon(tail, p, 64, Color8(90, 255, 200), 150, 2.0)
			fx.ribbon(tail, p, 22, Color8(230, 255, 245), 230, 3.0)
			fx.spr(p, 110 + 14 * sin(age * 0.8), Color8(140, 255, 220), 230, 2.6)
			fx.spr(p, 40, Color8(255, 200, 255), 200, 3.0)
			return
		fx.ribbon(tail, p, 30, Color8(90, 255, 200), 150, 2.0)
		fx.ribbon(tail, p, 12, Color8(220, 255, 240), 230, 3.0)
		fx.spr(p, 55 + 8 * sin(age * 0.8), Color8(120, 255, 210), 220, 2.5)


# ================================================================= every frame
func step() -> void:
	_step_lances()
	var war = G.war
	var fleet = G.fleet
	var main = G.main
	var armed: bool = war.alive and war.present
	if rail_reload > 0:
		rail_reload -= 1
	if pod_reload > 0:
		pod_reload -= 1
	if nuke_reload > 0:
		nuke_reload -= 1
	if broadside_t > 0:
		broadside_t -= 1
	if nuke_flash_t >= 0:
		nuke_flash_t += 1
		if nuke_flash_t > 60:
			nuke_flash_t = -1
	# missile salvo: one launch every 3 frames; the cells reload slowly
	missile_ammo = minf(168.0, missile_ammo + 0.06)
	if salvo_left > 0 and armed:
		salvo_timer -= 1
		if salvo_timer <= 0:
			launch_missile()
			missile_ammo = maxf(0.0, missile_ammo - 1.0)
			salvo_left -= 1
			salvo_timer = 3
	# the rail volley: the four bow guns (or the two secondary MACs) fire one after the other
	if rail_queue > 0 and armed:
		rail_timer -= 1
		if rail_timer <= 0:
			_fire_ahead(war.batteries[_ahead_count(war) - rail_queue], war)
			rail_queue -= 1
			rail_timer = 3 if war.builder.ext_gun else 8
	if not armed:
		rail_queue = 0
		salvo_left = 0
	# broadsides swing round to the target and fire when it is close enough
	var gt: int = fleet.current_target()
	var tp = fleet.target_pos(gt) if gt != -2 else null
	if armed:
		var tl = war.wl(tp) if tp != null else null
		var want_fire: bool = gt != -2 and (broadside_hot or broadside_t > 0 or (main.fire_t >= 70 and main.fire_t <= 118))
		var rng: float = (14000.0 if main.scripted_kill or main.show_on else broadside_range) + (fleet.target_len(gt) * 0.4 if gt != -2 else 0.0)
		broadside_locked = 0
		if main.scripted_kill or main.show_on:          # the show: every gun at the one target, as filmed
			for b in war.batteries:
				b.update(tl, rng / war.ks)
				if b.kind == 1 and b.locked:
					broadside_locked += 1
				if b.kind == 1 and want_fire and b.locked and b.cool <= 0:
					_fire_at(b, tp, war)
		else:
			_broadsides(war, gt, broadside_hot or broadside_t > 0)
			for b in war.batteries:
				if b.kind == 0:
					b.update(tl, rng / war.ks)
			_lasers(war, gt)
		_point_defence(gt)
	for i in range(beams.size() - 1, -1, -1):
		beams[i][2] -= 1
		if beams[i][2] <= 0:
			beams.remove_at(i)
	for list in [missiles, slugs, rails, warheads, bolts]:
		for i in range(list.size() - 1, -1, -1):
			var o = list[i]
			o.update()
			if not o.alive:
				list.remove_at(i)
	# a fatal hit only marks the carrier; it blows up here, after the loops (changing the lists inside them is unsafe)
	if fleet.kill_pending:
		fleet.kill_pending = false
		if fleet.enemy_alive:
			fleet.destroy_enemy()


## The broadsides fire on their own. Each picks a target in its arc and in range - yours if it can reach it, otherwise
## the nearest - so the guns down one side can be on different ships. Holding B puts every gun on your target.
func _broadsides(war, gt: int, all_on_yours: bool) -> void:
	var fleet = G.fleet
	var tg: Array = []
	for i in fleet.target_ids():
		if fleet.target_ok(i):
			tg.append([i, fleet.target_pos(i), fleet.target_len(i)])
	var picked := {}
	for b in war.batteries:
		if b.kind != 1:
			continue
		var mp: Vector3 = war.lw(b.pivot())
		var nw: Vector3 = (war.lw(b.pivot() + b.n * 10.0) - mp).normalized()
		var pick = null
		var best := 1e12
		for t in tg:
			var d: Vector3 = t[1] - mp
			var dist: float = d.length() - t[2] * 0.4
			if dist > broadside_range or d.normalized().dot(nw) < -0.05:
				continue
			if all_on_yours and t[0] != gt:
				continue
			var score: float = dist * (0.5 if t[0] == gt else 1.0)
			if score < best:
				best = score
				pick = t
		if pick == null:
			b.update(null, 0.0)
			continue
		b.update(war.wl(pick[1]), (broadside_range + pick[2] * 0.4) / war.ks)
		if b.locked:
			broadside_locked += 1
			picked[pick[0]] = true
			if b.cool <= 0:
				_fire_at(b, pick[1], war)
				if not all_on_yours:
					b.cool = 64                   # on their own they pace themselves; held B is the full rate
	broadside_targets = picked.size()


## The flagship's four laser turrets work on their own: they burn down the nearest plasma bolt in reach, or hit your
## target when it comes within 15 km. V puts every laser on your target for a while.
func _lasers(war, gt: int) -> void:
	lasers_on = 0
	if laser_focus_t > 0:
		laser_focus_t -= 1
	var fleet = G.fleet
	var tp = fleet.target_pos(gt) if gt != -2 else null
	var near: bool = tp != null and tp.distance_to(war.position) - fleet.target_len(gt) * 0.45 - war.length_km * 100.0 < LASER_RANGE
	for b in war.batteries:
		if b.kind != 2:
			continue
		var mz: Vector3 = war.lw(b.pivot())
		var bolt = null
		var shard = null
		if laser_focus_t <= 0 or not near:
			shard = G.wing.nearest_shard(mz, LASER_RANGE)
		if shard == null and (laser_focus_t <= 0 or not near):
			var bd := LASER_RANGE
			for o in bolts:
				if o.alive:
					var d: float = o.p.distance_to(mz)
					if d < bd:
						bd = d
						bolt = o
		var at = null
		if shard != null:
			at = shard.p
		elif bolt != null:
			at = bolt.p
		elif near:
			at = tp + (mz - tp).normalized() * fleet.target_len(gt) * 0.3
		b.update(war.wl(at) if at != null else null, 1e9)
		if at == null or not b.locked:
			continue
		lasers_on += 1
		if b.cool > 0:
			continue
		b.cool = 14 if (bolt != null or shard != null) else 6
		b.side = -b.side
		b.flash = 1.0
		b.heat = minf(1.0, b.heat + 0.3)
		beams.append([war.lw(b.muzzle()), at, 5])
		if shard != null:
			G.wing.hurt(shard, 1.2)
		elif bolt != null:
			bolt.alive = false
			G.fx.blast(bolt.p, 90, 18, Color8(230, 200, 255))
		else:
			var dmg: float = 0.6 * war.firepower
			if gt == -1:
				fleet.hurt_enemy(dmg, dmg * 0.5)
			else:
				fleet.escort_damage(gt, dmg, dmg * 0.5)
			fleet.flash_shield(gt, at, 0.25)
		if randi() % 3 == 0:
			G.sfx.play_at("pd", at, -4.0, 1.0)


## the point-defence guns: shoot the nearest plasma bolt; with G held they shoot the target (or straight ahead)
func _point_defence(gt: int) -> void:
	var war = G.war
	var fleet = G.fleet
	var tw = null
	var best := 1e9
	for b in bolts:
		var d: float = b.p.distance_to(war.position)
		if b.alive and not b.heavy and d < best:
			best = d
			tw = b.p
	var threat: bool = tw != null and best < 1500.0 * war.ks
	var d_enemy: float = (fleet.target_pos(gt).distance_to(war.position) - fleet.target_len(gt) * 0.4) if gt != -2 else 1e9
	gun_in_range = d_enemy < GUN_RANGE * war.ks
	var tl = null
	if threat:
		tl = war.wl(tw)
	elif guns_hot:
		tl = war.wl(fleet.target_pos(gt)) if gun_in_range else Vector3(0, 500, 1500)
	elif gt != -2:
		tl = war.wl(fleet.target_pos(gt))
	var shooting: bool = threat or guns_hot
	var fired := 0
	for i in war.turrets.size():
		var t = war.turrets[i]
		t.update(tl, shooting, i)
		if t.flash > 0.99:
			fired += 1
	if fired > 0:
		G.sfx.play_at("pd", war.position, minf(6.0, fired * 1.5))
	if guns_hot and not threat and gun_in_range and fired > 0:          # the rounds hit the target's shield (or its hull)
		var dmg: float = fired * GUN_DAMAGE * war.firepower
		if gt == -1:
			fleet.hurt_enemy(dmg, dmg * 0.4)
		else:
			fleet.escort_damage(gt, dmg, dmg * 0.4)
		if randf() < 0.4:
			var ep: Vector3 = fleet.target_pos(gt)
			var r: float = fleet.target_len(gt) * 0.24
			var to_ship: Vector3 = (war.position - ep).normalized()
			var sp := ep + to_ship * r + Vector3(randf_range(-120, 120), randf_range(-90, 90), randf_range(-120, 120))
			G.fx.blast(sp, 55, 12, Color8(130, 255, 255))
			fleet.flash_shield(gt, sp, 0.35)


# ================================================================= firing (the player's ship, G.war)
func _armed() -> bool:
	var war = G.war
	if war.present and war.alive:
		return true
	G.main.say("No ship under your command - press U for the support fleet")
	return false


func fire_salvo() -> void:                       # click or M: 8 missiles, 3 frames apart
	if not _armed():
		return
	if missile_ammo < 1.0:
		G.main.say("Launch cells are empty - reloading")
		return
	salvo_left = mini(mini(salvo_left + 8, 24), int(missile_ammo))
	G.main.action("salvo")


## one missile of a salvo: a pod that is not busy opens and fires it (pods on the side facing the target first)
func launch_missile() -> void:
	var war = G.war
	if not (war.present and war.alive):
		return
	var fleet = G.fleet
	var gt: int = fleet.current_target()
	var tl: Vector3 = war.wl(fleet.target_pos(gt)) if gt != -2 else Vector3(0, 500, 3000)
	var best = null
	var best_score := -1e9
	for i in war.pods.size() - 1:
		var p = war.pods[i]
		var score: float = (tl - p.pos).normalized().dot(p.n) - 0.6 * p.queue + randf() * 0.5
		if score > best_score:
			best_score = score
			best = p
	if best != null:
		best.queue += 1


func launch_pods() -> void:                      # P: every pod opens and fires two small missiles
	if not _armed():
		return
	if pod_reload > 0:
		G.main.say("Pod racks are reloading")
		return
	pod_reload = POD_COOLDOWN
	var pods: Array = G.war.pods
	for i in pods.size() - 1:
		pods[i].queue_small += 2
	G.main.say("Pod barrage: all %d pods firing" % (pods.size() - 1))
	G.main.action("pods")


func fire_rails() -> void:                       # V
	if not _armed():
		return
	if _ahead_count(G.war) == 0:                  # the flagship: V puts every laser on your target
		laser_focus_t = LASER_FOCUS
		G.main.say("Lasers: all on your target" + ("" if G.fleet.current_target() != -2 else " - select one with T"))
		G.main.action("rails")
		return
	if rail_reload > 0:
		G.main.say(G.war.rail_name.capitalize() + " are recharging")
		return
	rail_reload = RAIL_COOLDOWN
	rail_queue = _ahead_count(G.war)
	rail_timer = 0
	G.main.action("rails")


## how many guns fire straight ahead (they come first in the ship's list of batteries)
func _ahead_count(war) -> int:
	var n := 0
	for b in war.batteries:
		if b.kind == 0:
			n += 1
	return n


func fire_warhead() -> void:                     # N
	if not _armed():
		return
	if nuke_reload > 0:
		G.main.say("Warhead is arming: %d%%" % roundi(100.0 - 100.0 * nuke_reload / NUKE_COOLDOWN))
		return
	nuke_reload = NUKE_COOLDOWN
	G.war.pods[G.war.pods.size() - 1].queue = 1
	G.main.say("Warhead away")
	G.main.action("nuke")


func fire_cannon(ship) -> void:                  # a main gun has finished charging
	var m: Vector3 = ship.muzzle_world()
	if ship == G.war:
		G.main.action("cannon")
	if ship.variant == 3:                        # the Prometheus: PYRPHOROS burns everything along its line for 2.5 s
		lances.append({"src": ship, "t": PYRPHOROS_FRAMES, "frames": PYRPHOROS_FRAMES, "len": PYRPHOROS_RANGE, "r": 900.0,
			"power": PYRPHOROS_POWER, "w": 1.0, "col": Color8(150, 205, 255)})
		G.sfx.play_at("cannon", m, 10.0, 0.45)
		G.sfx.play_at("beam", m, 8.0, 0.7)
		G.fx.blast(m, 1600, 70, Color8(170, 215, 255))
		G.main.hit_shake = maxf(G.main.hit_shake, 22.0)
		G.main.flash = maxf(G.main.flash, 0.35)
		return
	if ship.variant == 1:                        # the flagship: a shell that hits like a small moon
		slugs.append(Slug.new(m, ship.forward(), 1.4, true))
		G.sfx.play_at("cannon", m, 8.0, 0.62)
		G.fx.blast(m, 700, 60, Color8(170, 215, 255))
		G.fx.blast(m + ship.forward() * 500.0, 420, 50, Color8(255, 255, 255))
		G.main.hit_shake = maxf(G.main.hit_shake, 16.0)
	else:
		slugs.append(Slug.new(m, ship.forward(), ship.firepower, false))
		G.sfx.play_at("cannon", m)


## a pod has opened and fires one missile (or the warhead)
func pod_launch(w: Vector3, dir: Vector3, full: bool, warhead: bool, power: float) -> void:
	if warhead:
		warheads.append(Warhead.new(w, dir, power))
		G.fx.blast(w, 120, 30, Color8(255, 240, 220))
		G.sfx.play_at("missile", w, 5.0, 0.55)
	else:
		missiles.append(Missile.new(w, dir, not full, power))
		G.fx.blast(w, 34 if full else 24, 14, Color8(255, 215, 140))
		G.sfx.play_at("missile", w, 0.0 if full else -3.0, 1.0 if full else 1.35)


func _fire_ahead(b, war) -> void:                # a bow rail cannon, or a secondary MAC
	var mac: bool = not war.builder.ext_gun
	var big: bool = war.variant == 1
	b.recoil = 0.0 if mac else 15.0              # MACs inside the hull: nothing slides back
	b.flash = 1.0
	b.heat = 1.0
	var m: Vector3 = war.lw(b.muzzle())
	var spread := 0.003
	var dir: Vector3 = war.forward() + Vector3(randf_range(-spread, spread), randf_range(-spread, spread), randf_range(-spread, spread))
	rails.append(RailShot.new(m, dir, war.firepower * (4.5 if big else (2.2 if mac else 1.0)), 2 if mac else 0))
	G.fx.blast(m, 260 if big else (120 if mac else 40), 16 if mac else 10, Color8(150, 210, 255))
	G.sfx.play_at("rail", m, 5.0 if big else (2.0 if mac else 0.0), 0.62 if big else (0.8 if mac else 1.0))


func _fire_at(b, tp: Vector3, war) -> void:     # a broadside battery: straight at the target
	b.cool = 42
	b.side = -b.side
	b.recoil = 9.0
	b.flash = 1.0
	b.heat = 1.0
	var m: Vector3 = war.lw(b.muzzle())
	var dir := (tp - m).normalized() + Vector3(randf_range(-0.012, 0.012), randf_range(-0.012, 0.012), randf_range(-0.012, 0.012))
	rails.append(RailShot.new(m, dir, war.firepower * 0.25, 1))
	G.sfx.play_at("broadside", m, 2.0 if war.variant == 1 else 0.0, 0.85 if war.variant == 1 else 1.0)


# ================================================================= the support ships fire through these
func ally_rail(from: Vector3, dir: Vector3, power: float) -> void:
	rails.append(RailShot.new(from, dir, power, 1))
	G.fx.blast(from, 50, 10, Color8(255, 200, 130))
	G.sfx.play_at("broadside", from, -2.0)


func ally_missile(from: Vector3, dir: Vector3, power: float) -> void:
	missiles.append(Missile.new(from, dir, false, power))
	G.fx.blast(from, 34, 14, Color8(255, 215, 140))
	G.sfx.play_at("missile", from, -2.0)


func ally_slug(from: Vector3, dir: Vector3, power: float) -> void:
	slugs.append(Slug.new(from, dir, power, false))
	G.fx.blast(from, 260, 30, Color8(255, 200, 130))
	G.sfx.play_at("cannon", from, -2.0)


## an alien ship fires plasma at one of our ships
func add_bolt(from: Vector3, target, heavy: bool) -> void:
	if target == null:
		return
	bolts.append(Bolt.new(from, target, heavy))


# ================================================================= hits (G.fleet.last_hit says which ship was hit)
func missile_hit(at: Vector3, k: float) -> void:
	var fleet = G.fleet
	if fleet.last_hit <= fleet.PART0:
		fleet.escort_strike(fleet.last_hit, at, 0.0, 5.0 * k)
		return
	if fleet.last_hit >= 0:
		fleet.escort_strike(fleet.last_hit, at, 3.5 * k, 5.0 * k)
		return
	if randf() > fleet.carrier_pd:                 # her point defence got it first
		G.fx.blast(at, 60, 14, Color8(255, 210, 150))
		return
	if fleet.enemy_shield > 0.0:
		fleet.enemy_shield = maxf(0.0, fleet.enemy_shield - 3.5 * k)
		fleet.flash_shield(-1, at, 0.5 + 0.5 * minf(k, 1.0))
		G.fx.blast(at, 70 * sqrt(maxf(k, 0.1)), 28, Color8(130, 255, 255))
		G.sfx.play_at("shield", at, 0.0, 1.1)
		if fleet.enemy_shield <= 0.0:
			G.main.say("Carrier shield is down!")
	else:
		G.fx.blast(at, 120 * sqrt(maxf(k, 0.1)), 36, Color8(255, 190, 110))
		G.sfx.play_at("boom_s" if k < 0.6 else "boom_m", at)
		fleet.hurt_enemy(0.0, 5.0 * k, at)


## a main-gun shell: power 1 takes away 80 points of shield and then hull
func cannon_hit(at: Vector3, power: float, big: bool) -> void:
	var fleet = G.fleet
	G.fx.blast(at, 320 * (1.8 if big else 1.0), 55, Color8(255, 230, 190))
	if big:
		G.fx.blast(at, 900, 70, Color8(170, 215, 255))
		G.fx.shards(at, 60, 8.0, 2.0)
	G.sfx.play_at("boom_l", at, 6.0 if big else 4.0, 0.8 if big else 1.0)
	G.main.hit_shake = maxf(G.main.hit_shake, 14.0 if big else 10.0)
	var dmg := 100.0 * power
	if fleet.last_hit <= fleet.PART0:
		fleet.escort_strike(fleet.last_hit, at, 0.0, dmg * 0.8)
		return
	if fleet.last_hit >= 0:                       # an escort: shield first, the rest goes into its hull
		var i: int = fleet.last_hit
		var e = fleet.escorts[i]
		var take: float = minf(e.shield, dmg)
		e.shield -= take
		fleet.flash_shield(i, at, 1.0)
		if dmg - take > 0.0:
			fleet.escort_strike(i, at, 0.0, (dmg - take) * 0.8)
		return
	fleet.flash_shield(-1, at, 1.0)
	if G.main.scripted_kill and power >= 1.0:
		fleet.kill_pending = true
		return
	dmg = 80.0 * power
	var take := minf(fleet.enemy_shield, dmg)
	fleet.enemy_shield -= take
	fleet.enemy_hull = maxf(fleet.carrier_floor, fleet.enemy_hull - (dmg - take) * 0.9 / fleet.carrier_armor)
	if fleet.enemy_hull <= 0.0:
		fleet.kill_pending = true
	elif fleet.enemy_shield <= 0.0:
		G.main.say("Direct hit! Carrier hull at %d%%" % int(fleet.enemy_hull))
	else:
		G.main.say("Direct hit! Carrier shield at %d%%" % int(fleet.enemy_shield))


func rail_hit(at: Vector3, power: float, heavy: bool) -> void:
	var fleet = G.fleet
	if heavy:
		G.fx.blast(at, 160, 30, Color8(170, 215, 255))
		G.sfx.play_at("boom_m", at, 0.0, 1.1)
	if fleet.last_hit <= fleet.PART0:
		fleet.escort_strike(fleet.last_hit, at, 0.0, 5.0 * power)
		return
	if fleet.last_hit >= 0:
		fleet.escort_strike(fleet.last_hit, at, 6.0 * power, 5.0 * power)
		return
	if fleet.enemy_shield > 0.0:
		fleet.enemy_shield = maxf(0.0, fleet.enemy_shield - 6.0 * power)
		fleet.flash_shield(-1, at, 0.8)
		G.fx.blast(at, 60, 18, Color8(150, 220, 255))
		G.sfx.play_at("shield", at, -2.0, 1.2)
		if fleet.enemy_shield <= 0.0:
			G.main.say("Carrier shield is down!")
	else:
		G.fx.blast(at, 90, 26, Color8(255, 200, 140))
		G.sfx.play_at("boom_s", at)
		fleet.hurt_enemy(0.0, 5.0 * power, at)


## the warhead goes off: every ship close to the blast loses its shield and takes hull damage
func nuke_hit(at: Vector3, power: float) -> void:
	var fleet = G.fleet
	nuke_flash_t = 0
	G.main.hit_shake = maxf(G.main.hit_shake, 12.0)
	G.fx.blast(at, 1500, 150, Color8(255, 235, 190))
	G.fx.blast(at, 800, 100, Color8(150, 205, 255))
	G.fx.blast(at, 300, 60, Color8(255, 255, 255))
	G.sfx.play_at("nuke", at, 6.0)
	if G.tartarus != null and G.tartarus.active:
		G.tartarus.blast(at, 2400.0, 70.0 * power)
	if fleet.enemy_alive and fleet.enemy_t >= 0 and fleet.boom_t < 0 and at.distance_to(fleet.enemy_pos()) < 3600.0:
		fleet.flash_shield(-1, at, 1.0)
		fleet.enemy_shield = maxf(0.0, fleet.enemy_shield - 100.0 * power)
		fleet.hurt_enemy(0.0, 60.0 * power)
		if fleet.enemy_alive and not fleet.kill_pending:
			G.main.say("Warhead hit! Carrier hull at %d%%" % int(fleet.enemy_hull))
	for i in fleet.escorts.size():
		var e = fleet.escorts[i]
		if not e.alive or e.t < 0:
			continue
		var d: float = at.distance_to(e.pos)
		if d < 2400.0:
			e.shield = maxf(0.0, e.shield - 100.0 * power)
			fleet.flash_shield(i, at, 1.0)
			fleet.escort_damage(i, 0.0, 70.0 * power * (1.0 - 0.5 * d / 2400.0))


# ================================================================= drawing and resetting
func draw(fx) -> void:
	_draw_lances(fx)
	for bm in beams:
		var k: float = bm[2] / 5.0
		fx.ribbon(bm[0], bm[1], 26.0, Color8(150, 120, 255), 150 * k, 2.5)
		fx.ribbon(bm[0], bm[1], 7.0, Color8(255, 235, 255), 255 * k, 4.0)
		fx.spr(bm[1], 60, Color8(220, 200, 255), 230 * k, 3.0)
	for list in [missiles, slugs, rails, warheads, bolts]:
		for o in list:
			o.draw(fx)


func carrier_died() -> void:                     # the carrier's plasma dies with it
	for b in bolts:
		G.fx.blast(b.p, 80, 25, Color8(120, 255, 220))
	bolts.clear()
	salvo_left = 0


func reset() -> void:
	beams.clear()
	lances.clear()
	laser_focus_t = 0
	missiles.clear()
	slugs.clear()
	rails.clear()
	warheads.clear()
	bolts.clear()
	missile_ammo = 168.0
	salvo_left = 0
	rail_reload = 0
	pod_reload = 0
	nuke_reload = 0
	rail_queue = 0
	broadside_t = 0
	broadside_hot = false
	guns_hot = false
	nuke_flash_t = -1


# ================================================================= the great beams
## a Titan's lance (or any other short beam from src): it burns along its line for `frames`
func lance(src, frames: int, length: float, power: float, width: float = 0.3, col: Color = Color8(160, 210, 255)) -> void:
	lances.append({"src": src, "t": frames, "frames": frames, "len": length, "r": 260.0 * width + 60.0, "power": power,
		"w": width, "col": col})


func _step_lances() -> void:
	var fleet = G.fleet
	for li in range(lances.size() - 1, -1, -1):
		var L: Dictionary = lances[li]
		L["t"] -= 1
		var src = L["src"]
		if L["t"] < 0 or src == null:
			lances.remove_at(li)
			continue
		var a: Vector3 = src.beam_from()
		var d: Vector3 = src.beam_dir()
		var b: Vector3 = a + d * float(L["len"])
		var p: float = L["power"]
		var r: float = L["r"]
		var frame: int = int(L["frames"]) - int(L["t"])
		var ends := b
		# the alien warships it crosses: shields first, then their hulls
		for i in fleet.escorts.size():
			var e = fleet.escorts[i]
			if not e.alive or e.t < 0 or e.boom_t >= 0:
				continue
			var q := Geometry3D.get_closest_point_to_segment(e.pos, a, b)
			if q.distance_to(e.pos) < r + e.len * 0.35:
				fleet.escort_strike(i, q, 3.0 * p, 2.2 * p)
				if frame % 6 == 0:
					G.fx.blast(q, 300.0 * L["w"] + 200.0, 26, Color8(200, 225, 255))
				if L["w"] < 0.9 and a.distance_to(q) < a.distance_to(ends):
					ends = q                             # a Titan's lance stops on the first ship it hits
		if fleet.enemy_alive and fleet.enemy_t >= 0 and fleet.boom_t < 0:
			var ep: Vector3 = fleet.enemy_pos()
			var q := Geometry3D.get_closest_point_to_segment(ep, a, b)
			if q.distance_to(ep) < r + 2600.0:
				fleet.hurt_enemy(0.5 * p, 0.2 * p, q)       # (the carrier's armour spreads a beam: it takes far less)
				if frame % 5 == 0:
					G.fx.blast(q, 900.0 * L["w"] + 300.0, 30, Color8(200, 225, 255))
		# Shards caught in it are gone
		if G.wing != null:
			for c in G.wing.crafts:
				if c.side == 1 and c.alive() and Geometry3D.get_closest_point_to_segment(c.p, a, b).distance_to(c.p) < r:
					G.wing._kill(c)
		if G.tartarus != null:
			G.tartarus.lance_hit(a, b, r, p, frame)
		L["end"] = ends


func _draw_lances(fx) -> void:
	for L in lances:
		var src = L["src"]
		var a: Vector3 = src.beam_from()
		var b: Vector3 = L.get("end", a + src.beam_dir() * float(L["len"]))
		var k := clampf(float(L["t"]) / 12.0, 0.0, 1.0) * clampf(float(int(L["frames"]) - int(L["t"])) / 6.0, 0.0, 1.0)
		var w: float = L["w"]
		var c: Color = L["col"]
		var fl := 0.88 + 0.12 * sin(G.tick * 1.9) * sin(G.tick * 0.7)
		fx.ribbon(a, b, 1400.0 * w * fl, c, 70 * k, 2.0)
		fx.ribbon(a, b, 520.0 * w * fl, c.lightened(0.2), 170 * k, 2.6)
		fx.ribbon(a, b, 160.0 * w * fl, Color8(240, 248, 255), 255 * k, 4.0)
		for i in 10:
			var u := fmod(G.tick * 0.02 + i / 10.0, 1.0)
			fx.spr(a.lerp(b, u), 600.0 * w * fl, c, 200 * k, 3.0)
		fx.spr(a, 1200.0 * w, c, 255 * k, 3.0)
		fx.spr(a, 400.0 * w, Color8(255, 255, 255), 255 * k, 4.0)
