extends Node
## mission.gd - the campaign: eight missions, each a short script running on top of the battle, and skirmishes.
##
##   1 FIRST WATCH ... training: fly the Meridian and try every weapon, one step at a time, on two alien scouts
##   2 PICKET LINE ... the Meridian alone against three attack waves, each from a different direction
##   3 HOLD THE LINE . the main alien fleet and its carrier: hold out, call the support fleet, take the Dawnbreaker
##   4 HUNTER-KILLER . the Dawnbreaker and her escorts hunt two alien battle groups
##   5 SHARD STORM ... in a Kestrel: break up the Shard waves going for the Dawnbreaker over the shipyard
##   6 HAMMERFALL .... in an Anvil: cruise 260 km to Talon Relay and torpedo the destroyers cutting into it
##   7 LONG NIGHT .... the relay, then the shipyard: jump the fleet across the map to wherever the aliens strike
##   8 LAST LIGHT .... a tougher carrier, and a second group jumping in behind the fleet
##
## Checkpoints: most missions save one or two as they go. When a mission is lost the result screen offers to start
## again from the last one (the battle is set up afresh at that point, the ships repaired).
## A skirmish (menu.gd) is a battle set up by the player: the fleet, the enemy, where, how hard.
##
## Every mission has objectives (shown on the display, ticked off as they are done), one bonus objective, and a way
## to lose it. When it ends, the result screen comes up (menu.gd) and the campaign is saved (profile.gd).
## The training mission is a tutorial: each step shows what to press and waits until the player has done it.

const RESULT_DELAY := 200                       # frames from the end of a mission to the result screen
const SKIRMISH := 100                           # level number of a skirmish
const SK_ENEMY := [                             # skirmish enemies: name, escorts, carrier, a second group later
	["SCOUTS", [0, 0, 0], false, false], ["RAIDERS", [0, 0, 0, 0, 1], false, false],
	["BATTLE GROUP", [0, 0, 0, 0, 1, 1], false, false], ["MAIN FLEET", [0, 0, 0, 0, 0, 1, 1, 1], true, false],
	["TWO BATTLE GROUPS", [0, 0, 0, 0, 1, 1], false, true],
]

const LEVELS := [
	{
		"id": "training", "name": "FIRST WATCH", "kind": "TRAINING", "ship": "ESV MERIDIAN",
		"where": "HIGH ORBIT  /  0600 SHIP TIME",
		"brief": "Captain, ESV MERIDIAN is yours. Before the alien fleet finds us, take her through her paces: engines, helm, sensors and every weapon she carries. Two alien scouts have been shadowing the outer moons - when you are ready, we will bring them to you.",
		"goals": ["Learn to fly the Meridian", "Learn her weapons", "Destroy the alien scouts"],
		"bonus": "Finish with the hull above 75%",
		"tip": "Every step waits for you. ENTER skips a step you already know.",
	},
	{
		"id": "picket", "name": "PICKET LINE", "kind": "DEFENCE", "ship": "ESV MERIDIAN",
		"where": "HIGH ORBIT  /  1340 SHIP TIME",
		"brief": "Alien raiders are probing the orbital picket. Three attack waves are inbound, each from a different bearing. The Meridian holds this line alone - the fleet is still a day out.",
		"goals": ["Destroy three attack waves", "Do not lose the Meridian"],
		"bonus": "Keep the hull above 50%",
		"tip": "T picks the next target. P opens every pod at once - save it for a group.",
	},
	{
		"id": "hold", "name": "HOLD THE LINE", "kind": "LAST STAND", "ship": "ESV MERIDIAN  /  ESV DAWNBREAKER",
		"where": "HIGH ORBIT  /  2210 SHIP TIME",
		"brief": "This is it. The main alien fleet - destroyers, battleships and a 15 km carrier - is jumping into orbit. The Meridian cannot win this fight alone. Hold on until the support fleet's slipspace window opens, call them in, and take command of the supercarrier DAWNBREAKER.",
		"goals": ["Hold out until the slipspace window opens", "Call the support fleet  [U]", "Destroy the alien carrier"],
		"bonus": "Keep the Meridian alive",
		"tip": "The carrier's beam burns through any shield. When the warning sounds, keep moving.",
	},
	{
		"id": "hunter", "name": "HUNTER-KILLER", "kind": "STRIKE", "ship": "ESV DAWNBREAKER",
		"where": "OUTER MOONS  /  0420 SHIP TIME",
		"brief": "The carrier is dead, but two alien battle groups are regrouping behind the moons. Take the Dawnbreaker and her escorts and hunt them down before they can join up. Your escorts cannot be replaced - bring them home.",
		"goals": ["Destroy battle group ALPHA", "Destroy battle group BRAVO", "Do not lose the Dawnbreaker"],
		"bonus": "Lose no more than two escorts",
		"tip": "The Dawnbreaker's main gun charges for over two seconds - lead a moving target.",
	},
	{
		"id": "storm", "name": "SHARD STORM", "kind": "FIGHTER", "ship": "KESTREL  /  VF-11 DAWN TALONS", "pilot": 0,
		"where": "ANCHORAGE  /  1910 SHIP TIME",
		"brief": "The battle groups are gone, but an alien strike force has slipped past the picket and is throwing everything it has at the shipyard. The Dawnbreaker is covering Anchorage. Get your Kestrel off the catapult and break up the Shard waves before they reach her.",
		"goals": ["Launch from the Dawnbreaker", "Shoot down 12 Shards", "Keep the Dawnbreaker alive"],
		"bonus": "Do not get shot down",
		"tip": "Mouse to steer, left button guns, right button a Viper once the seeker locks. F picks the next target.",
	},
	{
		"id": "hammer", "name": "HAMMERFALL", "kind": "FIGHTER STRIKE", "ship": "ANVIL  /  VA-27 HAMMERFALL", "pilot": 1,
		"where": "TALON RELAY  /  0240 SHIP TIME",
		"brief": "Three alien destroyers are cutting into Talon Relay, 260 km from the Dawnbreaker - out of reach of her guns. Take an Anvil and three wingmen, cruise in, and put your torpedoes into them before the relay goes silent.",
		"goals": ["Cruise to Talon Relay", "Destroy the three destroyers", "Save the relay"],
		"bonus": "Land back aboard the Dawnbreaker",
		"tip": "SHIFT is the cruise drive. F picks a ship, the right button fires a torpedo once locked, E drops bombs on a close pass, R flies you home.",
	},
	{
		"id": "night", "name": "LONG NIGHT", "kind": "FLEET ACTION", "ship": "ESV DAWNBREAKER",
		"where": "HIGH ORBIT  /  2300 SHIP TIME",
		"brief": "The aliens have learned to strike where the fleet is not. Talon Relay first, then the shipyard: 440 km apart. Use the map and the jump drive to be where they are, and hold both.",
		"goals": ["Save Talon Relay", "Save Anchorage", "Do not lose the Dawnbreaker"],
		"bonus": "Lose no more than two escorts",
		"tip": "TAB opens the map. Pick a place with 1 - 5 and press J: the drive needs four seconds and no alien warships within 150 km.",
	},
	{
		"id": "last", "name": "LAST LIGHT", "kind": "FINAL BATTLE", "ship": "ESV DAWNBREAKER",
		"where": "HIGH ORBIT  /  DAWN",
		"brief": "A second carrier, heavier than the first, leads everything the aliens have left. This is humanity's last stand. Break the carrier and the invasion breaks with it.",
		"goals": ["Destroy the alien carrier", "Beat off the flanking attack", "Do not lose the Dawnbreaker"],
		"bonus": "Keep the Meridian alive",
		"tip": "Strip the shield with missiles and MACs, then put the main gun and the warhead into the hull.",
	},
]

