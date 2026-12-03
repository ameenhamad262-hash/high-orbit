extends Node3D
## fx.gd - everything that glows and burns.
##   * glows: soft lights, streaks, rings and fireballs. Each is a flat square or strip turned to face the camera.
##     All of them go into ONE ImmediateMesh that is rebuilt every frame and drawn in one go (fx.gdshader).
##   * Blast: an explosion (a white-hot core, billowing fireballs, a shock ring and sparks for big ones)
##   * Debris: wreckage of the alien ships, tumbling and cooling down (one MultiMesh for all of it)
##   * a few real lights that follow the brightest explosions, so they light up the ships around them

var im := ImmediateMesh.new()
var mat: ShaderMaterial
var _open := false
var cam_r := Vector3.RIGHT
var cam_u := Vector3.UP
var cam_p := Vector3.ZERO

var blasts: Array = []
var debris: Array = []
var debris_mm: MultiMesh
var debris_mi: MultiMeshInstance3D
var lights: Array = []
var jump_dirs: Array = []
const MAX_DEBRIS := 2400


class Blast:
	var p: Vector3
	var size: float
	var life: float
	var age := 0.0
	var c: Color
	var dirs: Array = []
	var rnd: Array = []
	var sd := 0.0

	func _init(pos: Vector3, sz: float, lf: float, col: Color) -> void:
		p = pos
		size = sz
		life = lf
		c = col
		sd = randf()
		var n := 6 if sz < 100 else 18
		for i in n:
			dirs.append(G.rand_dir())
			rnd.append(randf_range(0.35, 1.0))


class Debris:
	var p: Vector3
	var v: Vector3
	var axis: Vector3
	var spin: float
	var angle: float
	var dims: Vector3
	var heat := 1.0
	var chunk: bool
	var age := 0
	var life: int

	## c = centre of the ship that blew up, yaw = its heading, sc = its size against the 1400-unit carrier model
	func _init(c: Vector3, power: float, is_chunk: bool, yaw: float, sc: float) -> void:
		chunk = is_chunk
		var lx := randf_range(-170, 170) * sc
		var ly := randf_range(-110, 110) * sc
		var lz := randf_range(-650, 650) * sc
		var off := Vector3(lx * cos(yaw) + lz * sin(yaw), ly, -lx * sin(yaw) + lz * cos(yaw))
		p = c + off
		v = (off.normalized() + G.rand_dir() * 0.6).normalized()
		v *= power * (randf_range(0.4, 1.4) if chunk else randf_range(0.7, 3.4))
		axis = G.rand_dir()
		spin = randf_range(0.01, 0.07)
		angle = randf() * TAU
		var base := (randf_range(34, 90) if chunk else randf_range(5, 18)) * sqrt(sc)
		dims = Vector3(base * randf_range(0.5, 1.4), base * randf_range(0.3, 1.0), base * randf_range(0.6, 1.8))
		life = 1200 if chunk else 700


func build() -> void:
	mat = ShaderMaterial.new()
	mat.shader = load("res://shaders/fx.gdshader")
	var mi := MeshInstance3D.new()
	mi.mesh = im
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.extra_cull_margin = 16384.0             # the mesh is rebuilt every frame: never cull it
	add_child(mi)
	# wreckage
	var kit = preload("res://scripts/mesh_kit.gd").new()
	kit.use("d")
	kit.ellipsoid(0.5, 0.5, 0.5, 6, 4)
	var dm := ShaderMaterial.new()
	dm.shader = load("res://shaders/debris.gdshader")
	debris_mm = MultiMesh.new()
	debris_mm.transform_format = MultiMesh.TRANSFORM_3D
	debris_mm.use_colors = true
	debris_mm.mesh = kit.commit({"d": dm})
	debris_mm.instance_count = MAX_DEBRIS
	debris_mm.visible_instance_count = 0
	debris_mi = MultiMeshInstance3D.new()
	debris_mi.multimesh = debris_mm
	debris_mi.extra_cull_margin = 16384.0
	add_child(debris_mi)
	for i in 4:
		var l := OmniLight3D.new()
		l.omni_attenuation = 1.6
		l.light_cull_mask = 1                     # ships only: the planets far below would show hot spots
		l.light_energy = 0.0
		l.visible = false
		add_child(l)
		lights.append(l)
	for i in 40:
		jump_dirs.append(G.rand_dir())


# ================================================================= explosions and wreckage
## an explosion at p: size = its final radius, life in frames
func blast(p: Vector3, size: float, life: float, c: Color = Color8(255, 170, 80)) -> void:
	blasts.append(Blast.new(p, size, life, c))


