extends Node3D
## space.gd - the setting: the deep-space sky, the sun, the home world at its real size (6371 km, with clouds and
## air) 800 km below the fleet, its moon, and three more planets far away, one of them a gas giant with rings.
## Units of 5 m, like everything else. The home world is real geometry: the map (theatre.gd) spreads over a
## thousand kilometres and the planet turns slowly underneath, as it does under a ship in orbit.
## It is drawn shrunk by DRAW_K towards the camera (follow()): seen from the camera that looks exactly the same,
## but its horizon (3300 km off) comes inside the camera's far clip, which must stay short for the fighter's cockpit
## (a 1 cm near clip). Nothing of ours flies low enough to be hidden by the shrunk planet. The moon and the far
## planets are too far to draw where they really are: they ride along with the camera at SKY_D, so they look
## infinitely far away wherever the camera goes.

const PLANET_R := 1274200.0                     # 6371 km
const ORBIT_ALT := 160000.0                     # 800 km up: the fleet's orbit
const PLANET_POS := Vector3(0, -PLANET_R - ORBIT_ALT, 0)
const SPIN := 1.7e-5                            # radians per step: the ground drifts by at orbital speed (7.5 km/s)
const DRAW_K := 4.0                             # the planet is drawn this many times smaller, towards the camera
const SKY_D := 200000.0                         # how far the moon and the far planets are drawn
const SUN_POS := Vector3(-18000, 12000, 24000)

var env: Environment
var world_env: WorldEnvironment
var sun: DirectionalLight3D
var fill: DirectionalLight3D
var planet_root: Node3D
var planet: MeshInstance3D
var clouds: MeshInstance3D
var moon_pivot: Node3D
var bodies: Array = []
var sky_bodies: Array = []                      # [node, offset from the camera]
var earth_mat: ShaderMaterial
var atmo_mat: ShaderMaterial
var alien_world := false                          # the planet below is Tartarus (mission 15)
var planet_spin := 0.0
var cloud_spin := 0.0
var moon_angle := 1.95


func sun_dir() -> Vector3:
	return SUN_POS.normalized()


