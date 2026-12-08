extends Node
## G - shared references. Every part of the game reaches the others through G: G.war, G.fleet, G.fx ...
## (This script is an "autoload": Godot creates it before the main scene, see project.godot.)

var main        # main.gd: game state, keys, typed commands
var space       # space.gd: sky, sun, planets
var war         # warship.gd: the ship the player commands (the Meridian, later the flagship)
var meridian    # warship.gd: ESV MERIDIAN, 5 km
var flag        # warship.gd: ESV DAWNBREAKER, the 15 km flagship of the support fleet
var prom        # warship.gd: ESV PROMETHEUS, the 35 km battle carrier (built in the Forge; yours from mission 9)
var titans      # titans.gd: the Titan destroyers (their meshes, their flight and fight)
var dialog      # dialog.gd: the text boxes (who is talking to you), and the cutscenes' letterbox
var cut         # cutscene.gd: short scripted scenes
var tartarus    # tartarus.gd: the aliens' world and its defences (the last mission)
var ships: Array = []   # both of them
var dd_proto    # warship.gd: a hidden Lance class destroyer, the model the support fleet's destroyers are copied from
var support     # support.gd: the support fleet (its arrival and its four escorts)
var combat      # combat.gd: missiles, shells, plasma, hits
var wing        # wing.gd: every fighter (Kestrels, Anvils, the aliens' Shards)
var pilot       # pilot.gd: the fighter the player flies
var fleet       # fleet.gd: the alien carrier and its escorts
var fx          # fx.gd: glows, explosions, debris, lights
var cam         # camera_rig.gd
var hud         # hud.gd
var sfx         # sfx.gd: sound effects
var mission     # mission.gd: the campaign's missions (objectives, waves, the training steps)
var menu        # menu.gd: the title screen, pause menu and result screen
var profile     # profile.gd: saved progress and settings
var updater     # updater.gd: finds and installs new versions in place
var admin := false   # an admin build (admin.gd): every mission open, the F10 test panel, its own save file
var admin_panel     # admin.gd
var no_enemies := false   # the admin's ENEMIES switch is off: no alien ships, for showing the game (admin.gd)
var theatre     # theatre.gd: the map, its five places and the jump drive
var mapview     # map_view.gd: the tactical map (TAB) and the place markers
var stations    # stations.gd: the shipyard's and the relays' shields, guns and services
@onready var patch = get_node("/root/Patch")   # patch_loader.gd: the update in use, the running version
var tick := 0   # game frames since the start (60 per second)


## a repeatable "random" number 0..1 made from a number (the same every run, like hf() in the Processing version)
static func hf(i: float) -> float:
	var s := sin(i * 12.9898) * 43758.5453
	return s - floor(s)


## random point on a sphere of radius 1
static func rand_dir() -> Vector3:
	var z := randf_range(-1.0, 1.0)
	var a := randf() * TAU
	var r := sqrt(1.0 - z * z)
	return Vector3(r * cos(a), r * sin(a), z)
