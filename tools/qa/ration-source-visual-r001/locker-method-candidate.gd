extends Node3D
# Exact verbatim method extraction, not full Workshop class or gameplay.
const Kit = preload("res://first_watch/stage/hardware.gd")
var k: Kit

func _locker(body: StaticBody3D) -> void:
	body.set_meta("camp","locker")
	var root := k.pivot(body,"RationChest",Vector3.ZERO,PI)
	# The original collider spans the whole locker about its center.
	for sign_x in [-1.,1.]:
		var panel := Vector3(.242*sign_x,0,.311)
		var door := k.block(root,panel,Vector3(.46,1.73,.042),k.GREEN,.38,.013)
		_ration_finish_study(door)
		for i in 6:
			k.block(root,panel+Vector3(0,.49+.041*i,.025),Vector3(.27,.018,.022),k.IRON,.45,.006)
		k.block(root,panel+Vector3(-.155*sign_x,.03,.037),Vector3(.036,.211,.06),k.STEEL,.69,.01)
		k.words(root,panel+Vector3(0,.317,.027),"WATER" if sign_x<0 else "RATIONS",.062)
	k.lantern(root,Vector3(.207,.9,0),1.1)


# Detached editor-only material A/B. Do not change the approved yard/lighting
# presets or any shared Kit finish. Same original painted door and Bevel mesh.

func _ration_finish_study(door: MeshInstance3D) -> void:
	if not OS.has_feature("editor") or OS.get_environment("LONESTAR_RATION_PBR_STUDY")!="1":
		return
	var normal_path := "res://rendering/materials/iron_normal.png"
	var orm_path := "res://rendering/materials/iron_orm.png"
	if FileAccess.get_sha256(normal_path)!="df222229fc06f60637239a8ba6948ba85daaafb7abc9786e57825da8120b6754" or FileAccess.get_sha256(orm_path)!="87817b9fd8d5ba8cb81616f9302b2d11d000a31ac0f05d92dc41ce4398a23f60":
		return
	var normal := load(normal_path) as Texture2D
	var orm := load(orm_path) as Texture2D
	if normal==null or orm==null or normal.get_size()!=Vector2(1024,1024) or orm.get_size()!=Vector2(1024,1024):
		return
	var prior := door.material_override as StandardMaterial3D
	if prior==null or prior.normal_enabled or prior.ao_enabled or prior.roughness_texture!=null or not is_equal_approx(prior.metallic,.38) or prior.albedo_color!=Color(k.GREEN):
		return
	var skin := prior.duplicate() as StandardMaterial3D
	skin.normal_enabled = true
	skin.normal_texture = normal
	skin.normal_scale = .45
	# Preserve original painted metal scalar identity and albedo. The original
	# map's G median is 163/255; full strength gives .639 effective roughness,
	# near the previous .6576, with actual source weathering variation.
	skin.roughness = 1.
	skin.roughness_texture = orm
	skin.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_GREEN
	skin.ao_enabled = true
	skin.ao_texture = orm
	skin.ao_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
	# The original beveled SurfaceTool mesh has per-face UVs but no tangents;
	# use triplanar sampling, not a new geometry/tangent pipeline.
	skin.uv1_triplanar = true
	skin.uv1_scale = Vector3.ONE
	door.material_override = skin
