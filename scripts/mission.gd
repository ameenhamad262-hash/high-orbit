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
		"where": "OTHRYS SHIPYARD  /  1910 SHIP TIME",
		"brief": "The battle groups are gone, but an alien strike force has slipped past the picket and is throwing everything it has at the shipyard. The Dawnbreaker is covering Othrys. Get your Kestrel off the catapult and break up the Shard waves before they reach her.",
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
		"goals": ["Save Talon Relay", "Save Othrys Shipyard", "Do not lose the Dawnbreaker"],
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
	{
		"id": "unbound", "name": "PROMETHEUS UNBOUND", "kind": "DEFENCE", "ship": "ESV DAWNBREAKER",
		"where": "OTHRYS SHIPYARD  /  THE FORGE",
		"brief": "ESV PROMETHEUS is ninety percent built, and the aliens know it. Everything they have left is coming for the Forge. Hold the line east of it with the Dawnbreaker - damaged as she is - the fleet, the yard's shield and its Aegis platforms, while Yardmaster Oda's crews finish her. Every alien ship that gets past the line stops the work.",
		"goals": ["Hold the line until the Prometheus is finished", "Keep Othrys and the Forge standing", "Do not lose the Dawnbreaker"],
		"bonus": "Never let the inner shield fall",
		"tip": "The bar at the top is the Prometheus. It stops while an alien ship is west of the line or the inner shield is down. The shield pillars feed the shield: keep the aliens off them.",
	},
	{
		"id": "trial", "name": "TRIAL BY FIRE", "kind": "STRIKE", "ship": "ESV PROMETHEUS",
		"where": "LANTERN RELAY  /  THE BREACH FRONT",
		"brief": "Your first command of the Prometheus. An alien force is massing on Lantern Relay, the fleet's eye on the Breach. Take her in, put the Titans among them and show them what PYRPHOROS does - then break whatever comes through after them.",
		"goals": ["Take command of the Prometheus", "Drop the Titans  [Z]", "Break the force at Lantern", "Do not lose the Prometheus"],
		"bonus": "Keep Lantern Relay above half strength",
		"tip": "SPACE charges PYRPHOROS: four seconds, then a beam that burns everything along its line - point her at them first. Z drops the Titans, SHIFT + Z calls them home.",
	},
	{
		"id": "blind", "name": "BLIND SPOTS", "kind": "FLEET ACTION", "ship": "ESV PROMETHEUS",
		"where": "ECHO RELAY  /  VIGIL RELAY",
		"brief": "The aliens have learned what the relays are worth. Echo, which guards the shipyard's back door, has gone dark, and Vigil will be next. Without them the fleet is blind and the jump drive has nowhere to go. Retake both, and stay until they are repaired.",
		"goals": ["Retake Echo Relay", "Retake Vigil Relay", "Repair both relays", "Do not lose the Prometheus"],
		"bonus": "Lose no more than two escorts",
		"tip": "TAB opens the map: 0 picks Echo, 8 picks Vigil, J jumps. Our ships repair a relay from within 5 km of it once no alien warship is near.",
	},
	{
		"id": "gambit", "name": "IRONFALL GAMBIT", "kind": "AMBUSH", "ship": "ESV PROMETHEUS",
		"where": "IRONFALL ASTEROIDS",
		"brief": "Fleet intelligence has a battle group's course: straight through the Ironfall asteroids. The rocks are big enough to hide even the Prometheus. Lie in wait, let them come deep into the field, then drop the Titans among them and spring the trap. Expect them to send help.",
		"goals": ["Lie in wait among the rocks", "Spring the ambush  [Z]", "Destroy battle group ALPHA", "Destroy the relief group", "Do not lose the Prometheus"],
		"bonus": "Lose no more than two Titans",
		"tip": "They drop in at the edge of the field and come through it. Drop the Titans (Z) once they are close: the Titans hunt between the rocks on their own. Then watch your flank.",
	},
	{
		"id": "breach", "name": "THROUGH THE BREACH", "kind": "BOARDING", "ship": "ESV PROMETHEUS  /  ANVIL",
		"where": "THE BREACH  /  900 KM OUT",
		"brief": "To end this we have to find where they come from, and only their carriers know the way. Take the fleet to the Breach and cripple the carrier that guards it - cripple, not kill. Then fly an Anvil and a boarding team onto her spine and tear the jump coordinates out of her before she blows.",
		"goals": ["Cripple the carrier", "Put the boarding team aboard", "Get clear before she blows", "Do not lose the Prometheus"],
		"bonus": "Keep the Prometheus's hull above half",
		"tip": "Her hull will not go below 30% - when it gets there, you fly. Stay over the marker on her spine while the team works (S slows you down), then get at least 50 km away.",
	},
	{
		"id": "gathering", "name": "GATHERING OF TITANS", "kind": "DEFENCE", "ship": "ESV PROMETHEUS",
		"where": "OTHRYS SHIPYARD",
		"brief": "Every ship humanity has left is gathering at Othrys for the jump to Tartarus, and the aliens have seen it. They are throwing everything at the yard to stop it. Hold them off until the last ships are in formation, then take the fleet through.",
		"goals": ["Hold until the fleet is assembled", "Keep Othrys standing", "Jump the fleet to Tartarus  [J]", "Do not lose the Prometheus"],
		"bonus": "Never let the inner shield fall",
		"tip": "The bar is the fleet coming together. It stops while alien warships are close to the yard. When it is full and the sky is clear, J takes the whole fleet through.",
	},
	{
		"id": "titanomachy", "name": "TITANOMACHY", "kind": "FINAL BATTLE", "ship": "ESV PROMETHEUS  /  THE TITANS",
		"where": "TARTARUS  /  THE ALIEN HOMEWORLD",
		"brief": "Tartarus: their world, two and a half times the size of Earth, and everything they have left. The home fleet. Three Bastions whose lances reach 300 km. Two Hive Yards printing new warships in light. And over the pole, the Hive Throne. Break them all. Only PYRPHOROS can kill the Throne's eye.",
		"goals": ["Break the home fleet", "Silence the three Bastions", "Destroy both Hive Yards", "Destroy the Hive Throne", "Do not lose the Prometheus"],
		"bonus": "Lose no more than three Titans",
		"tip": "Shatter a Bastion's three shield crystals before you try the spire. The Throne's shield spires can be hurt only once every Bastion is down; when the spires and the beam horns are gone, the eye opens.",
	},
]

# PROJECT TITAN: how far the Prometheus is built in each mission (yard_build.gd set_stage), how far along that is,
# and what Yardmaster Oda says about it as the mission starts
const LADDER := [[1, 8, "KEEL AND SPINE LAID"], [2, 18, "EVERY RIB UP"], [3, 30, "STERN AND ENGINES IN"], [4, 45, "MIDSHIPS PLATED"],
	[5, 58, "COMMAND TOWER UP"], [6, 70, "PROW AND COLLARS  /  FIRST 3 TITANS"], [7, 82, "PAINTED  /  ALL 12 TITANS"],
	[8, 90, "LIGHTS ON"], [8, 90, "FINISHED DURING THE BATTLE"]]
