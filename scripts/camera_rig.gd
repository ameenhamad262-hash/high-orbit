extends Camera3D
var pilot_view := 0                  # flying a fighter: 0 no, 1 cockpit, 2 chase (pilot.gd)
## camera_rig.gd - the camera. Shot 0 is the free camera: moving the mouse swings it round the ship you command and
## the wheel zooms. C steps through the other shots; in the automatic show (H), and while the support fleet arrives,
## the "director" picks them by itself. Shots that follow a ship grow with it (the flagship is 3 times bigger).

const SHOT_NAMES := ["Free camera", "Wide", "Down the barrel", "Jump arrival", "Impact", "Hull flyby", "Missile volley",
	"Chase", "Carrier close-up", "Alien fleet", "Support fleet arrival", "Last stand"]

var shot := 0
var director := false
var orbit_dist := 1700.0
var mouse_used := false
var cam_pos := Vector3(0, 300, 2200)
var cam_tgt := Vector3(500, 40, 0)
var eye := Vector3(0, 300, 2200)
var override_pose = null                    # [eye, target] for test pictures


func _ready() -> void:
	fov = 60.0
	near = 2.0
	far = 250000.0                               # (the planet is drawn at a quarter scale: see space.gd)
	current = true


func next_shot() -> void:
	director = false
	shot = (shot + 1) % SHOT_NAMES.size()
	G.main.say("Camera: " + SHOT_NAMES[shot])


func step() -> void:
	if pilot_view != 0:                  # flying a fighter: pilot.gd places the camera
		return
	if director:
		_direct()
	var want := _desired()
	var lam := 0.3 if shot == 0 else (0.12 if shot == 7 else (0.05 if shot >= 10 else 0.06))
	cam_pos = cam_pos.lerp(want[0], lam)
	cam_tgt = cam_tgt.lerp(want[1], lam)
	var sh := _shake()
	eye = cam_pos + Vector3(randf_range(-sh, sh), randf_range(-sh, sh), randf_range(-sh, sh))
	if override_pose != null:
		eye = override_pose[0]
		cam_tgt = override_pose[1]
	look_at_from_position(eye, cam_tgt, Vector3.UP)


## jump straight to the shot (no gliding): used after a reset and for test pictures
func snap() -> void:
	var want := _desired()
	cam_pos = want[0]
	cam_tgt = want[1]
	step()
	reset_physics_interpolation()


## the director: which shot fits what is happening now
func _direct() -> void:
	var f = G.fleet
	var m = G.main
	if G.support.active() and G.war != G.flag:
		shot = 10
		return
	if f.boom_t >= 0:
		shot = 4 if f.boom_t < 120 else 1
		return
	if not m.show_on:
		return
	var ms = G.meridian
	match m.show_phase:
		0:
			if f.fleet_t >= 0 and f.enemy_t < 150:
				shot = 3
			elif ms.dying_t >= 0 or (f.beam_t >= 0 and f.beam_tgt == ms):
				shot = 11
			elif m.fire_t >= 0 and m.fire_t < 60:
				shot = 6
			elif m.fire_t >= 60 and m.fire_t < 140:
				shot = 2
			else:
				shot = 1 if (G.tick / 420) % 2 == 0 else 9
		1:
			shot = 11
		3:
			if m.fire_t < 0:
				shot = 7
			elif m.fire_t < 60:
				shot = 6
			else:
				shot = 2


