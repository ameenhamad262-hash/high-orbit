extends Node
## cutscene.gd - short scripted scenes (G.cut): letterbox bars (dialog.gd draws them), the display hidden, the camera
## on a path, lines from the cast. ESC skips to the end. The battle keeps running underneath unless a shot says
## otherwise, so a scene can show things happening.
##
## play(shots, on_end): every shot is a Dictionary:
##   "t"     how many frames it lasts
##   "cam"   Callable(k: float 0..1) -> [eye, look] (world space), called every frame of the shot
##   "do"    Callable(k: float, frame: int) (optional): whatever happens during the shot
##   "line"  [who, text] (optional): said as the shot starts

var active := false
var shots: Array = []
var i := 0
var f := 0
var on_end: Callable
var _had_hud := true
var _had_director := false


func play(list: Array, done: Callable = Callable()) -> void:
	if list.is_empty():
		if done.is_valid():
			done.call()
		return
	shots = list
	on_end = done
	i = 0
	f = 0
	active = true
	_had_hud = G.hud.show_hud
	_had_director = G.cam.director
	G.hud.show_hud = false
	G.cam.director = false
	G.dialog.clear()
	_start_shot()


func _start_shot() -> void:
	var s: Dictionary = shots[i]
	if s.has("line"):
		G.dialog.clear()
		G.dialog.say(s["line"][0], s["line"][1])


## one frame (main.gd calls it every step)
func step() -> void:
	if not active:
		return
	var s: Dictionary = shots[i]
	var t: int = s.get("t", 120)
	var k := clampf(float(f) / maxf(t - 1, 1), 0.0, 1.0)
	if s.has("do"):
		(s["do"] as Callable).call(k, f)
	if s.has("cam"):
		var pose: Array = (s["cam"] as Callable).call(k)
		G.cam.override_pose = pose
	f += 1
	if f >= t:
		i += 1
		f = 0
		if i >= shots.size():
			finish()
		else:
			_start_shot()


## the last shot's actions all happen at once, then the scene ends (ESC)
func skip() -> void:
	if not active:
		return
	for j in range(i, shots.size()):
		var s: Dictionary = shots[j]
		if s.has("do"):
			(s["do"] as Callable).call(1.0, int(s.get("t", 120)) - 1)
	finish()


func finish() -> void:
	if not active:
		return
	active = false
	G.cam.override_pose = null
	G.hud.show_hud = _had_hud
	G.cam.director = _had_director
	G.cam.snap()
	G.dialog.clear()
	if on_end.is_valid():
		on_end.call()