const ODA := [
	"Captain, Oda at Othrys. We laid her keel this morning: thirty-five kilometres of spine. Keep the scouts off my yard.",
	"Every rib is up. From the Crown she looks like a whale skeleton. Hold that picket - I have welders all over her.",
	"Stern closed and all seven engines in their bells. If the main fleet gets past you, it gets her too.",
	"Two thirds of her plated and the flight decks taking shape. Bring your escorts home, Admiral - I need the crews.",
	"The Acropolis is up, and the Shards have noticed: it is the tallest thing in the yard. Keep them off it.",
	"Prow and collars on, and the first three Titans in their cradles. She needs that relay's beacon, Wren.",
	"She is painted. All twelve Titans clamped under her, the coils going in one by one. Don't let them near the Forge.",
	"Lights on. Ninety percent. She looks finished, Admiral, but she is not. Buy me the time.",
	"Ninety percent. Give me twelve minutes. Hold them east of the Forge and I will give you a ship.",
]


## the stage the Prometheus stands at for mission i (and in Free Play: where the campaign has got to)
static func titan_stage(i: int) -> int:
	return LADDER[i][0] if i < LADDER.size() else 9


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
var prom_pct := 90.0                            # PROMETHEUS UNBOUND: how far she is built
var prom_bar := -1.0                            # the bar the display draws at the top (-1: none)
var line_broken := false                        # an alien ship is west of the line
var line_clear_t := 0                           # frames the line has held
const LINE_X := 11000.0                         # the line, in the yard's own space (x): east of the Forge's gate
const BUILD_FRAMES := 36000.0                   # 90% -> 100% takes ten minutes while the line holds
const WAVE_2 := 15600
const WAVE_3 := 29400
var bar_label := "ESV PROMETHEUS  -  FITTING OUT"  # the bar at the top of the display (hud.gd)
var bar_from := 90.0                            # the bar's empty end
var bar_stopped := "THE LINE IS BROKEN  -  WORK STOPPED"
var goal_zone := -1                             # where the fleet is needed (the bot jumps there; -1 nowhere)
var board_k := 0.0                              # THROUGH THE BREACH: how far the boarding team has got (0..1)
var jump_ready := false                         # GATHERING OF TITANS: J takes the fleet to Tartarus
var n_home := 0                                 # TITANOMACHY: the home fleet's escorts (the first ones)
var _said_eye := false
const ASSEMBLE_FRAMES := 21000.0                # GATHERING OF TITANS: the fleet comes together in six minutes
const BOARD_FRAMES := 420.0                     # the boarding team needs seven seconds over her spine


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
	prom_bar = -1.0
	bar_label = "ESV PROMETHEUS  -  FITTING OUT"
	bar_from = 90.0
	bar_stopped = "THE LINE IS BROKEN  -  WORK STOPPED"
	goal_zone = -1
	board_k = 0.0
	jump_ready = false
	n_home = 0
	_said_eye = false
	line_broken = false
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
	G.theatre.yard.set_stage(titan_stage(i))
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
			G.stations.set_hull(G.stations.site_of_zone(1), site_hp[0])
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
		"unbound":
			f.dmg_mul = 1.1
			f.escort_mul = 1.5
			prom_pct = 90.0 + (3.5 if cp == 1 else (7.0 if cp >= 2 else 0.0))
			prom_bar = prom_pct
			line_broken = false
			_place(G.theatre.arrival(0))
			G.support.call_in()
			G.cam.director = true
			if cp >= 1:
				wave = cp
		"last":
			f.dmg_mul = 1.3
			f.escort_mul = 2.0
			f.carrier_armor = 3.5
			f.carrier_regen = 0.06
			f.enemy_start = Vector3(28000, -900, -9000)
			f.enemy_rest = Vector3(13000, 400, -3000)
			G.support.call_in()
			G.cam.director = true
		"trial":
			f.dmg_mul = 1.2
			f.escort_mul = 2.4
			f.carrier_armor = 5.0
			f.carrier_regen = 0.03
			_prom_fleet(G.theatre.arrival(8), G.theatre.zone_pos(8) + Vector3(20000, 0, -12000))
			if cp >= 1:
				G.stations.set_hull(G.stations.site_of_zone(8), 70.0)
		"blind":
			f.dmg_mul = 1.1
			f.escort_mul = 2.4
			var st = G.stations
			st.set_hull(st.site_of_zone(9), 35.0 if cp == 0 else 80.0)
			if cp >= 2:
				st.set_hull(st.site_of_zone(7), 55.0)
			_prom_fleet(G.theatre.arrival(0) if cp == 0 else G.theatre.arrival(9), G.theatre.zone_pos(9))
		"gambit":
			f.dmg_mul = 1.15
			f.escort_mul = 2.6
			_prom_fleet(G.theatre.arrival(3), G.theatre.zone_pos(3) + Vector3(30000, 0, 8000))
		"breach":
			f.dmg_mul = 1.15
			f.escort_mul = 2.4
			f.carrier_armor = 3.0
			_prom_fleet(G.theatre.arrival(4), G.theatre.zone_pos(4))
		"gathering":
			f.dmg_mul = 1.15
			f.escort_mul = 2.4
			f.carrier_armor = 5.0
			f.carrier_regen = 0.03
			prom_bar = [0.0, 40.0, 70.0][mini(cp, 2)]
			bar_from = 0.0
			bar_label = "THE FLEET  -  ASSEMBLING FOR TARTARUS"
			bar_stopped = "ALIEN WARSHIPS AT THE YARD  -  ASSEMBLY STOPPED"
			wave = cp
			_prom_fleet(G.theatre.arrival(0), G.theatre.yard_point(Vector3(30000, 0, 0)))
		"titanomachy":
			f.dmg_mul = 1.2
			f.escort_mul = 2.6
			f.carrier_armor = 6.0
			f.carrier_regen = 0.04
			var ta = G.tartarus
			ta.reset()
			ta.show_world(true)
			if cp >= 2:                               # from the checkpoint: the Bastions are already down
				for q in ta.parts:
					if q.kind == "bastion" or q.kind == "crystal":
						q.alive = false
						q.hp = 0.0
						if q.node != null:
							q.node.visible = q.kind == "bastion"
							q.node.scale = Vector3(1, 0.35, 1)
			_prom_fleet(ta.w(Vector3(-9000, 600, 2000)), ta.w(Vector3(40000, 0, 0)))


## missions 10-15: the fleet jumps in round `at` facing `face`, and the Prometheus comes last; the player takes her
func _prom_fleet(at: Vector3, face: Vector3) -> void:
	G.fleet.carrier_pd = 0.3                      # (the last carriers have learned: most missiles never reach them)
	_place(at)
	G.support.with_prom = true
	G.support.face_to = face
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


## the aliens attacking the shipyard circle outside its shield (an oval round it), not through it
func _post_yard() -> void:
	var yb = G.theatre.yard
	for e in G.fleet.escorts:
		if e.post_on:
			e.post = yb.world(yb.SHIELD_C)
			e.post_ax = yb.SHIELD_R.x + 2600.0
			e.post_az = yb.SHIELD_R.z + 2600.0
			e.post_yaw = yb.YAW


func _checkpoint(n: int, what: String) -> void:
	if n <= checkpoint:
		return
	checkpoint = n
	show_banner("CHECKPOINT", what)


## alien warships within 150 km of the site wear it down - through its shields first (stations.gd). site_hp[0] is
## Talon Relay's hull, site_hp[1] the shipyard's.
func _site_wear(i: int, at: Vector3, rate: float) -> void:
	var f = G.fleet
	var si: int = G.stations.site_of_zone(1 if i == 0 else 0)
	for e in f.escorts:
		if e.alive and e.boom_t < 0 and not e.leaving and e.pos.distance_to(at) < 30000.0:
			G.stations.wear(si, e.pos, rate * (2.0 if e.kind == 1 else 1.0))
	site_hp[i] = G.stations.sites[si].hull