## a ship blows apart: shards and big chunks fly out (yaw = its heading, sc = its size against the 1400-unit carrier)
func explode(c: Vector3, shards: int, chunks: int, power: float, blast_size: float, yaw: float, sc: float) -> void:
	for i in shards:
		if debris.size() < MAX_DEBRIS:
			debris.append(Debris.new(c, power, false, yaw, sc))
	for i in chunks:
		if debris.size() < MAX_DEBRIS:
			debris.append(Debris.new(c, power, true, yaw, sc))
	blast(c, blast_size, 110)


## small hot fragments thrown out of one point (a hit on a hull, a fire bursting): n pieces, speed, size
func shards(p: Vector3, n: int, power: float, sz: float) -> void:
	for i in n:
		if debris.size() >= MAX_DEBRIS:
			return
		var d := Debris.new(p, power, false, 0.0, 0.01)
		d.p = p + G.rand_dir() * sz * 4.0
		d.v = G.rand_dir() * power * randf_range(0.4, 1.6)
		var b := randf_range(2.0, 7.0) * sz
		d.dims = Vector3(b * randf_range(0.5, 1.4), b * randf_range(0.3, 1.0), b * randf_range(0.6, 1.8))
		d.life = 500
		debris.append(d)


func step() -> void:
	for i in range(blasts.size() - 1, -1, -1):
		var b = blasts[i]
		b.age += 1.0
		if b.age >= b.life:
			blasts.remove_at(i)
	for i in range(debris.size() - 1, -1, -1):
		var d = debris[i]
		d.age += 1
		d.p += d.v
		d.v *= 0.996
		d.angle += d.spin
		d.heat = maxf(0.0, 1.0 - d.age / (400.0 if d.chunk else 200.0))
		if d.age > d.life:
			debris.remove_at(i)
	debris_mm.visible_instance_count = debris.size()
	for i in debris.size():
		var d = debris[i]
		var bs := Basis(d.axis, d.angle) * Basis.from_scale(d.dims)
		debris_mm.set_instance_transform(i, Transform3D(bs, d.p))
		debris_mm.set_instance_color(i, Color(d.heat, 0, 0))
	_update_lights()


## the four real lights follow the biggest, brightest explosions
func _update_lights() -> void:
	var best: Array = []
	for b in blasts:
		var k: float = pow(1.0 - b.age / b.life, 2.0)
		best.append([b.size * k, b])
	best.sort_custom(func(x, y): return x[0] > y[0])
	for i in lights.size():
		var l: OmniLight3D = lights[i]
		if i < best.size() and best[i][0] > 8.0:
			var b = best[i][1]
			var k: float = pow(1.0 - b.age / b.life, 2.0)
			l.visible = true
			l.position = b.p
			l.light_color = b.c
			l.omni_range = minf(b.size * 9.0, 12000.0)
			l.light_energy = 6.0 * k
		else:
			l.visible = false


# ================================================================= drawing the glows (rebuilt every frame)
func begin_frame(cam: Camera3D) -> void:
	im.clear_surfaces()
	_open = false
	cam_r = cam.global_basis.x
	cam_u = cam.global_basis.y
	cam_p = cam.global_position


func end_frame() -> void:
	if _open:
		im.surface_end()
	_open = false


func _v(p: Vector3, uv: Vector2, c: Color, uv2: Vector2) -> void:
	im.surface_set_color(c)
	im.surface_set_uv(uv)
	im.surface_set_uv2(uv2)
	im.surface_add_vertex(p)


func _begin() -> void:
	if not _open:
		im.surface_begin(Mesh.PRIMITIVE_TRIANGLES, mat)
		_open = true


## a round glow at p (size = half its width), colour c, alpha 0..255 like the sketch, brightness inten,
## kind 0 soft, 1 ring, 2 fireball
func spr(p: Vector3, size: float, c: Color, alpha: float, inten: float = 1.0, kind: int = 0, sd: float = 0.0) -> void:
	if alpha <= 1.0 or size <= 0.0:
		return
	_begin()
	var r := cam_r * size
	var u := cam_u * size
	var col := Color(c.r, c.g, c.b, minf(alpha / 255.0, 1.0))
	var k := Vector2(kind + fposmod(sd, 0.999), inten)
	var a := p - r - u
	var b := p + r - u
	var cc := p + r + u
	var d := p - r + u
	_v(a, Vector2(-1, -1), col, k)
	_v(b, Vector2(1, -1), col, k)
	_v(cc, Vector2(1, 1), col, k)
	_v(a, Vector2(-1, -1), col, k)
	_v(cc, Vector2(1, 1), col, k)
	_v(d, Vector2(-1, 1), col, k)