func build() -> void:
	var sd := sun_dir()
	# ---- sky and the look of the whole picture (tone mapping, glow, contrast)
	var sky_mat := ShaderMaterial.new()
	sky_mat.shader = load("res://shaders/sky.gdshader")
	var sky := Sky.new()
	sky.sky_material = sky_mat
	sky.radiance_size = Sky.RADIANCE_SIZE_256
	sky.process_mode = Sky.PROCESS_MODE_QUALITY
	env = Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_color = Color(0.32, 0.38, 0.55)
	env.ambient_light_sky_contribution = 0.35
	env.ambient_light_energy = 0.5
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.tonemap_exposure = 1.0
	env.glow_enabled = true
	env.glow_normalized = false
	env.glow_intensity = 0.7
	env.glow_strength = 1.0
	env.glow_bloom = 0.0
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_ADDITIVE
	env.glow_hdr_threshold = 1.0
	env.glow_hdr_scale = 2.0
	for i in 7:
		env.set_glow_level(i, [0.0, 1.0, 1.0, 0.8, 0.6, 0.4, 0.2][i])
	env.ssao_enabled = true
	env.ssao_radius = 5.0
	env.ssao_intensity = 1.6
	env.ssao_power = 1.4
	env.adjustment_enabled = true
	env.adjustment_contrast = 1.05
	env.adjustment_saturation = 1.08
	world_env = WorldEnvironment.new()
	world_env.environment = env
	add_child(world_env)
	# ---- the sun: warm white, with soft shadows over the warship
	sun = DirectionalLight3D.new()
	sun.light_color = Color(1.0, 0.95, 0.86)
	sun.light_energy = 2.2
	sun.light_angular_distance = 0.5
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	sun.directional_shadow_max_distance = 7000.0
	sun.directional_shadow_split_1 = 0.05
	sun.directional_shadow_split_2 = 0.15
	sun.directional_shadow_split_3 = 0.4
	sun.shadow_bias = 0.05
	sun.shadow_normal_bias = 1.5
	sun.directional_shadow_blend_splits = true
	add_child(sun)
	sun.look_at_from_position(Vector3.ZERO, -sd, Vector3.UP)
	# ---- soft blue light coming up from the planet below
	fill = DirectionalLight3D.new()
	fill.light_color = Color(0.35, 0.55, 1.0)
	fill.light_energy = 0.55
	fill.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_ONLY
	add_child(fill)
	fill.look_at_from_position(Vector3.ZERO, Vector3(0.1, 1, 0.05), Vector3.FORWARD)
	# ---- the home world at its real size: ground and seas, clouds, and the glow of its air
	planet_root = Node3D.new()
	planet_root.position = PLANET_POS
	planet_root.rotation = Vector3(0.35, 0.0, 1.25)  # the axis tipped over: below the fleet is about 20 degrees north
	planet_root.scale = Vector3.ONE / DRAW_K
	add_child(planet_root)
	earth_mat = ShaderMaterial.new()
	earth_mat.shader = load("res://shaders/earth.gdshader")
	earth_mat.set_shader_parameter("sun_world", sd)
	planet = _sphere(PLANET_R, 384, 192, earth_mat)
	planet_root.add_child(planet)
	var cm := ShaderMaterial.new()
	cm.shader = load("res://shaders/clouds2.gdshader")
	cm.set_shader_parameter("sun_world", sd)
	clouds = _sphere(PLANET_R * 1.0035, 256, 128, cm)
	planet_root.add_child(clouds)
	var am := ShaderMaterial.new()
	atmo_mat = am
	am.shader = load("res://shaders/atmosphere.gdshader")
	am.set_shader_parameter("sun_world", sd)
	am.set_shader_parameter("falloff", 7.0)
	planet_root.add_child(_sphere(PLANET_R * 1.012, 256, 128, am))
	# ---- the moon and three more planets, drawn far off and carried along with the camera
	moon_pivot = Node3D.new()
	add_child(moon_pivot)
	moon_pivot.add_child(_sphere(6000.0 * SKY_D / 900000.0, 96, 48, _planet_mat(1, 7.0)))
	sky_bodies.append([moon_pivot, Vector3(0.55, 0.3, -0.78).normalized() * SKY_D])
	_body(Vector3(14000, -1500, -16000), 2200, 2, 2.0, true)
	_body(Vector3(-9000, 2200, -20000), 900, 3, 5.0, false)
	_body(Vector3(24000, 3000, -4000), 650, 4, 6.0, false)
	step()


func _planet_mat(kind: int, sd: float) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/planet.gdshader")
	m.set_shader_parameter("kind", kind)
	m.set_shader_parameter("seed", sd)
	m.set_shader_parameter("sun_world", sun_dir())
	return m


func _sphere(r: float, seg: int, rings: int, m: Material) -> MeshInstance3D:
	var sm := SphereMesh.new()
	sm.radius = r
	sm.height = r * 2.0
	sm.radial_segments = seg
	sm.rings = rings
	var mi := MeshInstance3D.new()
	mi.mesh = sm
	mi.material_override = m
	mi.layers = 2                                 # planets are on layer 2: only the sun and the fill light reach them
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


## a far planet: pos and r are its old place and size (they set where it is in the sky and how big it looks)
func _body(pos: Vector3, r: float, kind: int, sd: float, ringed: bool) -> void:
	var root := Node3D.new()
	add_child(root)
	r *= SKY_D / pos.length()
	sky_bodies.append([root, pos.normalized() * SKY_D])
	var mi := _sphere(r, 96, 48, _planet_mat(kind, sd))
	root.add_child(mi)
	bodies.append([mi, r])
	if ringed:                                    # flat rings, tilted
		var rm := ShaderMaterial.new()
		rm.shader = load("res://shaders/rings.gdshader")
		var ring := MeshInstance3D.new()
		ring.mesh = _ring_mesh(r * 1.35, r * 2.3, 160)
		ring.material_override = rm
		ring.rotation = Vector3(0, 0, -0.35)
		ring.layers = 2
		root.add_child(ring)