## the site's line for the timer: its shields and hull
func _site_text() -> String:
	var st = G.stations
	return "TALON  %s     OTHRYS  %s" % [st.status(st.site_of_zone(1)), st.status(0)]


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
	if sk["ship"] >= 1:
		G.support.with_prom = sk["ship"] == 2
		G.support.call_in()
		G.cam.director = true
	show_banner("SKIRMISH", "%s  /  %s" % [e[0], G.theatre.area_name(base) if sk["where"] >= 0 else "HIGH ORBIT"])


func info() -> Dictionary:
	if level == SKIRMISH:
		var e: Array = SK_ENEMY[sk["enemy"]]
		return {"id": "skirmish", "name": "SKIRMISH", "kind": e[0], "ship": ["ESV MERIDIAN", "ESV DAWNBREAKER", "ESV PROMETHEUS"][sk["ship"]]}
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
	prom_bar = -1.0
	jump_ready = false
	goal_zone = -1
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


func _end(won: bool, why: String, force: bool = false) -> void:
	if result != "":
		return
	if G.no_enemies and not force:                # a demonstration (ENEMIES off): the mission never ends by itself
		if won:
			show_banner("DEMO", why)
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
	if t == 150 and level >= 0 and level < ODA.size() and cp_start == 0:     # the Yardmaster's word on the Prometheus
		G.dialog.say("oda", ODA[level])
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
		"unbound":
			_step_unbound()
		"trial":
			_step_trial()
		"blind":
			_step_blind()
		"gambit":
			_step_gambit()
		"breach":
			_step_breach()
		"gathering":
			_step_gathering()
		"titanomachy":
			_step_titanomachy()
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
						_end(true, "The Shard waves are broken. Othrys is safe.")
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
			timer_text = _site_text()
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
			timer_text = _site_text()
			if phase_t >= 600:
				var ap: Vector3 = th.zone_pos(0)
				f.enemy_start = th.yard_point(Vector3(-16000, 600, 17000))       # in from the north-west, outside the shield
				f.enemy_rest = th.yard_point(Vector3(-5000, 400, 7200))
				f.start_fleet([0, 0, 0, 0, 1, 1], false)
				_post(ap)
				_post_yard()
				th.dest = 0
				show_banner("OTHRYS UNDER ATTACK", "a battle group at the shipyard - TAB, 1, J")
				G.sfx.play_at("alarm", G.cam.global_position, -6.0, 1.2)
				phase = 3
				phase_t = 0
		3:
			_site_wear(1, th.zone_pos(0), 0.0055)
			timer_text = _site_text()
			if site_hp[1] <= 0.0:
				_obj(1, 2)
				_end(false, "Othrys Shipyard was destroyed")
				return
			if f.fleet_t > f.last_jump and f.hostiles_left() == 0:
				_obj(1, 1)
				_obj(2, 1)
				_obj(3, 1 if allies_lost <= 2 else 2)
				_end(true, "The relay and the shipyard both stand.")


# ---------------------------------------------------------------- 9: PROMETHEUS UNBOUND
func _step_unbound() -> void:
	var f = G.fleet
	var th = G.theatre
	var yb = th.yard
	var flag = G.flag
	if phase < 9:
		if _lost(flag):
			_obj(2, 2)
			_end(false, "ESV DAWNBREAKER was destroyed")
			return
		_site_wear(1, th.zone_pos(0), 0.0045)
		if site_hp[1] <= 0.0:
			_obj(1, 2)
			_end(false, "Othrys and the Forge are lost")
			return
		var inner_up: bool = G.stations.sites[0].inner > 0.0
		if not inner_up:
			_obj(3, 2)
		_check_line(yb)
		if phase >= 1 and not line_broken and inner_up and prom_pct < 100.0:
			var before := prom_pct
			prom_pct = minf(100.0, prom_pct + 10.0 / BUILD_FRAMES)
			for m in [92.0, 94.0, 96.0, 98.0]:
				if before < m and prom_pct >= m:
					G.dialog.say("oda", ["Ninety-two. The collars are aligned.", "Ninety-four. Coils charged, one bank to go.",
						"Ninety-six. Give me four more minutes and she's yours, Admiral.", "Ninety-eight. Crews are clearing the Forge."][[92.0, 94.0, 96.0, 98.0].find(m)])
		prom_bar = prom_pct
		var st: String = G.stations.status(0)
		timer_text = "THE LINE:  %s     OTHRYS  %s" % ["BROKEN - THE WORK HAS STOPPED" if line_broken else "HOLDING", st]
	match phase:
		0:                                        # the fleet gathers at the Forge's east end; the Dawnbreaker took hits getting here
			if G.war == flag and phase_t >= 300:
				flag.hull = minf(flag.hull, 62.0)
				flag.shield = 40.0
				G.dialog.say("hale", "This is Hale. The Dawnbreaker is hurt but she can fight. Form on me east of the Forge. Nothing gets past us.")
				var east := Vector3(30000, 700, 5000)
				f.enemy_start = th.yard_point(east)
				f.enemy_rest = th.yard_point(Vector3(15500, 300, 1500))
				var kinds := [0, 0, 0, 0]
				if wave >= 1:
					kinds = [1, 1, 0, 0, 0]
				if wave >= 2:
					kinds = [1, 1, 1, 0, 0, 0]
				f.start_fleet(kinds, wave >= 2)
				if wave >= 2:
					f.enemy_start = th.yard_point(Vector3(34000, 900, -2000))
					f.enemy_rest = th.yard_point(Vector3(14500, 400, 0))
				_post(th.yard_point(Vector3(14000, 0, 0)))
				show_banner("HOLD THE LINE", "nothing gets west of the Forge's gate")
				phase = 1
				phase_t = 0
				t = [0, WAVE_2, WAVE_3][mini(wave, 2)]
		1, 2, 3:
			_creep_posts(yb)
			if phase == 1 and t >= WAVE_2 and wave < 1:      # wave 2: battleships for the south pillars and the berths
				wave = 1
				f.add_group([1, 1, 0, 0, 0], th.yard_point(Vector3(26000, -600, -12000)), th.yard_point(Vector3(9800, 0, -5200)), 0)
				_post(th.yard_point(Vector3(9000, 0, -4300)), f.escorts.size() - 5)
				show_banner("WAVE 2", "battleships going for the south pillars and the berths")
				G.dialog.say("ops", "Battleships inbound from the south-east. They are going for the pillars.")
				_checkpoint(1, "the second wave")
				G.sfx.play_at("alarm", G.cam.global_position, -6.0, 1.2)
				phase = 2
			if phase <= 2 and t >= WAVE_3 and wave < 2:      # wave 3: the carrier group, at the gate
				wave = 2
				f.add_group([1, 0, 0, 0], th.yard_point(Vector3(36000, 800, 3000)), th.yard_point(Vector3(15000, 300, 1200)), 0)
				f.bring_carrier(th.yard_point(Vector3(38000, 1200, 0)), th.yard_point(Vector3(17000, 500, 0)))
				_post(th.yard_point(Vector3(13000, 0, 0)), f.escorts.size() - 4)
				show_banner("WAVE 3", "the carrier group is driving at the Forge's gate")
				G.dialog.say("hale", "There's the carrier. Everything we have, on that ship.")
				_checkpoint(2, "the carrier group")
				G.sfx.play_at("alarm", G.cam.global_position, -6.0, 1.2)
				phase = 3
			if prom_pct >= 100.0 and not line_broken:
				line_clear_t += 1
				if line_clear_t > 60:
					_obj(0, 1)
					phase = 9
					phase_t = 0
					prom_bar = -1.0
					timer_text = ""
					_launch_cutscene()
			else:
				line_clear_t = 0
		9:
			pass