# the training mission, one step at a time: title, text, keys [key, what it does], and the check (_tut_check)
const TUTORIAL := [
	["WELCOME, CAPTAIN", "You command ESV MERIDIAN, a 5 km orbital defence cruiser. This drill teaches you to fly her and fight with her. Every step waits for you.", [["ENTER", "continue"]]],
	["ENGINES", "Hold W to bring the engines up. S slows her down - hold it and she backs off.", [["W", "more thrust"], ["S", "less thrust"]]],
	["HELM", "A and D turn the ship. She is 5 km of armour - she turns slowly, so start your turns early.", [["A", "turn left"], ["D", "turn right"]]],
	["ALTITUDE", "R climbs and F dives.", [["R", "climb"], ["F", "dive"]]],
	["CAMERA", "Move the mouse to look around the ship and turn the wheel to zoom. C steps through the cinematic cameras.", [["MOUSE", "look"], ["WHEEL", "zoom"], ["C", "cameras"]]],
	["CONTACT", "Hyperspace contacts! Two alien scouts are jumping in. Press T to step through the targets - the red brackets mark the ship your weapons will fire at.", [["T", "next target"]]],
	["MISSILES", "Click, or press M, to launch a missile salvo. The missiles find the target on their own.", [["CLICK", "missiles"], ["M", "missiles"]]],
	["MAIN GUN", "The main gun fires straight out of the bow. Turn the bow onto the target, then press SPACE: it charges for a moment, then fires.", [["SPACE", "main gun"]]],
	["BOW MACS", "V fires the two secondary MACs set into the corners of the bow. They fire straight ahead and recharge quickly.", [["V", "bow MACs"]]],
	["BROADSIDES", "Hold B and the broadside batteries swing round to any target within 24 km. Hold G for the point-defence guns: they shred close targets and shoot down plasma.", [["HOLD B", "broadsides"], ["HOLD G", "point defence"]]],
	["HEAVY WEAPONS", "P opens every missile pod at once. N launches the warhead: it wrecks everything near the blast, then takes ten seconds to arm again.", [["P", "pod barrage"], ["N", "warhead"]]],
	["WEAPONS FREE", "Destroy the alien scouts. SHIELD and HULL are at the bottom left - the shield comes back when you stop taking hits.", []],
]

var level := -1                                 # which mission (0..4), -1 = none
var running := false
var t := 0                                      # frames since the mission started
var phase := 0
var phase_t := 0
var objectives: Array = []                      # [{text, state 0 open / 1 done / 2 failed, bonus}]
var timer_text := ""                            # a countdown shown under the objectives
var allow_support := false                      # U may call the support fleet
var result := ""                                # "", "win" or "lose"
var result_t := 0
var reason := ""
var banner := ""                                # a big line across the middle of the screen
var banner_sub := ""
var banner_t := -1
var tut_step := -1
var tut_t := 0
var tut_done_t := -1                            # frames since the step was done (the tick shows, then the next one)
var flags := {}                                 # what the player has pressed (for the training mission)
var _turned := 0.0
var _last_yaw := 0.0
var _climbed := 0
var wave := 0
var allies_lost := 0
var _scouts_due := -1
var checkpoint := 0                             # the last checkpoint reached (0 none)
var cp_start := 0                               # the checkpoint this run started from
var site_hp := [100.0, 100.0]                   # the relay and the shipyard (LONG NIGHT, HAMMERFALL)
var sk := {"ship": 1, "enemy": 2, "fighters": true, "where": -1, "diff": 1}   # the skirmish being played
var _cp_done := false


