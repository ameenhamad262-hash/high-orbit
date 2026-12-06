extends RefCounted
## preview_models.gd - stand-alone models for the design previews (only used for test pictures): the fighters, the
## Anvil's shield, the Shard, and the launch-bay hangar set.

const MeshKit = preload("res://scripts/mesh_kit.gd")
const FighterBuild = preload("res://scripts/fighter_build.gd")
const AlienBuild = preload("res://scripts/alien_build.gd")
const HangarBuild = preload("res://scripts/hangar_build.gd")

var size := 10.0
const HS := 0.36                                       # the hangar set is drawn this much smaller than it is laid out


func make(model: String) -> Node3D:
	match model:
		"kestrel":
			size = 4.0
			return _mesh_node(_kestrel_mesh())
		"anvil", "anvil_shield":
			size = 6.0
			var n := _mesh_node(_anvil_mesh())
			if model == "anvil_shield":
				n.add_child(_shield())
			return n
		"shard":
			size = 3.5
			var kit := MeshKit.new()
			AlienBuild.shard(kit)
			var mat := ShaderMaterial.new()
			mat.shader = load("res://shaders/alien.gdshader")
			mat.set_shader_parameter("t", 1.0)
			return _mesh_node(kit.commit({"a": mat}))
		"squadron":
			size = 30.0
			var root := Node3D.new()
			var km := _kestrel_mesh()
			var am := _anvil_mesh()
			var spots := [[Vector3(0, 0, 0), 0], [Vector3(-7, 1.0, -6), 0], [Vector3(7, -0.6, -6.5), 0], [Vector3(-3, -2.5, -16), 1],
				[Vector3(5, -2.0, -17), 1], [Vector3(-13, 0.5, -13), 0]]
			for sp in spots:
				var mi := MeshInstance3D.new()
				mi.mesh = km if sp[1] == 0 else am
				mi.position = sp[0]
				mi.rotation = Vector3(randf_range(-0.05, 0.05), randf_range(-0.05, 0.05), randf_range(-0.2, 0.2))
				root.add_child(mi)
			return root
		"hangar":
			size = 80.0
			return hangar()
	return Node3D.new()


func _mesh_node(mesh: Mesh) -> Node3D:
	var root := Node3D.new()
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	root.add_child(mi)
	return root


# ================================================================= materials
func fighter_mats() -> Dictionary:
	var hull := ShaderMaterial.new()
	hull.shader = load("res://shaders/hull.gdshader")
	hull.set_shader_parameter("uv_scale", 2.6)
	hull.set_shader_parameter("style", 1)
	hull.set_shader_parameter("paint", Color(0.46, 0.48, 0.52))
	var glass := StandardMaterial3D.new()
	glass.albedo_color = Color(0.03, 0.06, 0.1)
	glass.metallic = 0.7
	glass.roughness = 0.04
	glass.clearcoat_enabled = true
	var gun := StandardMaterial3D.new()
	gun.albedo_color = Color(0.03, 0.032, 0.038)
	gun.metallic = 1.0
	gun.roughness = 0.2
	var eng := ShaderMaterial.new()
	eng.shader = load("res://shaders/engine.gdshader")
	eng.set_shader_parameter("thrust", 0.8)
	var ord := StandardMaterial3D.new()
	ord.vertex_color_use_as_albedo = true
	ord.albedo_color = Color(0.86, 0.84, 0.8)
	ord.roughness = 0.45
	var screen := ShaderMaterial.new()
	screen.shader = load("res://shaders/mfd.gdshader")
	screen.set_shader_parameter("t", 1.3)
	var strip := ShaderMaterial.new()
	strip.shader = load("res://shaders/glowstrip.gdshader")
	var hud := StandardMaterial3D.new()
	hud.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	hud.albedo_color = Color(0.4, 0.9, 0.8, 0.05)
	hud.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	return {"hull": hull, "glass": glass, "gun": gun, "engine": eng, "ord": ord, "screen": screen, "strip": strip, "hud": hud,
		"decal": decal_mat()}


static var _decal_tex: ImageTexture = null


## the squadron markings: the decal sheet, cut out where it is transparent
static func decal_mat() -> StandardMaterial3D:
	if _decal_tex == null:
		var img := Image.load_from_file("res://assets/decals.png")
		img.generate_mipmaps()
		_decal_tex = ImageTexture.create_from_image(img)
	var m := StandardMaterial3D.new()
	m.albedo_texture = _decal_tex
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	m.alpha_scissor_threshold = 0.5
	m.alpha_antialiasing_mode = BaseMaterial3D.ALPHA_ANTIALIASING_ALPHA_TO_COVERAGE
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	m.roughness = 0.55
	m.metallic = 0.25
	return m


func _kestrel_mesh() -> ArrayMesh:
	var kit := MeshKit.new()
	FighterBuild.kestrel(kit)
	return kit.commit(fighter_mats())


func _anvil_mesh() -> ArrayMesh:
	var kit := MeshKit.new()
	FighterBuild.anvil(kit)
	return kit.commit(fighter_mats())


func cockpit_mesh() -> ArrayMesh:
	var kit := MeshKit.new()
	FighterBuild.cockpit(kit)
	return kit.commit(fighter_mats())


func kestrel_mesh() -> ArrayMesh:
	return _kestrel_mesh()


## the Anvil's shield: a hexagon bubble that lights up where it is hit
func _shield() -> MeshInstance3D:
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/shield.gdshader")
	m.set_shader_parameter("color", Color(0.45, 0.75, 1.0))
	m.set_shader_parameter("hex_scale", 9.0)
	m.set_shader_parameter("flash", 0.22)
	m.set_shader_parameter("now", 1.0)
	var hits: Array = [Vector4(0.6, 0.35, 0.7, 0.75), Vector4(-0.4, 0.2, 0.9, 0.55)]
	while hits.size() < 8:
		hits.append(Vector4(0, 1, 0, -100))
	m.set_shader_parameter("hits", hits)
	var sm := SphereMesh.new()
	sm.radius = 1.0
	sm.height = 2.0
	sm.radial_segments = 48
	sm.rings = 24
	var mi := MeshInstance3D.new()
	mi.mesh = sm
	mi.material_override = m
	mi.scale = Vector3(2.0, 0.85, 2.7)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


# ================================================================= the hangar set
## One launch bay of the Dawnbreaker's flight deck, 400 m long: deck plating, ribs along the walls, girders and light
## panels under the roof, guide lines to the catapult, fighters on their racks, a Kestrel on the catapult, and the
## open launch door at the far end. Units, +z towards the door; the floor at y = 0.
func hangar() -> Node3D:
	return HangarBuild.scene(fighter_mats(), _kestrel_mesh(), _anvil_mesh())