## is any alien ship west of the line (and near the yard)? It stops the work on her.
func _check_line(yb) -> void:
	var f = G.fleet
	var was := line_broken
	line_broken = false
	var inv: Basis = yb.B.inverse()
	var o: Vector3 = yb.root.position
	for e in f.escorts:
		if e.alive and e.t >= 0 and e.boom_t < 0 and not e.leaving:
			var l: Vector3 = inv * (e.pos - o)
			if l.x < LINE_X and absf(l.z) < 7000.0 and l.x > -12000.0:
				line_broken = true
	if f.enemy_alive and f.enemy_t >= 0 and f.boom_t < 0:
		var l: Vector3 = inv * (f.enemy_pos() - o)
		if l.x < LINE_X and absf(l.z) < 7000.0:
			line_broken = true
	if line_broken and not was:
		show_banner("THE LINE IS BROKEN", "alien ships west of the Forge's gate: the work has stopped")
		G.dialog.say("oda", "They're in the yard! I'm pulling my crews off her until you clear them out.")


## the posted aliens edge west, towards the Forge, a little every frame: they have to be stopped
func _creep_posts(yb) -> void:
	var f = G.fleet
	var west: Vector3 = yb.B * Vector3(-1, 0, 0)
	for e in f.escorts:
		if e.post_on and e.alive and e.tgt == null:
			e.post += west * 1.2
	if f.enemy_alive and f.boom_t < 0 and f.enemy_t > 300:
		f.enemy_rest += west * 0.9


## the scene that ends mission 9: she is finished, the gate opens, she comes out, the Titans drop, PYRPHOROS charges,
## and the fleet burns
func _launch_cutscene() -> void:
	var yb = G.theatre.yard
	var P = G.prom
	var f = G.fleet
	var B: Basis = yb.B
	var W := func(v: Vector3) -> Vector3: return yb.world(v)
	G.fleet.dmg_mul = 0.0                         # (nothing more is hurt while it plays)
	yb.set_stage(9)
	P.present = true
	P.visible = true
	P.alive = true
	P.hull = 100.0
	P.shield = 100.0
	P.yaw = yb.YAW + PI / 2
	P.position = W.call(Vector3(yb.PROM_X, 0, 0))
	P.rotation = Vector3(0, P.yaw, 0)
	P.speed = 0.0
	P.lights_k = 0.0
	P.controlled = false
	P.reset_physics_interpolation()
	G.titans.reset()
	var out_x := 13600.0
	var east: Vector3 = B * Vector3(1, 0, 0)
	for e in f.escorts:                           # the aliens that are left fall back east of the gate: in front of her
		if e.alive:
			e.post = W.call(Vector3(26000, 0, 0)) + (e.pos - W.call(Vector3(26000, 0, 0))) * 0.0 + Vector3(0, randf_range(-800, 800), 0) + B * Vector3(0, 0, randf_range(-3000, 3000))
			e.post_on = true
			e.tgt = null
			e.pos = e.pos + east * maxf(0.0, (B.inverse() * (e.pos - yb.root.position)).x * -1.0 + 24000.0)
	if f.enemy_alive:
		f.enemy_rest = W.call(Vector3(30000, 400, 0))
	var shots := [
		{"t": 480, "line": ["oda", "She's finished. Admiral - she's yours."],
			"cam": func(k): return [W.call(Vector3(lerpf(2400, 3600, k), 1100 - 200 * k, lerpf(-900, -500, k))), W.call(Vector3(lerpf(6200, 7600, k), 100, 0))],
			"do": func(k, _fr): P.lights_k = clampf(k * 1.6, 0.0, 1.0)},
		{"t": 360, "line": ["ops", "Forge gate opening. All yard traffic, clear the east lane."],
			"cam": func(k): return [W.call(Vector3(13500, 500 + 300 * k, 2400)), W.call(Vector3(9600, 0, 0))],
			"do": func(k, _fr): yb.gate_open = clampf(k * 1.3, 0.0, 1.0)},
		{"t": 600, "line": ["prom", "Prometheus underway. All batteries, weapons free."],
			"cam": func(k): return [W.call(Vector3(17500, -900 + 300 * k, 4200)), P.position + B * Vector3(2600, 0, 0)],
			"do": func(k, _fr):
				var e: float = k * k * (3.0 - 2.0 * k)
				P.position = W.call(Vector3(lerpf(yb.PROM_X, out_x, e), 0, 0))
				P.thrust_vis = 1.0
				yb.gate_open = 1.0},
		{"t": 480, "line": ["navarro", "Clamps are hot. Titans away - all twelve of us."],
			"cam": func(k): return [P.lw(Vector3(160 + 40 * k, -180, -120 + 260 * k)), P.lw(Vector3(0, -60, 40))],
			"do": func(k, fr):
				if fr == 0:
					G.titans.drop_all()
				P.thrust_vis = 0.4},
		{"t": 300, "line": ["prom", "PYRPHOROS charging. Collars aligned."],
			"cam": func(k): return [P.lw(Vector3(-30, 150, -420 + 140 * k)), P.lw(Vector3(0, 40, 900))],
			"do": func(k, fr):
				if fr == 0:
					var aimp: Vector3 = f.enemy_pos() if f.enemy_alive else (f.target_pos(G.support.nearest_alien(P.position)) if G.support.nearest_alien(P.position) != -2 else P.position + P.forward() * 30000.0)
					P.yaw = atan2(aimp.x - P.position.x, aimp.z - P.position.z)
					P.rotation = Vector3(0, P.yaw, 0)
					P.start_cannon()},
		{"t": 540, "line": ["hale", "...Gods. Look at that."],
			"cam": func(k): return [P.lw(Vector3(-2600, 700, -1600 + 900 * k)), P.position + P.forward() * (14000.0 + 16000.0 * k)],
			"do": func(k, fr):
				if fr == 0:
					for L in G.combat.lances:
						if L["src"] == P:
							L["t"] = maxi(int(L["t"]), 420)
				if fr == 300:
					_burn_all()},
	]
	G.cut.play(shots, func():
		_burn_all()
		yb.gate_open = 1.0
		P.lights_k = 1.0
		G.fleet.dmg_mul = 1.0
		G.main.give_command(P)
		_obj(1, 1)
		_obj(2, 1)
		_obj(3, 1 if objectives[3]["state"] != 2 else 2)
		_end(true, "PROMETHEUS IS UNBOUND. She is yours - in the campaign and in Free Play."))


## whatever of the alien fleet is left goes up in the beam
func _burn_all() -> void:
	var f = G.fleet
	for i in f.escorts.size():
		var e = f.escorts[i]
		if e.alive and e.boom_t < 0:
			e.shield = 0.0
			f.escort_strike(i, e.pos, 0.0, 10000.0)
	if f.enemy_alive and f.boom_t < 0:
		f.destroy_enemy()


# ================================================================= missions 10-15: the Prometheus
## a relay (or the yard) at zone z is worn down by the alien warships within 150 km of it; returns its hull
func _zone_wear(z: int, rate: float) -> float:
	var f = G.fleet
	var si: int = G.stations.site_of_zone(z)
	var at: Vector3 = G.theatre.zone_pos(z)
	for e in f.escorts:
		if e.alive and e.boom_t < 0 and not e.leaving and e.pos.distance_to(at) < 30000.0:
			G.stations.wear(si, e.pos, rate * (2.0 if e.kind == 1 else 1.0))
	if f.enemy_alive and f.enemy_t >= 0 and f.boom_t < 0 and f.enemy_pos().distance_to(at) < 30000.0:
		G.stations.wear(si, f.enemy_pos(), rate * 3.0)
	return G.stations.sites[si].hull