# ================================================================= starting and ending
func start(i: int, cp: int = 0) -> void:
	G.wing.aliens_launch = i > 0                  # no alien fighters in the training mission
	if i != level:
		checkpoint = 0
	level = i
	cp_start = cp
	checkpoint = cp
	site_hp = [100.0, 100.0]
	_cp_done = false
	running = true
	t = 0
	phase = 0
	phase_t = 0
	result = ""
	result_t = 0
	reason = ""
	timer_text = ""
	allow_support = false
	flags.clear()
	wave = 0
	allies_lost = 0
	_scouts_due = -1
	tut_step = -1
	tut_done_t = -1
	objectives.clear()
	var d: Dictionary = LEVELS[i]
	for g in d["goals"]:
		objectives.append({"text": g, "state": 0, "bonus": false})
	objectives.append({"text": d["bonus"], "state": 0, "bonus": true})
	show_banner("MISSION %d   %s" % [i + 1, d["name"]], d["where"] + ("      FROM CHECKPOINT %d" % cp if cp > 0 else ""))
	var f = G.fleet
	match d["id"]:
		"training":
			f.dmg_mul = 0.35
			f.escort_mul = 2.2
			f.enemy_start = Vector3(21000, -600, -7000)
			f.enemy_rest = Vector3(8000, 400, -2400)
			_tut_go(5 if cp > 0 else 0)
		"picket":
			f.dmg_mul = 0.85
			f.escort_mul = 1.15
			if cp > 0:
				wave = cp
				phase = 2
				phase_t = 300
		"hold":
			f.dmg_mul = 0.9
			f.carrier_armor = 1.4
			if cp > 0:                                # the support fleet is already called, the carrier coming
				f.start_fleet()
				G.support.call_in()
				G.cam.director = true
				phase = 1
		"hunter":
			f.dmg_mul = 1.3
			f.escort_mul = 2.0
			f.enemy_start = Vector3(30000, -600, -8000)
			f.enemy_rest = Vector3(14000, 300, -2000)
			G.support.call_in()
			G.cam.director = true
		"storm":
			_place(G.theatre.arrival(0))
			G.wing.aliens_launch = false
			G.support.call_in(true)
			G.pilot.begin(0)
			if cp > 0:
				wave = cp
				G.wing.player_kills = cp * 4
				phase = 2
				phase_t = 0
		"hammer":
			var rp: Vector3 = G.theatre.zone_pos(1)
			var home := Vector3(rp.x, 0, rp.z).normalized() * -52000.0      # 260 km towards home
			_place(rp + home + Vector3(0, -2000, 0))
			G.wing.aliens_launch = false
			f.dmg_mul = 1.0
			f.escort_mul = 0.7
			f.enemy_start = rp + Vector3(9000, 300, 7000)
			f.enemy_rest = rp + Vector3(2600, 200, 2100)
			f.start_fleet([0, 0, 0] if cp == 0 else [0, 0], false)
			_post(rp)
			site_hp[0] = 100.0 if cp == 0 else 75.0
			G.support.call_in(true)
			G.pilot.begin(1)
		"night":
			f.dmg_mul = 1.1
			f.escort_mul = 1.6
			if cp > 0:                                # back at the relay, which is safe: the shipyard comes next
				_place(G.theatre.arrival(1))
				phase = 2
				_obj(0, 1)
			G.support.call_in()
			G.cam.director = true
		"last":
			f.dmg_mul = 1.3
			f.escort_mul = 2.0
			f.carrier_armor = 3.5
			f.carrier_regen = 0.06
			f.enemy_start = Vector3(28000, -900, -9000)
			f.enemy_rest = Vector3(13000, 400, -3000)
			G.support.call_in()
			G.cam.director = true


## the Meridian (and so the support fleet, which jumps in round her) starts at p
func _place(p: Vector3) -> void:
	var ms = G.meridian
	ms.position = p
	ms.reset_physics_interpolation()
	G.cam.snap()


## the alien ships of this group stay by p: they attack the site, and our ships only when they come close
func _post(p: Vector3, from: int = 0) -> void:
	for k in range(from, G.fleet.escorts.size()):
		G.fleet.escorts[k].post = p
		G.fleet.escorts[k].post_on = true


func _checkpoint(n: int, what: String) -> void:
	if n <= checkpoint:
		return
	checkpoint = n
	show_banner("CHECKPOINT", what)


## alien warships within 30 km of the site wear it down
func _site_wear(i: int, at: Vector3, rate: float) -> void:
	var f = G.fleet
	for e in f.escorts:
		if e.alive and e.boom_t < 0 and not e.leaving and e.pos.distance_to(at) < 30000.0:
			site_hp[i] = maxf(0.0, site_hp[i] - rate * (2.0 if e.kind == 1 else 1.0))


