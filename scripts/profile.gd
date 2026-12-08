extends RefCounted
## profile.gd - what the game remembers between runs: how far the campaign has got, which missions are won (and their
## bonus objectives), the best times, and the player's settings. Saved in one small text file in the user folder
## (on Windows: %APPDATA%/Godot/app_userdata/High Orbit/high_orbit.cfg).

const PATH := "user://high_orbit.cfg"
const ADMIN_PATH := "user://high_orbit_admin.cfg"     # an admin build keeps its own save
const LEVELS := 15
const OLD_TO_NEW := [0, 1, 2, 3, 7]     # a v1.0 save had five missions: LAST LIGHT is now the eighth

var unlocked := 1                       # how many missions can be played (the first is always open)
var done: Array = []                    # mission won?
var bonus: Array = []                   # its bonus objective done?
var best: Array = []                    # best time in frames (0 = none)
# settings
var quality := 2                        # 0 FAST, 1 HIGH, 2 CINEMATIC
var hud_mul := 1.0
var volume := 0.8                       # 0..1
var fullscreen := false
var shake := true                       # the camera shakes when the ship is hit
var check_updates := true               # ask GitHub for a newer version on the title screen
var pilot_view := 1                     # the fighter camera: 1 cockpit, 2 third person (C changes it)


func _init() -> void:
	for i in LEVELS:
		done.append(false)
		bonus.append(false)
		best.append(0)


func load_file() -> void:
	var cf := ConfigFile.new()
	if cf.load(ADMIN_PATH if G.admin else PATH) != OK:
		return
	pilot_view = clampi(int(cf.get_value("settings", "pilot_view", 1)), 1, 2)
	var saved := int(cf.get_value("campaign", "levels", 5))
	unlocked = clampi(int(cf.get_value("campaign", "unlocked", 1)), 1, LEVELS)
	for i in mini(saved, LEVELS):
		var j: int = OLD_TO_NEW[i] if saved == 5 else i
		done[j] = bool(cf.get_value("campaign", "done_%d" % i, false))
		bonus[j] = bool(cf.get_value("campaign", "bonus_%d" % i, false))
		best[j] = int(cf.get_value("campaign", "best_%d" % i, 0))
	if saved == 5:
		unlocked = mini(unlocked, 5)            # the new missions open in turn after HUNTER-KILLER
	while unlocked < LEVELS and done[unlocked - 1]:  # a save from before the new missions: the next one opens
		unlocked += 1
	quality = clampi(int(cf.get_value("settings", "quality", 2)), 0, 2)
	hud_mul = clampf(float(cf.get_value("settings", "hud_mul", 1.0)), 0.6, 2.2)
	volume = clampf(float(cf.get_value("settings", "volume", 0.8)), 0.0, 1.0)
	fullscreen = bool(cf.get_value("settings", "fullscreen", false))
	shake = bool(cf.get_value("settings", "shake", true))
	check_updates = bool(cf.get_value("settings", "check_updates", true))


func save_file() -> void:
	var cf := ConfigFile.new()
	cf.set_value("settings", "pilot_view", pilot_view)
	cf.set_value("campaign", "levels", LEVELS)
	cf.set_value("campaign", "unlocked", unlocked)
	for i in LEVELS:
		cf.set_value("campaign", "done_%d" % i, done[i])
		cf.set_value("campaign", "bonus_%d" % i, bonus[i])
		cf.set_value("campaign", "best_%d" % i, best[i])
	cf.set_value("settings", "quality", quality)
	cf.set_value("settings", "hud_mul", hud_mul)
	cf.set_value("settings", "volume", volume)
	cf.set_value("settings", "fullscreen", fullscreen)
	cf.set_value("settings", "shake", shake)
	cf.set_value("settings", "check_updates", check_updates)
	cf.save(ADMIN_PATH if G.admin else PATH)


## a mission is won: open the next one and keep the best result
func won(i: int, got_bonus: bool, frames: int) -> void:
	done[i] = true
	bonus[i] = bonus[i] or got_bonus
	if best[i] == 0 or frames < best[i]:
		best[i] = frames
	unlocked = clampi(maxi(unlocked, i + 2), 1, LEVELS)
	save_file()


## the mission the campaign goes on with: the first one not won yet (or the last one)
func next_mission() -> int:
	for i in LEVELS:
		if not done[i]:
			return mini(i, unlocked - 1)
	return LEVELS - 1


## can mission i be played?
## the Prometheus is launched (PROMETHEUS UNBOUND won): she joins the fleet in free play and skirmishes
func prom_ready() -> bool:
	return G.admin or (done.size() > 8 and done[8])


func is_open(i: int) -> bool:
	return G.admin or i < unlocked or done[i]


func started() -> bool:
	return done.has(true)


## puts the settings into effect
func apply() -> void:
	AudioServer.set_bus_volume_db(0, linear_to_db(maxf(volume, 0.0001)))
	AudioServer.set_bus_mute(0, volume <= 0.001)
	var want := DisplayServer.WINDOW_MODE_FULLSCREEN if fullscreen else DisplayServer.WINDOW_MODE_MAXIMIZED
	if DisplayServer.get_name() != "headless" and DisplayServer.window_get_mode() != want:
		DisplayServer.window_set_mode(want)
	if G.hud != null:
		G.hud.hud_mul = hud_mul
	if G.main != null and G.main.quality != quality:
		G.main.quality = quality
		G.space.set_quality(quality)