## the common checks: the Prometheus lost ends it; the bonus objective (the last) set at the end
func _prom_lost(goal: int) -> bool:
	if _lost(G.prom) or (G.war == G.prom and G.prom.wrecked):
		_obj(goal, 2)
		_end(false, "ESV PROMETHEUS was destroyed")
		return true
	return false


func _bonus(ok: bool) -> void:
	var b := objectives.size() - 1
	if objectives[b]["state"] == 0:
		_obj(b, 1 if ok else 2)


func _titans_lost() -> int:
	var n := 0
	for tt in G.titans.titans:
		if not tt.alive:
			n += 1
	return n


func _carrier_text() -> String:
	var f = G.fleet
	if f.enemy_alive and f.enemy_t >= 0 and f.boom_t < 0:
		return "     CARRIER  SHIELD %d%%   HULL %d%%" % [roundi(f.enemy_shield), roundi(f.enemy_hull)]
	return ""


func _alarm(a: String, b: String) -> void:
	show_banner(a, b)
	G.sfx.play_at("alarm", G.cam.global_position, -6.0, 1.2)


# ---------------------------------------------------------------- 10: TRIAL BY FIRE
func _step_trial() -> void:
	var f = G.fleet
	var th = G.theatre
	var P = G.prom
	if _prom_lost(3):
		return
	if G.war == P:
		_obj(0, 1)
	if G.titans.any_out():
		_obj(1, 1)
	var rp: Vector3 = th.zone_pos(8)
	if phase >= 1:
		var hp := _zone_wear(8, 0.0035)
		if hp < 50.0:
			_obj(4, 2)
		timer_text = "HOSTILES  %d     LANTERN  %s" % [f.hostiles_left(), G.stations.status(G.stations.site_of_zone(8))] + _carrier_text()
	match phase:
		0:
			if G.war == P and phase_t >= 240:
				if cp_start >= 1:
					phase = 2
					phase_t = 300
					return
				G.dialog.say("navarro", "Navarro, DD Kronos. Clamps are hot, Captain. Say the word and the Titans go - all twelve of us.")
				f.enemy_start = rp + Vector3(24000, 600, -15000)
				f.enemy_rest = rp + Vector3(6500, 300, -4200)
				f.start_fleet([0, 0, 0, 0, 0, 1, 1, 1], false)
				_post(rp)
				_alarm("CONTACT", "an alien force is massing on Lantern Relay")
				phase = 1
				phase_t = 0
		1:
			if f.fleet_t > f.last_jump and f.hostiles_left() == 0 and phase_t > 200:
				_checkpoint(1, "the first force is broken")
				G.dialog.say("ops", "Lantern reports new ruptures. A carrier group, coming through from the Breach.")
				phase = 2
				phase_t = 0
		2:
			if phase_t >= 420:
				f.add_group([0, 0, 0, 1, 1, 1], rp + Vector3(28000, 800, -9000), rp + Vector3(8000, 300, -2600), 0)
				f.bring_carrier(rp + Vector3(32000, 1000, -12000), rp + Vector3(11000, 500, -3600))
				_post(rp, f.escorts.size() - 6)
				_alarm("CARRIER GROUP", "through from the Breach")
				G.dialog.say("hale", "Hale here. There's the carrier. Admiral - show them what she can do.")
				phase = 3
				phase_t = 0
		3:
			if wave == 0 and (phase_t >= 1500 or (f.enemy_alive and f.enemy_hull < 60.0)):     # a flanking group, from the south
				wave = 1
				f.add_group([0, 0, 1, 1], rp + Vector3(6000, -900, 26000), rp + Vector3(2000, -300, 7000), 0)
				_alarm("FLANK", "a third group out of the south")
			if f.boom_t >= 150 and f.hostiles_left() == 0 and wave == 1:
				_obj(2, 1)
				_bonus(true)
				_end(true, "The force at Lantern is broken. The Prometheus has passed her trial by fire.")


# ---------------------------------------------------------------- 11: BLIND SPOTS
func _step_blind() -> void:
	var f = G.fleet
	var th = G.theatre
	var st = G.stations
	var P = G.prom
	if _prom_lost(3):
		return
	if allies_lost > 2:
		_obj(4, 2)
	var ep: Vector3 = th.zone_pos(9)
	var vp: Vector3 = th.zone_pos(7)
	var echo: float = _zone_wear(9, 0.003)
	var vigil: float = _zone_wear(7, 0.004)
	if echo <= 0.0 or vigil <= 0.0:
		_obj(0 if echo <= 0.0 else 1, 2)
		_end(false, ("Echo" if echo <= 0.0 else "Vigil") + " Relay was destroyed: the fleet is blind")
		return
	if phase >= 1:
		timer_text = "HOSTILES  %d     ECHO  %s     VIGIL  %s" % [f.hostiles_left(), st.status(st.site_of_zone(9)), st.status(st.site_of_zone(7))]
	match phase:
		0:
			if G.war == P and phase_t >= 240:
				if cp_start >= 2:
					_obj(0, 1)
					_obj(1, 1)
					phase = 4
					phase_t = 0
					return
				if cp_start == 1:
					_obj(0, 1)
					phase = 2
					phase_t = 500
					return
				f.enemy_start = ep + Vector3(-9000, 400, -12000)
				f.enemy_rest = ep + Vector3(-2600, 200, -3400)
				f.start_fleet([0, 0, 0, 1], false)
				_post(ep)
				th.dest = 9
				goal_zone = 9
				_alarm("ECHO RELAY HAS GONE DARK", "TAB for the map, 0 picks Echo, J jumps")
				G.dialog.say("ops", "We've lost Echo's feed. Something is sitting on the shipyard's back door.")
				phase = 1
				phase_t = 0
		1:
			if f.fleet_t > f.last_jump and f.hostiles_left() == 0 and phase_t > 200:
				_obj(0, 1)
				_checkpoint(1, "Echo is ours again")
				G.dialog.say("ops", "Echo is ours again. Our destroyers will patch her up.")
				phase = 2
				phase_t = 0
		2:
			if phase_t >= 700:
				f.enemy_start = vp + Vector3(-14000, 500, 9000)
				f.enemy_rest = vp + Vector3(-3600, 200, 2800)
				f.start_fleet([0, 0, 0, 1, 1], false)
				_post(vp)
				th.dest = 7
				goal_zone = 7
				wave = 0
				_alarm("VIGIL RELAY UNDER ATTACK", "TAB, 8 picks Vigil, J jumps")
				G.dialog.say("hale", "Vigil is calling. They are taking our eyes out one by one, Admiral.")
				phase = 3
				phase_t = 0
		3:
			if wave == 0 and (phase_t >= 1800 or (f.fleet_t > f.last_jump and f.hostiles_left() == 0)):
				wave = 1                              # two of them slip back to Echo
				f.add_group([0, 0], ep + Vector3(-11000, 300, -7000), ep + Vector3(-2400, 100, -2600), 0)
				_post(ep, f.escorts.size() - 2)
				_alarm("ECHO AGAIN", "two destroyers have slipped back to Echo")
				G.dialog.say("ops", "Two contacts at Echo again! They went round us.")
			var near: float = G.war.position.distance_to(ep)
			goal_zone = 9 if (wave == 1 and _group_left(f.escorts.size() - 2, f.escorts.size()) > 0 and (_group_left(0, f.escorts.size() - 2) == 0 or near < 60000.0)) else 7
			if wave == 1 and f.fleet_t > f.last_jump and f.hostiles_left() == 0:
				_obj(1, 1)
				_checkpoint(2, "both relays are ours")
				show_banner("REPAIRS", "stay with the relays until they are whole")
				phase = 4
				phase_t = 0
		4:
			goal_zone = 9 if echo < 99.9 and (echo <= vigil or vigil >= 99.9) else (7 if vigil < 99.9 else -1)
			if echo >= 99.9 and vigil >= 99.9:
				_obj(2, 1)
				_bonus(allies_lost <= 2)
				_end(true, "Echo and Vigil are back. The fleet can see again.")