## a skirmish: the battle the player set up on the skirmish screen
func start_skirmish(cfg: Dictionary) -> void:
	sk = cfg.duplicate()
	level = SKIRMISH
	cp_start = 0
	checkpoint = 0
	running = true
	t = 0
	phase = 0
	phase_t = 0
	result = ""
	result_t = 0
	reason = ""
	timer_text = ""
	allow_support = false
	wave = 0
	allies_lost = 0
	tut_step = -1
	objectives.clear()
	var e: Array = SK_ENEMY[sk["enemy"]]
	for g in ["Destroy every alien ship", "Do not lose your flagship"]:
		objectives.append({"text": g, "state": 0, "bonus": false})
	objectives.append({"text": "Lose no ships", "state": 0, "bonus": true})
	var f = G.fleet
	f.dmg_mul = [0.7, 1.0, 1.35][sk["diff"]]
	f.escort_mul = [0.8, 1.3, 2.0][sk["diff"]]
	f.carrier_armor = [1.0, 1.6, 2.6][sk["diff"]]
	G.wing.aliens_launch = sk["fighters"]
	var base := Vector3.ZERO
	if sk["where"] >= 0:
		base = G.theatre.arrival(sk["where"])
		_place(base)
	f.enemy_start = base + Vector3(26000, -900, -9000)
	f.enemy_rest = base + Vector3(12000, 400, -3000)
	if sk["ship"] == 1:
		G.support.call_in()
		G.cam.director = true
	show_banner("SKIRMISH", "%s  /  %s" % [e[0], G.theatre.area_name(base) if sk["where"] >= 0 else "HIGH ORBIT"])


func info() -> Dictionary:
	if level == SKIRMISH:
		var e: Array = SK_ENEMY[sk["enemy"]]
		return {"id": "skirmish", "name": "SKIRMISH", "kind": e[0], "ship": "ESV DAWNBREAKER" if sk["ship"] == 1 else "ESV MERIDIAN"}
	if level < 0:
		return {}
	return LEVELS[level]


## the mission's title line: "MISSION 3  /  HOLD THE LINE" or "SKIRMISH  /  BATTLE GROUP"
func title() -> String:
	if level == SKIRMISH:
		return "SKIRMISH  /  " + SK_ENEMY[sk["enemy"]][0]
	return "MISSION %d  /  %s" % [level + 1, info().get("name", "")]


func is_campaign() -> bool:
	return level >= 0 and level < LEVELS.size()


func stop() -> void:
	running = false
	level = -1
	allow_support = false
	tut_step = -1
	banner_t = -1
	objectives.clear()


func show_banner(a: String, b: String = "") -> void:
	banner = a
	banner_sub = b
	banner_t = 0


func _obj(i: int, state: int) -> void:
	if i < objectives.size() and objectives[i]["state"] != state:
		objectives[i]["state"] = state


func _end(won: bool, why: String) -> void:
	if result != "":
		return
	result = "win" if won else "lose"
	result_t = 0
	reason = why
	timer_text = ""
	if won:
		for o in objectives:
			if not o["bonus"] and o["state"] == 0:
				o["state"] = 1
		if is_campaign():
			G.profile.won(level, objectives[objectives.size() - 1]["state"] == 1, t)
		show_banner("MISSION COMPLETE", why)
	else:
		show_banner("MISSION FAILED", why)


## the player did something (main.gd and combat.gd tell us): salvo, cannon, rails, pods, nuke, target, guns,
## broadside, zoom, camera, enter
func on_action(a: String) -> void:
	flags[a] = true


# ================================================================= every frame
func step() -> void:
	if not running:
		return
	t += 1
	phase_t += 1
	if banner_t >= 0:
		banner_t += 1
		if banner_t > 300:
			banner_t = -1
	_count_losses()
	if result != "":
		result_t += 1
		if result_t == RESULT_DELAY:
			G.menu.open_result()
		return
	match info().get("id", ""):
		"training":
			_step_training()
		"picket":
			_step_picket()
		"hold":
			_step_hold()
		"hunter":
			_step_hunter()
		"storm":
			_step_storm()
		"hammer":
			_step_hammer()
		"night":
			_step_night()
		"last":
			_step_last()
		"skirmish":
			_step_skirmish()


func _count_losses() -> void:
	var n := 0
	for a in G.support.allies:
		if not a.alive:
			n += 1
	allies_lost = n


## the ship lost: the mission fails once she has broken up (so the player sees it happen)
func _lost(ship) -> bool:
	return ship.present and ship.wrecked and ship.wreck_t > 60


# ---------------------------------------------------------------- 1: training
func _tut_go(i: int) -> void:
	tut_step = i
	tut_t = 0
	tut_done_t = -1
	flags.erase("enter")
	_turned = 0.0
	_last_yaw = G.war.yaw
	_climbed = 0
	if i == 5:
		_spawn_scouts()
		_checkpoint(1, "the scouts")
	if i == 11:
		_obj(0, 1)
		_obj(1, 1)
		_scouts_due = -1                          # scouts already gone: the drill is over


func _spawn_scouts() -> void:
	G.fleet.start_fleet([0, 0], false)
	_scouts_due = -1


