extends Node
## patch_loader.gd - "Patch", the first thing the game runs (the first autoload in project.godot).
##
## Updates from 1.1 on are installed in place: the game downloads the new version's game files as one pack
## (updater.gd) and keeps it in its own folder (user://update/). Here, before anything else is loaded, that pack is
## mounted over the installed files, so the whole game starts from the new version. Nothing in the install folder
## is changed, and there is nothing to delete or reinstall.
##
## Safety: a file marks each start with an update. The title screen removes it (started_ok). If the marker is still
## there on the next start, the game did not reach the title screen with that update, so it is set aside and the game
## starts as installed. Installing a newer full version (the installer) makes an older downloaded update unused.

const DIR := "user://update/"
const INFO := "user://update/installed.json"
const BOOT := "user://update/booting"

var base := ""          # the installed version
var active := ""        # the version of the update in use ("" = none)
var skipped := ""       # an update set aside because the game did not start with it


func _init() -> void:
	base = str(ProjectSettings.get_setting("application/config/version", "0"))
	if bool(ProjectSettings.get_setting("high_orbit/admin", false)):
		return                                     # an admin build always runs exactly as it was built
	if not FileAccess.file_exists(INFO):
		return
	var info = JSON.parse_string(FileAccess.get_file_as_string(INFO))
	if typeof(info) != TYPE_DICTIONARY:
		return
	var ver := str(info.get("version", ""))
	var file: String = DIR + str(info.get("file", ""))
	if not newer(ver, base) or not FileAccess.file_exists(file):
		return
	if info.get("bad", false) or FileAccess.file_exists(BOOT):
		skipped = ver
		info["bad"] = true
		_write(INFO, JSON.stringify(info))
		DirAccess.remove_absolute(BOOT)
		return
	_write(BOOT, ver)
	if ProjectSettings.load_resource_pack(file, true):
		active = ver
		print("PATCH ", ver, " loaded")
	else:
		DirAccess.remove_absolute(BOOT)


## the version that is running
func version() -> String:
	return active if active != "" else base


## the title screen has been reached: the update works
func started_ok() -> void:
	if FileAccess.file_exists(BOOT):
		DirAccess.remove_absolute(BOOT)


## is version a newer than version b? ("1.10" > "1.9", "1.1.2" > "1.1")
static func newer(a: String, b: String) -> bool:
	var pa := a.strip_edges().trim_prefix("v").split(".")
	var pb := b.strip_edges().trim_prefix("v").split(".")
	for i in maxi(pa.size(), pb.size()):
		var x := int(pa[i]) if i < pa.size() else 0
		var y := int(pb[i]) if i < pb.size() else 0
		if x != y:
			return x > y
	return false


static func _write(path: String, s: String) -> void:
	DirAccess.make_dir_recursive_absolute(DIR)
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f:
		f.store_string(s)
		f.close()