# ---------------------------------------------------------------- 12: IRONFALL GAMBIT
func _step_gambit() -> void:
	var f = G.fleet
	var th = G.theatre
	var P = G.prom
	if _prom_lost(4):
		return
	if _titans_lost() > 2:
		_obj(5, 2)
	var ip: Vector3 = th.zone_pos(3)
	match phase:
		0:
			if G.war == P and phase_t >= 200:
				if cp_start >= 1:
					_obj(0, 1)
					_obj(1, 1)
					_obj(2, 1)
					phase = 3
					phase_t = 600
					return
				G.dialog.say("hale", "Kill the drives and let the rocks hide us. Nobody fires until they are inside the field.")
				f.enemy_start = ip + Vector3(42000, 500, 11000)
				f.enemy_rest = ip + Vector3(6000, 100, 1400)
				phase = 1
				phase_t = 0
		1:
			timer_text = "BATTLE GROUP ALPHA IN  %s" % time_text(maxi(0, 1500 - phase_t))
			if phase_t >= 1500 or G.titans.any_out():
				f.start_fleet([0, 0, 0, 0, 1, 1, 1], false)
				_obj(0, 1)
				G.dialog.say("ops", "Ruptures! Battle group Alpha, dropping in on course - right into the field.")
				_alarm("BATTLE GROUP ALPHA", "let them come in among the rocks")
				phase = 2
				phase_t = 0
		2:
			var near: int = G.support.nearest_alien(P.position)
			var d: float = P.position.distance_to(f.target_pos(near)) if near != -2 else 1e9
			if G.titans.any_out() and objectives[1]["state"] == 0 and f.fleet_t > f.last_jump:
				_obj(1, 1)
				if d < 30000.0:
					G.dialog.say("navarro", "Titans away! Right down their throats.")
			timer_text = "ALPHA  %d" % _group_left(0, 7)
			if (_group_left(0, 7) <= 2 and phase_t > 600) or phase_t > 4800:
				phase = 3
				phase_t = 0
		3:
			if phase_t == 1 or (cp_start >= 1 and phase_t == 601):
				var back: Vector3 = (ip - P.position).normalized()
				var side := Vector3(-back.z, 0, back.x)
				f.add_group([0, 0, 0, 1, 1], P.position - side * 32000.0 + Vector3(0, -600, 0), P.position - side * 9000.0, 0)
				wave = 1
				_alarm("RELIEF GROUP", "on the flank, out of the dark side of the field")
				G.dialog.say("hale", "There's their help. Turn and face them - Navarro, swing your Titans round.")
			if wave == 1:
				var n0 := 7 if cp_start == 0 else 0
				if _group_left(0, n0) == 0 and n0 > 0:
					_obj(2, 1)
					_checkpoint(1, "battle group Alpha is gone")
				timer_text = "ALPHA  %d     RELIEF GROUP  %d" % [_group_left(0, n0), _group_left(n0, f.escorts.size())]
				if f.fleet_t > f.last_jump and f.hostiles_left() == 0:
					_obj(2, 1)
					_obj(3, 1)
					_bonus(_titans_lost() <= 2)
					_end(true, "Both battle groups are scrap among the rocks of Ironfall.")


# ---------------------------------------------------------------- 13: THROUGH THE BREACH
## where the boarding team goes in: over the middle of her spine
func board_point() -> Vector3:
	return G.fleet.carrier_point(Vector3(0, 150, 60))


func _step_breach() -> void:
	var f = G.fleet
	var th = G.theatre
	var P = G.prom
	if _prom_lost(3):
		return
	if P.hull < 50.0:
		_obj(4, 2)
	var zp: Vector3 = th.zone_pos(4)
	match phase:
		0:
			if G.war == P and phase_t >= 200:
				f.carrier_floor = 30.0
				f.enemy_start = zp + Vector3(6000, 600, -2000)
				f.enemy_rest = zp + Vector3(-13000, 300, 4500)
				f.start_fleet([0, 0, 0, 1, 1], true)
				if cp_start >= 1:
					f.enemy_shield = 0.0
					f.enemy_hull = 45.0
				_alarm("THE BREACH", "the carrier's escort first - her hull will not go below 30%")
				G.dialog.say("hale", "Cripple her, Admiral. I need her alive long enough to get a team aboard.")
				phase = 1
				phase_t = 0
		1:
			timer_text = "HOSTILES  %d" % f.hostiles_left() + _carrier_text()
			if f.enemy_alive and f.enemy_t > 200 and f.enemy_hull <= 30.5:
				_obj(0, 1)
				_checkpoint(1, "the carrier is crippled")
				f.beam_cool = 1000000                    # dead in space: no more beam, no more bolts
				f.bolt_timer = 1000000
				f.enemy_rest = f.enemy_pos()
				G.dialog.say("hale", "She's dead in the water. Wren - your boarding team is in the Dawnbreaker's tubes. Go!")
				show_banner("BOARDING RUN", "an Anvil from the Dawnbreaker: put the team down on her spine")
				G.pilot.begin(1)
				phase = 2
				phase_t = 0
		2:
			f.bolt_timer = 1000000
			if G.pilot.active and G.pilot.craft != null and G.pilot.craft.state == "fly":
				var d: float = G.pilot.craft.p.distance_to(board_point())
				if d < 1800.0:
					board_k = minf(1.0, board_k + 1.0 / BOARD_FRAMES)
				else:
					board_k = maxf(0.0, board_k - 0.0004)
			if board_k >= 1.0:
				_obj(1, 1)
				_checkpoint(2, "the coordinates are ours")
				G.dialog.say("wren", "Coordinates are ours! Team's back aboard - she's going up, get clear!")
				_alarm("GET CLEAR", "her core is going critical: 50 km, now")
				phase = 3
				phase_t = 0
		3:
			f.bolt_timer = 1000000
			var cp: Vector3 = f.enemy_pos()
			var far := true
			if G.pilot.active and G.pilot.craft != null and G.pilot.craft.alive():
				far = G.pilot.craft.p.distance_to(cp) > 10000.0
			if phase_t == 660:
				f.carrier_floor = 0.0
				f.destroy_enemy()
				if not far and G.pilot.active and G.pilot.craft != null and G.pilot.craft.alive():
					G.wing._kill(G.pilot.craft)
					_obj(2, 2)
					_end(false, "The Anvil was caught in the blast")
					return
				_obj(2, 1)
			if phase_t >= 900:
				_bonus(P.hull >= 50.0)
				_end(true, "We have the way home - theirs. Next stop: Tartarus.")