func _step_training() -> void:
	var war = G.war
	var f = G.fleet
	tut_t += 1
	_turned += absf(angle_difference(_last_yaw, war.yaw))
	_last_yaw = war.yaw
	if absf(war.climb) > 1.5:
		_climbed += 1
	if _lost(war):
		_end(false, "ESV MERIDIAN was destroyed")
		return
	# scouts destroyed before the drill is over: send two more
	if tut_step >= 5 and tut_step < 11 and f.fleet_t > f.last_jump and f.hostiles_left() == 0:
		if _scouts_due < 0:
			_scouts_due = 150
			G.main.say("Scouts destroyed - two more are on their way for the rest of the drill")
		else:
			_scouts_due -= 1
			if _scouts_due == 0:
				_spawn_scouts()
	if tut_done_t >= 0:                           # done: show the tick for a moment, then the next step
		tut_done_t += 1
		if tut_done_t >= 55:
			if tut_step < TUTORIAL.size() - 1:
				_tut_go(tut_step + 1)
		return
	if tut_step == TUTORIAL.size() - 1:
		if f.fleet_t > f.last_jump and f.hostiles_left() == 0 and _scouts_due < 0:
			_obj(2, 1)
			_obj(3, 1 if war.hull > 75.0 else 2)
			_end(true, "The scouts are destroyed. The Meridian is ready.")
		return
	var ok := _tut_check(tut_step)
	if not ok and tut_t > 90 and flags.has("enter") and tut_step > 0:
		ok = true                                 # ENTER skips a step the player already knows
	if ok and tut_t > 40:
		tut_done_t = 0
		G.sfx.play_at("door", G.cam.global_position, -8.0, 1.6)


func _tut_check(i: int) -> bool:
	var war = G.war
	var f = G.fleet
	match i:
		0:
			return flags.has("enter")
		1:
			return war.speed > 7.0
		2:
			return _turned > 0.5
		3:
			return _climbed > 40
		4:
			return (G.cam.mouse_used and (flags.has("zoom") or flags.has("camera"))) or tut_t > 900
		5:
			var any := false
			for e in f.escorts:
				if e.alive and e.t >= 30:
					any = true
			return any and flags.has("target")
		6:
			return flags.has("salvo")
		7:
			return flags.has("cannon")
		8:
			return flags.has("rails")
		9:
			return flags.has("broadside") and flags.has("guns")
		10:
			return flags.has("pods") and flags.has("nuke")
	return false


## the step on screen: [title, text, keys]
func tut_info() -> Array:
	if tut_step < 0:
		return []
	return TUTORIAL[tut_step]


# ---------------------------------------------------------------- 2: three attack waves
const PICKET_WAVES := [
	[[0, 0, 0], Vector3(24000, -500, -4000), Vector3(9500, 300, -1500)],
	[[0, 0, 0, 0], Vector3(5000, 700, 25000), Vector3(2500, 300, 10000)],
	[[0, 0, 0, 1], Vector3(-21000, -400, -13000), Vector3(-8500, 200, -6500)],
]


func _step_picket() -> void:
	var war = G.war
	var f = G.fleet
	if _lost(war):
		_obj(1, 2)
		_end(false, "ESV MERIDIAN was destroyed")
		return
	objectives[0]["text"] = "Destroy three attack waves   %d / 3" % wave
	match phase:
		0:                                        # the first wave comes after the title
			timer_text = "CONTACT IN  %d" % ceili((300 - phase_t) / 60.0)
			if phase_t >= 300:
				_launch_wave()
		1:                                        # a wave is fighting
			timer_text = "HOSTILES  %d" % f.hostiles_left()
			if f.fleet_t > f.last_jump and f.hostiles_left() == 0:
				wave += 1
				objectives[0]["text"] = "Destroy three attack waves   %d / 3" % wave
				if wave >= 3:
					_obj(0, 1)
					_obj(1, 1)
					_obj(2, 1 if war.hull > 50.0 else 2)
					_end(true, "The picket line holds.")
					return
				show_banner("WAVE %d DESTROYED" % wave, "next wave inbound")
				checkpoint = maxi(checkpoint, wave)
				phase = 2
				phase_t = 0
		2:                                        # a pause between waves
			timer_text = "NEXT WAVE IN  %d" % ceili((480 - phase_t) / 60.0)
			if phase_t >= 480:
				_launch_wave()


func _launch_wave() -> void:
	var w: Array = PICKET_WAVES[wave]
	var f = G.fleet
	f.enemy_start = w[1]
	f.enemy_rest = w[2]
	f.start_fleet(w[0], false)
	var where: String = ["AHEAD", "OFF THE STARBOARD BOW", "ASTERN"][wave]
	show_banner("WAVE %d" % (wave + 1), "hostiles jumping in " + where.to_lower())
	phase = 1
	phase_t = 0


# ---------------------------------------------------------------- 3: the story - the Meridian's last stand
const WINDOW_AT := 1500                         # fleet_t when the support fleet's slipspace window opens