## where the camera wants to be, and what it looks at, for the current shot
func _desired() -> Array:
	var war = G.war
	var f = G.fleet
	var er: Vector3 = f.enemy_rest
	var es: Vector3 = f.enemy_start
	var k: float = war.ks
	match shot:
		0:
			var vp := get_viewport()
			var ms := vp.get_mouse_position()
			var sz := vp.get_visible_rect().size
			var az := remap(ms.x, 0, sz.x, -PI, PI) if mouse_used else 0.25
			var el := remap(ms.y, 0, sz.y, -0.9, 0.9) if mouse_used else -0.18
			var focus: Vector3 = war.lw(Vector3(0, 40, 100))
			var d := orbit_dist * k
			var p := focus + Vector3(d * cos(el) * sin(az), -d * sin(el), d * cos(el) * cos(az))
			return [p, focus]
		1:
			var mid: Vector3 = war.position.lerp(er, 0.5)
			var kk := 1.0 + (k - 1.0) * 0.25
			return [mid + Vector3(-1100, 3500, 9600) * kk, mid + Vector3(0, -400, 0)]
		2:
			return [war.lw(Vector3(70, 240, -470)), war.lw(Vector3(0, 70, 2600))]
		3:
			return [er + Vector3(-5200, 1800, 7800), es.lerp(er, 0.55)]
		4:
			return [er + Vector3(-3000, 700, -4600), er]
		5:
			var z := -520.0 + 1040.0 * (0.5 - 0.5 * cos(G.tick * 0.004))
			return [war.lw(Vector3(150, 130, z)), war.lw(Vector3(0, 40, z + 260))]
		7:
			return [war.lw(Vector3(0, 420, -1700)), war.lw(Vector3(0, 80, 2200))]
		8:
			var e: Vector3 = f.enemy_pos()
			var a := 0.9 + G.tick * 0.0025
			return [e + Vector3(3400 * sin(a), 800, 3400 * cos(a)), e]
		9:
			var d: Vector3 = war.position - er
			d.y = 0
			d = d.normalized()
			return [er + d * 3000.0 + Vector3(d.z * 7000.0, 2400, -d.x * 7000.0), er + d * 1600.0]
		10:
			if G.support.active():
				return G.support.camera_view()
			return [war.lw(Vector3(330, 190, -20)), war.lw(Vector3(-40, 110, 0))]
		11:
			return _last_stand()
		12:
			return _title_orbit()
		_:
			return [war.lw(Vector3(330, 190, -20)), war.lw(Vector3(-40, 110, 0))]


## the title screen: a slow circle round the Meridian and the support fleet, with the ships to the right of the menu
func _title_orbit() -> Array:
	var c: Vector3 = G.meridian.position + Vector3(0, 60, 0)
	var r := 5200.0
	if G.flag.present:
		c = G.flag.position.lerp(G.meridian.position, 0.4)
		r = 10500.0
	var a := 2.2 + G.tick * 0.0006
	var e := c + Vector3(cos(a) * r, r * 0.2, sin(a) * r)
	var fwd := (c - e).normalized()
	var right := fwd.cross(Vector3.UP).normalized()
	return [e, c - right * r * 0.24]


## the Meridian's last stand: from behind her shoulder towards the enemy, then circling her as she burns
func _last_stand() -> Array:
	var ms = G.meridian
	if ms.wrecked:
		var a := 0.6 + G.tick * 0.0016
		return [ms.position + Vector3(cos(a) * 2700, 750, sin(a) * 2700), ms.position]
	if ms.dying_t >= 0:
		var a := 0.6 + G.tick * 0.0022
		var c: Vector3 = ms.lw(Vector3(0, 20, 0))
		return [c + Vector3(cos(a) * 2400, 620, sin(a) * 2400), c]
	return [ms.lw(Vector3(-640, 300, -1550)), ms.lw(Vector3(0, 40, 700)).lerp(G.fleet.enemy_pos(), 0.1)]


func _shake() -> float:
	var war = G.war
	var f = G.fleet
	var sh := 0.0
	if war.cannon_state == 2 and war.cannon_t < 20:
		sh = 6.0 * (1.0 - war.cannon_t / 20.0) * (2.2 if war.variant == 1 else 1.0)
	if f.boom_t >= 0 and f.boom_t < 80:
		sh = maxf(sh, 26.0 * (1.0 - f.boom_t / 80.0))
	if f.enemy_t >= 0 and f.enemy_t < 40:
		sh = maxf(sh, 8.0 * (1.0 - f.enemy_t / 40.0))
	sh = maxf(sh, G.main.hit_shake)
	if G.profile != null and not G.profile.shake:
		sh *= 0.12
	return sh


func zoom(steps: float) -> void:
	orbit_dist = clampf(orbit_dist * (1.0 + steps * 0.08), 300.0, 9000.0)