# ---------------------------------------------------------------- 14: GATHERING OF TITANS
func _step_gathering() -> void:
	var f = G.fleet
	var th = G.theatre
	var yb = th.yard
	var P = G.prom
	if phase < 9 and _prom_lost(3):
		return
	if phase < 9:
		_site_wear(1, th.zone_pos(0), 0.0045)
		if site_hp[1] <= 0.0:
			_obj(1, 2)
			_end(false, "Othrys Shipyard was destroyed")
			return
		var inner_up: bool = G.stations.sites[0].inner > 0.0
		if not inner_up:
			_obj(4, 2)
	var yc: Vector3 = yb.world(yb.SHIELD_C)
	var close := false
	for e in f.escorts:
		if e.alive and e.t >= 0 and e.boom_t < 0 and not e.leaving and e.pos.distance_to(yc) < 22000.0:
			close = true
	line_broken = close
	if phase >= 1 and phase < 9:
		if not close and prom_bar < 100.0:
			prom_bar = minf(100.0, prom_bar + 100.0 / ASSEMBLE_FRAMES)
		timer_text = "HOSTILES  %d     OTHRYS  %s" % [f.hostiles_left(), G.stations.status(0)] + _carrier_text()
	match phase:
		0:
			if G.war == P and phase_t >= 200:
				G.dialog.say("hale", "Every ship we have left, Admiral. Keep them off the yard until the last one is in line.")
				phase = 1
				phase_t = 0
		1:
			if wave == 0 and prom_bar >= 3.0:
				wave = 1
				f.enemy_start = th.yard_point(Vector3(-16000, 600, 17000))
				f.enemy_rest = th.yard_point(Vector3(-5000, 400, 7200))
				f.start_fleet([0, 0, 0, 0], false)
				_post(th.zone_pos(0))
				_post_yard()
				_alarm("FIRST STRIKE", "destroyers from the north-west, at the shield")
			if wave == 1 and prom_bar >= 40.0:
				wave = 2
				f.add_group([1, 1, 0, 0, 0], th.yard_point(Vector3(26000, -600, -12000)), th.yard_point(Vector3(9800, 0, -5200)), 0)
				_post(th.yard_point(Vector3(9000, 0, -4300)), f.escorts.size() - 5)
				_checkpoint(1, "the second strike")
				_alarm("SECOND STRIKE", "battleships for the south pillars")
				G.dialog.say("oda", "They're going for my pillars again. Not today.")
			if wave == 2 and prom_bar >= 70.0:
				wave = 3
				f.add_group([1, 0, 0, 0], th.yard_point(Vector3(36000, 800, 3000)), th.yard_point(Vector3(15000, 300, 1200)), 0)
				f.bring_carrier(th.yard_point(Vector3(38000, 1200, 0)), th.yard_point(Vector3(17000, 500, 0)))
				_post(th.yard_point(Vector3(13000, 0, 0)), f.escorts.size() - 4)
				_checkpoint(2, "the carrier group")
				_alarm("THE LAST STRIKE", "a carrier group at the Forge's gate")
			if prom_bar >= 100.0 and (f.fleet_t > f.last_jump or G.no_enemies) and f.hostiles_left() == 0 and phase_t > 300:
				_obj(0, 1)
				_obj(1, 1)
				jump_ready = true
				line_broken = false
				show_banner("THE FLEET IS READY", "J takes every ship to Tartarus")
				G.dialog.say("hale", "All ships report ready. Admiral - take us to Tartarus.")
				phase = 2
				phase_t = 0
		2:
			timer_text = "THE FLEET IS READY  -  J TO JUMP"
		9:
			pass


## J at the end of GATHERING OF TITANS: the whole fleet goes through
func go_tartarus() -> void:
	if not jump_ready or phase == 9:
		return
	jump_ready = false
	phase = 9
	phase_t = 0
	prom_bar = -1.0
	timer_text = ""
	var P = G.prom
	var fwd: Vector3 = P.forward()
	var side := Vector3(fwd.z, 0, -fwd.x)
	var ships: Array = []
	for sh in G.ships:
		if sh.present and sh.alive and not sh.wrecked:
			ships.append(sh)
	var shots := [
		{"t": 420, "line": ["prom", "All ships, Prometheus. Jump drives synchronised. On my mark."],
			"cam": func(k): return [P.position + side * (26000.0 - 4000.0 * k) + fwd * 12000.0 + Vector3(0, 3200, 0), P.position + fwd * 3000.0],
			"do": func(k, _fr): P.thrust_vis = 0.4},
		{"t": 360, "line": ["hale", "Mark."],
			"cam": func(k): return [P.position - fwd * 22000.0 + side * 9000.0 + Vector3(0, 2500, 0), P.position + fwd * (6000.0 + 30000.0 * k)],
			"do": func(k, fr):
				if fr % 6 == 0 and fr < 200:
					for a in G.support.allies:
						if a.present and a.alive and randf() < 0.25:
							G.theatre.flashes.append([a.position, 0, 1.0])
				if fr == 200:
					for sh in ships:
						G.theatre.flashes.append([sh.position, 0, sh.ks])
					G.main.flash = 0.8
					G.sfx.play_at("jump", P.position, 10.0, 0.5)
				if fr > 200:
					for sh in ships:
						sh.stretch = 1.0 + (fr - 200) * 0.2
						sh.position += sh.forward() * (fr - 200) * 6.0},
	]
	G.cut.play(shots, func():
		_obj(2, 1)
		_obj(3, 1)
		_bonus(true)
		if G.no_enemies:                          # a demonstration: straight on to Tartarus
			G.main.call_deferred("start_mission", 14, 0)
			return
		_end(true, "The fleet has gone through. Next: TARTARUS."))


# ---------------------------------------------------------------- 15: TITANOMACHY
func _step_titanomachy() -> void:
	var f = G.fleet
	var ta = G.tartarus
	var P = G.prom
	if phase < 9 and _prom_lost(4):
		return
	if _titans_lost() > 3:
		_obj(5, 2)
	match phase:
		0:
			if t == 2:
				ta.active = false
				_opening()
			if not G.cut.active and G.war == P and t > 60:
				ta.active = true
				if cp_start == 0:
					f.enemy_start = ta.w(Vector3(30000, 800, 6000))
					f.enemy_rest = ta.w(Vector3(11000, 300, 2000))
					f.start_fleet([0, 0, 0, 0, 0, 1, 1, 1], true)
					n_home = 8
					_alarm("THE HOME FLEET", "everything they have left, between us and the Throne")
				else:
					_obj(0, 1)
					if cp_start >= 2:
						_obj(1, 1)
					f.enemy_start = ta.w(Vector3(36000, 800, -9000))
					f.enemy_rest = ta.w(Vector3(14000, 300, -2000))
					f.start_fleet([0, 0, 1, 1], false)
					n_home = 4
					show_banner("TITANOMACHY", "FROM CHECKPOINT %d" % cp_start)
				phase = 1
				phase_t = 0
		1:
			var home_left := _group_left(0, n_home)
			if objectives[0]["state"] == 0 and home_left == 0 and f.fleet_t > maxi(f.last_jump, 700) and (not f.with_carrier or f.boom_t >= 100 or not f.enemy_alive):
				_obj(0, 1)
				_checkpoint(1, "the home fleet is broken")
				G.dialog.say("hale", "Their fleet is broken! Now the Bastions - crack the crystals, then the spires.")
			if wave == 0 and phase_t >= 3600 and cp_start == 0:
				wave = 1
				f.add_group([0, 0, 1, 1], ta.w(Vector3(42000, 900, 9000)), ta.w(Vector3(20000, 400, 2500)), 0)
				_alarm("THE THRONE GUARD", "more of the home fleet, out of the Throne's shadow")
			if objectives[1]["state"] == 0 and ta.bastions_left() == 0:
				_obj(1, 1)
				_checkpoint(2, "the Bastions are silent")
				G.dialog.say("choir", "You break stone. Stone is nothing. We are the Choir.")
				G.dialog.say("prom", "The Throne's shield spires are open to us. Take them down.")
			if objectives[2]["state"] == 0 and ta.yards_left() == 0:
				_obj(2, 1)
				G.dialog.say("ops", "Both Hive Yards are down. No more ships out of them.")
			if not _said_eye and ta.parts.any(func(q): return q.kind == "eye" and ta.vulnerable(q)):
				_said_eye = true
				_alarm("THE EYE IS OPEN", "only PYRPHOROS can kill it")
				G.dialog.say("choir", "You would put out the sun itself to see us gone.")
				G.dialog.say("prom", "The eye is open. PYRPHOROS - it's the only thing that can touch it.")
			var throne := "SHIELDED"
			var spires := 0
			var horns := 0
			for q in ta.parts:
				if q.alive and q.kind == "spire":
					spires += 1
				if q.alive and q.kind == "horn":
					horns += 1
			if ta.bastions_left() == 0:
				throne = "SPIRES %d  HORNS %d" % [spires, horns]
			if _said_eye:
				throne = "THE EYE IS OPEN"
			timer_text = "HOSTILES  %d     BASTIONS  %d     HIVE YARDS  %d     THRONE  %s" % [f.hostiles_left(), ta.bastions_left(), ta.yards_left(), throne] + _carrier_text()
			if not ta.eye_alive():
				_obj(0, 1)
				_obj(1, 1)
				_obj(3, 1)
				phase = 9
				phase_t = 0
				timer_text = ""
				_finale()
		9:
			pass