func _step_hold() -> void:
	var f = G.fleet
	var ms = G.meridian
	var sup = G.support
	if phase == 0:
		if phase_t >= 240:
			f.start_fleet()
			phase = 1
			phase_t = 0
		return
	if ms.dying_t >= 0 or ms.wrecked:
		_obj(3, 2)
	if not sup.active():
		if f.fleet_t >= WINDOW_AT and not allow_support:
			allow_support = true
			_obj(0, 1)
			show_banner("SLIPSPACE WINDOW OPEN", "press  U  to call the support fleet")
			G.sfx.play_at("alarm", G.cam.global_position, -6.0, 1.2)
		if allow_support:
			timer_text = "PRESS  U  - SUPPORT FLEET READY"
		elif f.fleet_t >= 0:
			timer_text = "SLIPSPACE WINDOW IN  %d" % ceili((WINDOW_AT - f.fleet_t) / 60.0)
		if ms.wrecked and ms.wreck_t > 120:          # she is gone: the fleet jumps early to save the planet
			_obj(0, 1)
			G.main.call_support()
			show_banner("ESV MERIDIAN IS LOST", "the support fleet is jumping in early")
		return
	timer_text = ""
	allow_support = false
	_obj(0, 1)
	_obj(1, 1)
	if G.war == G.flag:
		_checkpoint(1, "the Dawnbreaker is here")
	if f.boom_t >= 150:
		_obj(2, 1)
		_obj(3, 1 if (ms.alive and not ms.wrecked) else 2)
		_end(true, "The alien carrier is destroyed. The line holds.")
		return
	if _lost(G.flag):
		_end(false, "ESV DAWNBREAKER was destroyed")



# ---------------------------------------------------------------- 4: two battle groups
const GROUP_A := [0, 0, 0, 0, 1, 1]
const GROUP_B := [0, 0, 0, 0, 1, 1, 1]


func _group_left(from: int, to: int) -> int:
	var n := 0
	var es: Array = G.fleet.escorts
	for i in range(from, mini(to, es.size())):
		var e = es[i]
		if not e.gone and not e.leaving and e.boom_t < 0:
			n += 1
	return n


func _step_hunter() -> void:
	var f = G.fleet
	var flag = G.flag
	if _lost(flag):
		_obj(2, 2)
		_end(false, "ESV DAWNBREAKER was destroyed")
		return
	if allies_lost > 2:
		_obj(3, 2)
	match phase:
		0:                                        # the support fleet arrives; the first group comes after the handover
			if G.war == flag and phase_t >= 520:
				f.start_fleet(GROUP_A, false)
				phase = 1
				phase_t = 0
				if cp_start > 0:                      # from the checkpoint: ALPHA is already gone
					for e in f.escorts:
						e.gone = true
				else:
					show_banner("BATTLE GROUP ALPHA", "four destroyers, two battleships - dead ahead")
		1:
			var left := _group_left(0, GROUP_A.size())
			timer_text = "ALPHA  %d   /   BRAVO  -" % left
			if left <= 2 or phase_t > 3600:
				var fwd := Vector3(sin(flag.yaw), 0, cos(flag.yaw))
				var side := Vector3(cos(flag.yaw), 0, -sin(flag.yaw))
				var c: Vector3 = flag.position
				f.add_group(GROUP_B, c - side * 26000.0 + fwd * 6000.0 + Vector3(0, 900, 0), c - side * 10000.0 + fwd * 3000.0, 60)
				show_banner("BATTLE GROUP BRAVO", "four destroyers, three battleships - on the flank")
				phase = 2
				phase_t = 0
		2:
			var a := _group_left(0, GROUP_A.size())
			var b := _group_left(GROUP_A.size(), GROUP_A.size() + GROUP_B.size())
			timer_text = "ALPHA  %d   /   BRAVO  %d" % [a, b]
			if a == 0:
				_obj(0, 1)
				_checkpoint(1, "battle group ALPHA destroyed")
			if b == 0 and phase_t > 120:
				_obj(1, 1)
			if a == 0 and b == 0 and phase_t > 120:
				_obj(2, 1)
				_obj(3, 1 if allies_lost <= 2 else 2)
				_end(true, "Both battle groups are destroyed.")


# ---------------------------------------------------------------- 5: the last battle
func _step_last() -> void:
	var f = G.fleet
	var flag = G.flag
	var ms = G.meridian
	if ms.dying_t >= 0 or ms.wrecked:
		_obj(3, 2)
	if _lost(flag):
		_obj(2, 2)
		_end(false, "ESV DAWNBREAKER was destroyed")
		return
	match phase:
		0:
			if G.war == flag and phase_t >= 520:
				f.start_fleet()
				phase = 1
				phase_t = 0
		1:                                        # the carrier fights; when its shield fails (or after a while) the flank comes
			timer_text = "CARRIER  SHIELD %d%%   HULL %d%%" % [roundi(f.enemy_shield), roundi(f.enemy_hull)] if f.enemy_alive else ""
			if cp_start > 0 and not _cp_done and f.enemy_alive and f.enemy_t > 160:
				_cp_done = true                       # from the checkpoint: the carrier's shield is already down
				f.enemy_shield = 0.0
			if f.boom_t < 0 and ((f.enemy_alive and f.enemy_shield <= 0.0) or f.fleet_t > 2700):
				var back := -Vector3(sin(flag.yaw), 0, cos(flag.yaw))
				var c: Vector3 = flag.position
				f.add_group([0, 0, 0, 0, 1, 1], c + back * 27000.0 + Vector3(4000, -700, 0), c + back * 9000.0, 60)
				show_banner("CONTACTS ASTERN", "a second group is jumping in behind the fleet")
				checkpoint = maxi(checkpoint, 1)
				G.sfx.play_at("alarm", G.cam.global_position, -6.0, 1.2)
				phase = 2
				phase_t = 0
			_check_carrier()
		2:
			timer_text = "CARRIER  SHIELD %d%%   HULL %d%%" % [roundi(f.enemy_shield), roundi(f.enemy_hull)] if f.enemy_alive else ""
			if _group_left(8, f.escorts.size()) == 0 and phase_t > 200:
				_obj(1, 1)
			_check_carrier()


