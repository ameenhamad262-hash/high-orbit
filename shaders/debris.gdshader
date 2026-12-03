// debris.gdshader - wreckage of the alien ships: dark shell, glowing orange while it is still hot.
// The heat (0..1) comes in as the red part of each piece's colour (MultiMesh instance colour).
shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

void fragment() {
	float heat = COLOR.r;
	ALBEDO = vec3(0.16, 0.11, 0.22) * (1.0 - heat * 0.6);
	METALLIC = 0.6;
	ROUGHNESS = 0.35;
	EMISSION = vec3(1.0, 0.42, 0.12) * heat * heat * 5.0;
}