## a flat ring (annulus) in the xz plane; UV.x runs 0 (inner edge) .. 1 (outer edge)
func _ring_mesh(r0: float, r1: float, seg: int) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_normal(Vector3.UP)
	for i in seg:
		var a0 := TAU * i / seg
		var a1 := TAU * (i + 1) / seg
		var p := [Vector3(cos(a0) * r0, 0, sin(a0) * r0), Vector3(cos(a0) * r1, 0, sin(a0) * r1),
			Vector3(cos(a1) * r1, 0, sin(a1) * r1), Vector3(cos(a1) * r0, 0, sin(a1) * r0)]
		var u := [0.0, 1.0, 1.0, 0.0]
		for idx in [0, 1, 2, 0, 2, 3]:
			st.set_normal(Vector3.UP)
			st.set_uv(Vector2(u[idx], 0))
			st.add_vertex(p[idx])
	return st.commit()


func step() -> void:
	planet_spin += SPIN
	cloud_spin += SPIN * 1.15                    # the weather moves a little against the ground
	planet.rotation = Vector3(0, planet_spin, 0)
	clouds.rotation = Vector3(0, cloud_spin, 0)
	earth_mat.set_shader_parameter("cloud_turn", planet_spin - cloud_spin)
	moon_pivot.rotation = Vector3(0, G.tick * 0.00005, 0)
	for b in bodies:
		b[0].rotation = Vector3(0, G.tick * 0.0004 + b[1] * 0.001, 0)
	follow()


## the moon and the far planets keep their place in the sky wherever the camera is
func follow() -> void:
	if G.cam == null:
		return
	var c: Vector3 = G.cam.global_position
	planet_root.position = c + (PLANET_POS - c) / DRAW_K
	for b in sky_bodies:
		b[0].position = c + b[1]


## height above the ground, in units
func altitude(p: Vector3) -> float:
	return p.distance_to(PLANET_POS) - PLANET_R


## Q: 2 cinematic (everything), 1 high (no ambient occlusion, fewer shadow splits), 0 fast (no shadows, lighter glow)
func set_quality(q: int) -> void:
	env.ssao_enabled = q >= 2
	env.glow_enabled = q >= 1
	sun.shadow_enabled = q >= 1
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS if q >= 2 else DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	# (2x, not 4x: with 4x single pixels at the edge of the planets blew up into white blobs)
	get_viewport().msaa_3d = Viewport.MSAA_2X if q >= 1 else Viewport.MSAA_DISABLED


## the ship we command is bigger (the flagship): the shadows must reach further
## the world below: home, or TARTARUS (the aliens' world, for the last mission)
func set_world(tartarus: bool) -> void:
	alien_world = tartarus
	earth_mat.set_shader_parameter("alien", 1.0 if tartarus else 0.0)
	earth_mat.set_shader_parameter("haze", Color(0.55, 0.3, 0.75) if tartarus else Color(0.36, 0.6, 1.0))
	(clouds.material_override as ShaderMaterial).set_shader_parameter("tint", Color(0.8, 0.62, 0.95) if tartarus else Color(1, 1, 1))
	atmo_mat.set_shader_parameter("color", Color(0.45, 0.85, 0.55) if tartarus else Color(0.33, 0.58, 1.0))
	moon_pivot.visible = not tartarus
	for b in sky_bodies:
		(b[0] as Node3D).visible = not tartarus


func set_ship_scale(k: float) -> void:
	sun.directional_shadow_max_distance = 7000.0 * k
	sun.shadow_normal_bias = 1.5 * sqrt(k)