func _check_carrier() -> void:
	var f = G.fleet
	var ms = G.meridian
	if f.boom_t >= 150:
		_obj(0, 1)
		_obj(1, 1)
		_obj(3, 1 if (ms.alive and not ms.wrecked) else 2)
		_end(true, "The alien carrier is destroyed. The invasion is broken.")


# ---------------------------------------------------------------- 5: SHARD STORM, in a Kestrel
const STORM_KILLS := 12


func _step_storm() -> void:
	var flag = G.flag
	var w = G.wing
	var pl = G.pilot
	if _lost(flag):
		_obj(2, 2)
		_end(false, "ESV DAWNBREAKER was destroyed")
		return
	if pl.stage == "fly":
		_obj(0, 1)
	objectives[1]["text"] = "Shoot down %d Shards   %d / %d" % [STORM_KILLS, mini(w.player_kills, STORM_KILLS), STORM_KILLS]
	if w.player_kills >= STORM_KILLS:
		_obj(1, 1)
	if pl.downs > 0:
		_obj(3, 2)
	match phase:
		0:                                        # first wave: once you are out (or after half a minute)
			timer_text = "SHARDS INBOUND"
			if flag.present and G.support.called_t > G.support.HANDOVER and (pl.stage == "fly" and pl.stage_t > 200 or phase_t > 2400):
				_storm_wave()
		1:
			timer_text = "WAVE %d   /   SHARDS %d" % [wave, w.shards_alive()]
			if w.shards_alive() <= 2 and phase_t > 400:
				if wave >= 3 and w.player_kills >= STORM_KILLS:
					if w.shards_alive() == 0:
						_obj(2, 1)
						_obj(3, 1 if pl.downs == 0 else 2)
						_end(true, "The Shard waves are broken. Anchorage is safe.")
				elif wave >= 8:
					if w.shards_alive() == 0:
						_obj(1, 2)
						_end(false, "The strike force got through: too few Shards stopped")
				else:
					if wave <= 2:
						_checkpoint(wave, "wave %d broken" % wave)
					show_banner("WAVE %d BROKEN" % wave, "more Shards inbound")
					phase = 2
					phase_t = 0
		2:
			timer_text = "NEXT WAVE IN  %d" % ceili((360 - phase_t) / 60.0)
			if phase_t >= 360:
				_storm_wave()


func _storm_wave() -> void:
	var flag = G.flag
	var a := randf() * TAU
	var at: Vector3 = flag.position + Vector3(cos(a), randf_range(-0.15, 0.25), sin(a)) * 9000.0
	G.wing.spawn_wave(14, at)
	wave += 1
	show_banner("WAVE %d" % wave, "fourteen Shards, %d km out" % roundi(flag.position.distance_to(at) * 0.005))
	G.sfx.play_at("alarm", G.cam.global_position, -8.0, 1.3)
	phase = 1
	phase_t = 0


# ---------------------------------------------------------------- 6: HAMMERFALL, in an Anvil
func _step_hammer() -> void:
	var f = G.fleet
	var pl = G.pilot
	var rp: Vector3 = G.theatre.zone_pos(1)
	if _lost(G.flag):
		_end(false, "ESV DAWNBREAKER was destroyed")
		return
	var left: int = f.hostiles_left()
	if phase < 2:
		_site_wear(0, rp, 0.0045)
		if site_hp[0] <= 0.0:
			_obj(2, 2)
			_end(false, "Talon Relay has gone silent")
			return
	if pl.craft != null and pl.stage == "fly" and pl.craft.p.distance_to(rp) < 16000.0:
		_obj(0, 1)
	objectives[1]["text"] = "Destroy the three destroyers   %d / 3" % (3 - left)
	match phase:
		0:                                        # your wingmen follow you off the deck
			if pl.stage == "fly":
				G.wing.launch_some(G.flag, G.wing.ANVIL, 3)
				phase = 1
				phase_t = 0
		1:
			if left <= 1 and cp_start == 0:
				_checkpoint(1, "one destroyer down")
			if f.fleet_t > f.last_jump and left == 0:
				_obj(0, 1)
				_obj(1, 1)
				_obj(2, 1)
				show_banner("RELAY SAVED", "now bring your Anvil home  -  R lands you")
				G.wing.recall()
				phase = 2
				phase_t = 0
		2:
			if pl.landings > 0:
				_obj(3, 1)
				_end(true, "Talon Relay is saved, and VA-27 is home.")
			elif phase_t > 5400:
				_obj(3, 2)
				_end(true, "Talon Relay is saved.")