## the fleet drops out over Tartarus: the arrival, the Bastions, the Throne, the Prometheus
func _opening() -> void:
	var ta = G.tartarus
	var P = G.prom
	var sup = G.support
	var W := func(v: Vector3) -> Vector3: return ta.w(v)
	var shots := [
		{"t": 560, "line": ["hale", "All ships, this is Hale. Drop out on my mark... Mark."],
			"cam": func(k): return [W.call(Vector3(-2000 + 2000 * k, 2600, -16000)), sup.flag_rest + Vector3(0, -6500, 0) + (sup.prom_rest - sup.flag_rest) * k * 0.5]},
		{"t": 380, "line": ["ops", "Three Bastions on the inner orbit. Their lances reach three hundred kilometres - we are already inside."],
			"cam": func(k): return [W.call(Vector3(6000 + 3000 * k, 2400, -7000)), W.call(Vector3(20000, -3800, -6000 + 6000 * k))]},
		{"t": 440, "line": ["choir", "You came. We knew you would. You built a fire, little ones. We have eaten suns."],
			"cam": func(k): return [W.call(Vector3(23000 + 5000 * k, 7000 - 2000 * k, 10000)), W.call(Vector3(44000, -2600 + 1200 * k, 0))]},
		{"t": 420, "line": ["navarro", "Titans standing by on the clamps. Say the word, Admiral."],
			"cam": func(k): return [P.lw(Vector3(-340 + 80 * k, 90, -520 + 160 * k)), P.lw(Vector3(0, 0, 400))]},
	]
	G.cut.play(shots, func():
		G.main.give_command(P)
		G.dialog.say("prom", "Prometheus actual. All ships, weapons free. Take the Throne."))


## the eye is gone: the Throne comes down and the war is over
func _finale() -> void:
	var ta = G.tartarus
	var P = G.prom
	var f = G.fleet
	f.dmg_mul = 0.0
	var throne = null
	for q in ta.parts:
		if q.kind == "throne":
			throne = q
	var c: Vector3 = throne.pos
	var shots := [
		{"t": 360, "line": ["choir", "The Choir... is..."],
			"cam": func(k): return [c + Vector3(-14000 + 3000 * k, 1500, 6000), c + Vector3(0, -800, 0)],
			"do": func(k, fr):
				if fr % 8 == 0:
					G.fx.blast(c + Vector3(randf_range(-1200, 1200), randf_range(-3000, 3600), randf_range(-1200, 1200)), randf_range(700, 1800), 80, Color8(255, 225, 180))
				if fr % 20 == 0:
					G.fx.blast(c + Vector3(0, randf_range(-2000, 3000), 0), 2400, 90, Color8(110, 255, 190))},
		{"t": 420, "line": ["hale", "All ships, this is Hale. The Throne is down. Tartarus has fallen."],
			"cam": func(k): return [c + Vector3(-26000, 4000 - 1500 * k, -9000), c + Vector3(0, -2000 * k, 0)],
			"do": func(k, fr):
				if throne.node != null:
					throne.node.position.y = ta.w(Vector3(44000, -3400, 0)).y - 3000.0 * k * k
					throne.node.rotation.z = 0.12 * k * k
				if fr % 10 == 0:
					G.fx.blast(c + Vector3(randf_range(-2500, 2500), randf_range(-3000, 1000), randf_range(-2500, 2500)), randf_range(1200, 2600), 100, Color8(255, 210, 150))
				if fr == 0:
					_burn_all()},
		{"t": 420, "line": ["prom", "Prometheus actual. It's over. Let's bring them home."],
			"cam": func(k): return [P.lw(Vector3(-900 + 300 * k, 260, 700 + 200 * k)), P.lw(Vector3(0, 0, -200))]},
	]
	G.cut.play(shots, func():
		f.dmg_mul = 0.0
		_obj(2, 1)
		_obj(4, 1)
		_bonus(_titans_lost() <= 3)
		_end(true, "TARTARUS HAS FALLEN. The war is over - and humanity is still here."))


# ---------------------------------------------------------------- a skirmish
func _step_skirmish() -> void:
	var f = G.fleet
	var war = G.war
	var e: Array = SK_ENEMY[sk["enemy"]]
	var lead = [G.meridian, G.flag, G.prom][sk["ship"]]
	if _lost(lead):
		_obj(1, 2)
		_end(false, lead.ship_name + " was destroyed")
		return
	if ship_lost_count() > 0:
		_obj(2, 2)
	match phase:
		0:
			var ready: bool = war == lead if sk["ship"] >= 1 else true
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
		"breach":
			if phase == 2:
				var d: float = G.pilot.craft.p.distance_to(board_point()) if G.pilot.craft != null else 0.0
				return "BOARDING RUN  -  HER SPINE %.1f KM   /   TEAM ABOARD %d%%" % [d * 0.005, roundi(board_k * 100.0)]
			if phase == 3:
				return "GET CLEAR  -  %d S   /   %.0f KM FROM HER" % [maxi(0, (660 - phase_t) / 60), G.pilot.craft.p.distance_to(G.fleet.enemy_pos()) * 0.005 if G.pilot.craft != null else 0.0]
		"storm":
			return "SHARD STORM  -  %d SHARDS  /  YOUR KILLS %d OF %d" % [G.wing.shards_alive(), G.wing.player_kills, STORM_KILLS]
		"hammer":
			if phase == 2:
				return "RELAY SAVED  -  R TO FLY HOME AND LAND"
			var c = G.pilot.craft
			var d: float = c.p.distance_to(G.theatre.zone_pos(1)) * 0.005 if c != null else 0.0
			return "TALON RELAY  %s  -  %d KM  -  %d DESTROYERS" % [G.stations.status(G.stations.site_of_zone(1)), roundi(d), G.fleet.hostiles_left()]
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
