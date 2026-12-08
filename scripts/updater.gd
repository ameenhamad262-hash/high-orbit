extends Node
## updater.gd - looks for a newer High Orbit on GitHub and installs it in place (see patch_loader.gd).
##
## On the title screen it asks GitHub once for the latest release. If that release is newer and has the game-files
## pack (HighOrbit-update.pck), the menu offers UPDATE: the pack is downloaded into the game's own folder, checked
## against the size GitHub gives, and the game restarts into the new version. A newer release without the pack (one
## that needs a new installer) is shown with a link to its download page instead.

const API := "https://api.github.com/repos/ameenhamad262-hash/high-orbit/releases/latest"
var api := API          # (tests point this at a local server: -- update_api=http://...)
var auto := false       # (tests: download as soon as an update is found)
const ASSET := "HighOrbit-update.pck"

var state := "idle"     # idle, checking, none, available, manual, downloading, ready, failed
var latest := ""        # the newest version on GitHub
var page := ""          # its release page
var url := ""           # the pack's download address
var size := 0           # the pack's size in bytes
var error := ""
var _http: HTTPRequest
var _file := ""


func _ready() -> void:
	_http = HTTPRequest.new()
	_http.timeout = 30.0
	_http.max_redirects = 8
	add_child(_http)
	_http.request_completed.connect(_done)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("update_api="):
			api = a.substr(11)
		if a == "update_auto":
			auto = true


## ask GitHub (once per run, if the player allows it)
func check() -> void:
	if state != "idle" or not G.profile.check_updates or G.admin:
		return
	state = "checking"
	var e := _http.request(api, ["Accept: application/vnd.github+json", "User-Agent: HighOrbit/" + G.patch.version()])
	if e != OK:
		_fail("no connection")


func download() -> void:
	if state != "available":
		return
	state = "downloading"
	_file = "HighOrbit-update-%s.pck" % latest
	DirAccess.make_dir_recursive_absolute(G.patch.DIR)
	_http.download_file = G.patch.DIR + _file + ".part"
	var e := _http.request(url, ["User-Agent: HighOrbit/" + G.patch.version()])
	if e != OK:
		_fail("download could not start")


## 0..1 while downloading
func progress() -> float:
	if state != "downloading" or size <= 0:
		return 0.0
	return clampf(float(_http.get_downloaded_bytes()) / size, 0.0, 1.0)


func restart() -> void:
	G.profile.save_file()
	OS.set_restart_on_exit(true, OS.get_cmdline_args())
	get_tree().quit()


func open_page() -> void:
	OS.shell_open(page if page != "" else "https://github.com/ameenhamad262-hash/high-orbit/releases")


func _done(result: int, code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	if state == "checking":
		if result != HTTPRequest.RESULT_SUCCESS or code != 200:
			_fail("no answer from GitHub")
			return
		var j = JSON.parse_string(body.get_string_from_utf8())
		if typeof(j) != TYPE_DICTIONARY:
			_fail("unreadable answer")
			return
		latest = str(j.get("tag_name", "")).trim_prefix("v")
		page = str(j.get("html_url", ""))
		if not G.patch.newer(latest, G.patch.version()):
			state = "none"
			return
		state = "manual"
		for a in j.get("assets", []):
			if str(a.get("name", "")) == ASSET:
				url = str(a.get("browser_download_url", ""))
				size = int(a.get("size", 0))
				state = "available"
		print("UPDATER found ", latest, " ", state)
		if auto and state == "available":
			download.call_deferred()
	elif state == "downloading":
		var part: String = G.patch.DIR + _file + ".part"
		if result != HTTPRequest.RESULT_SUCCESS or code != 200:
			DirAccess.remove_absolute(part)
			_fail("download failed")
			return
		var f := FileAccess.open(part, FileAccess.READ)
		var got := f.get_length() if f else 0
		if f:
			f.close()
		if got != size:
			DirAccess.remove_absolute(part)
			_fail("download incomplete")
			return
		DirAccess.rename_absolute(part, G.patch.DIR + _file)
		# keep only this pack, and tell the loader to use it from the next start
		for old in DirAccess.get_files_at(G.patch.DIR):
			if old.ends_with(".pck") and old != _file:
				DirAccess.remove_absolute(G.patch.DIR + old)
		G.patch._write(G.patch.INFO, JSON.stringify({"version": latest, "file": _file}))
		state = "ready"
		print("UPDATER ready ", _file)


func _fail(why: String) -> void:
	error = why
	state = "failed"
	print("UPDATER failed: ", why)