## a bright streak from a to b, turned towards the camera; w = full width
func ribbon(a: Vector3, b: Vector3, w: float, c: Color, alpha: float, inten: float = 1.0) -> void:
	if alpha <= 1.0:
		return
	var d := b - a
	if d.length_squared() < 0.0001:
		return
	var side := d.cross(cam_p - (a + b) * 0.5)
	if side.length_squared() < 0.0001:
		return
	side = side.normalized() * (w * 0.5)
	_begin()
	var col := Color(c.r, c.g, c.b, minf(alpha / 255.0, 1.0))
	var k := Vector2(3.0, inten)
	_v(a - side, Vector2(0, -1), col, k)
	_v(b - side, Vector2(0, -1), col, k)
	_v(b + side, Vector2(0, 1), col, k)
	_v(a - side, Vector2(0, -1), col, k)
	_v(b + side, Vector2(0, 1), col, k)
	_v(a + side, Vector2(0, 1), col, k)


func draw_effects() -> void:
	for b in blasts:
		_draw_blast(b)
	for d in debris:
		if d.heat > 0.02:
			spr(d.p, (3.0 if d.chunk else 4.0) * maxf(d.dims.x, d.dims.z) * d.heat + 6.0, Color8(255, 140, 60), 190 * d.heat, 1.6)


## an explosion: quick at first, then slower; it cools from its own colour to deep red
func _draw_blast(b) -> void:
	var k: float = b.age / b.life
	var e := 1.0 - pow(1.0 - k, 2.2)
	var fade := pow(1.0 - k, 1.3)
	spr(b.p, b.size * (0.5 + 1.1 * e), Color8(255, 245, 225), 255 * pow(1.0 - k, 3.0), 3.0)
	var c0: Color = b.c
	var cr := Color(lerpf(c0.r, 0.59, k * 0.7), lerpf(c0.g, 0.2, k * 0.8), lerpf(c0.b, 0.12, k * 0.6))
	for i in b.dirs.size():
		var dir: Vector3 = b.dirs[i]
		var rr: float = b.rnd[i]
		var dd: float = b.size * e * rr
		spr(b.p + dir * dd, b.size * (0.28 + 0.4 * rr) * (0.6 + 0.6 * e), cr, 170 * fade, 2.2, 2, b.sd + i * 0.137)
	if b.size > 100.0:                           # big blasts also throw a shock ring and flying sparks
		var rk := clampf(b.age / (b.life * 0.55), 0.0, 1.0)
		if rk < 1.0:
			spr(b.p, b.size * (0.6 + 2.6 * rk), Color8(255, 225, 170), 200 * (1.0 - rk), 2.0, 1)
		for i in b.dirs.size():
			var dir: Vector3 = b.dirs[i]
			var rr: float = b.rnd[i]
			var ds: float = b.size * (0.3 + 3.0 * e) * (0.6 + 0.8 * rr)
			var tail: float = b.size * 0.55 * (1.0 - k) * rr
			ribbon(b.p + dir * ds, b.p + dir * (ds - tail), b.size * 0.03, Color8(255, 215, 150), 230 * (1.0 - k), 3.0)


## the flash, ring and streaks where a ship drops out of hyperspace (t = frames since) - or leaves it again
func jump_flash(at: Vector3, t: int, sc: float) -> void:
	if t < 0 or t > 80:
		return
	var a := 255.0 * maxf(0.0, 1.0 - t / 45.0)
	var r := (300.0 + 1500.0 * sqrt(minf(1.0, t / 20.0))) * sc
	spr(at, r * 1.6, Color8(180, 230, 255), a * 0.8, 2.0)
	spr(at, r * 0.6, Color8(255, 255, 255), a, 4.0)
	spr(at, (200.0 + t * 60.0) * sc, Color8(150, 220, 255), 200 * maxf(0.0, 1.0 - t / 70.0), 2.0, 1)
	if t < 60:
		var f := 1.0 - t / 60.0
		for i in range(0, jump_dirs.size(), 2):
			var d: Vector3 = jump_dirs[i]
			var r0 := (200.0 + t * 70.0) * sc
			var r1 := r0 + 700.0 * f * sc
			ribbon(at + d * r0, at + d * r1, 5.0 * sc, Color8(170, 220, 255), 230 * f, 3.0)


func reset() -> void:
	blasts.clear()
	debris.clear()
	debris_mm.visible_instance_count = 0
	for l in lights:
		l.visible = false