# ---------------------------------------------------------------- 7: LONG NIGHT, across the map
func _step_night() -> void:
	var f = G.fleet
	var th = G.theatre
	var flag = G.flag
	if _lost(flag):
		_obj(2, 2)
		_end(false, "ESV DAWNBREAKER was destroyed")
		return
	if allies_lost > 2:
		_obj(3, 2)
	match phase:
		0:                                        # the fleet gathers, then the relay calls for help
			if G.war == flag and phase_t >= 420:
				var rp: Vector3 = th.zone_pos(1)
				f.enemy_start = rp + Vector3(16000, 500, -9000)
				f.enemy_rest = rp + Vector3(4000, 300, -2500)
				f.start_fleet([0, 0, 0, 1], false)
				_post(rp)
				th.dest = 1
				show_banner("TALON RELAY UNDER ATTACK", "TAB for the map, 2 picks the relay, J jumps")
				G.sfx.play_at("alarm", G.cam.global_position, -6.0, 1.2)
				phase = 1
				phase_t = 0
		1:
			_site_wear(0, th.zone_pos(1), 0.0035)
			timer_text = "RELAY %d%%   /   SHIPYARD %d%%" % [roundi(site_hp[0]), roundi(site_hp[1])]
			if site_hp[0] <= 0.0:
				_obj(0, 2)
				_end(false, "Talon Relay was destroyed")
				return
			if f.fleet_t > f.last_jump and f.hostiles_left() == 0:
				_obj(0, 1)
				_checkpoint(1, "the relay is safe")
				phase = 2
				phase_t = 0
		2:
			timer_text = "RELAY %d%%   /   SHIPYARD %d%%" % [roundi(site_hp[0]), roundi(site_hp[1])]
			if phase_t >= 600:
				var ap: Vector3 = th.zone_pos(0)
				f.enemy_start = ap + Vector3(-15000, 600, 12000)
				f.enemy_rest = ap + Vector3(-4200, 300, 3400)
				f.start_fleet([0, 0, 0, 0, 1, 1], false)
				_post(ap)
				th.dest = 0
				show_banner("ANCHORAGE UNDER ATTACK", "a battle group at the shipyard - TAB, 1, J")
				G.sfx.play_at("alarm", G.cam.global_position, -6.0, 1.2)
				phase = 3
				phase_t = 0
		3:
			_site_wear(1, th.zone_pos(0), 0.003)
			timer_text = "RELAY %d%%   /   SHIPYARD %d%%" % [roundi(site_hp[0]), roundi(site_hp[1])]
			if site_hp[1] <= 0.0:
				_obj(1, 2)
				_end(false, "Anchorage was destroyed")
				return
			if f.fleet_t > f.last_jump and f.hostiles_left() == 0:
				_obj(1, 1)
				_obj(2, 1)
				_obj(3, 1 if allies_lost <= 2 else 2)
				_end(true, "The relay and the shipyard both stand.")


# ---------------------------------------------------------------- a skirmish
func _step_skirmish() -> void:
	var f = G.fleet
	var war = G.war
	var e: Array = SK_ENEMY[sk["enemy"]]
	var lead = G.flag if sk["ship"] == 1 else G.meridian
	if _lost(lead):
		_obj(1, 2)
		_end(false, lead.ship_name + " was destroyed")
		return
	if ship_lost_count() > 0:
		_obj(2, 2)
	match phase:
		0:
			var ready: bool = war == lead if sk["ship"] == 1 else true
			timer_text = "CONTACT IN  %d" % ceili(maxf(0.0, 300 - phase_t) / 60.0) if ready else ""
			if ready and phase_t >= 300:
				f.start_fleet(e[1], e[2])
				if sk["fighters"] and not e[2]:
					G.wing.spawn_wave(16, f.enemy_rest + Vector3(0, 400, 0))
				show_banner("CONTACT", e[0].to_lower() + " jumping in")
				phase = 1
				phase_t = 0
		1:
			timer_text = "HOSTILES  %d" % f.hostiles_left()
			if e[3] and wave == 0 and phase_t > 1200:      # the second group, on the flank
				wave = 1
				var side := Vector3(cos(war.yaw), 0, -sin(war.yaw))
				f.add_group(e[1], war.position - side * 26000.0 + Vector3(0, 800, 0), war.position - side * 10000.0, 60)
				show_banner("SECOND GROUP", "on the flank")
			if f.fleet_t > f.last_jump and f.hostiles_left() == 0 and (not e[3] or wave == 1) and phase_t > 200:
				_obj(0, 1)
				_obj(1, 1)
				_obj(2, 1 if ship_lost_count() == 0 else 2)
				_end(true, "Every alien ship is destroyed.")


## the line under the fighter's display in the fighter missions ("" = the usual one)
func pilot_text() -> String:
	if result != "":
		return ""
	match info().get("id", ""):
		"storm":
			return "SHARD STORM  -  %d SHARDS  /  YOUR KILLS %d OF %d" % [G.wing.shards_alive(), G.wing.player_kills, STORM_KILLS]
		"hammer":
			if phase == 2:
				return "RELAY SAVED  -  R TO FLY HOME AND LAND"
			var c = G.pilot.craft
			var d: float = c.p.distance_to(G.theatre.zone_pos(1)) * 0.005 if c != null else 0.0
			return "TALON RELAY %d%%  -  %d KM  -  %d DESTROYERS" % [roundi(site_hp[0]), roundi(d), G.fleet.hostiles_left()]
	return ""


# ================================================================= for the display and the result screen
func time_text(frames: int) -> String:
	var s := frames / 60
	return "%d:%02d" % [s / 60, s % 60]


func ship_lost_count() -> int:
	var n := allies_lost
	if G.meridian.wrecked:
		n += 1
	if G.flag.present and G.flag.wrecked:
		n += 1
	return n
