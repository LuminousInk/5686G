extends MeshInstance3D

# Draw only while the moving slab intersects the yard. The shader clips
# each ray against the live depth buffer, including the stationary engine.
const SOURCE := preload("outflow.png")
var surface := ShaderMaterial.new()
var station
var position_on_track := 0.
var amount := 0.


func setup(host) -> void:
	name = "DustWall"
	station = host
	var card := QuadMesh.new()
	card.size = Vector2.ONE*2.
	mesh = card
	surface.shader = preload("outflow.gdshader")
	surface.set_shader_parameter("turbulent",SOURCE)
	surface.render_priority = -8
	material_override = surface
	custom_aabb = AABB(Vector3.ONE*-340.,Vector3.ONE*680.)
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	ignore_occlusion_culling = true
	hide()


func tick(age: float, load_amount: float) -> void:
	position_on_track = -255.+15.17*age
	amount = load_amount
	visible = load_amount>.003 and station.skyline.visible
	if not visible:
		return
	var sun: DirectionalLight3D = station.skyline.rig.sun
	surface.set_shader_parameter("light_from",sun.global_basis.z)
	surface.set_shader_parameter("flash_center",station.skyline.flash_origin)
	surface.set_shader_parameter("air",Vector4(position_on_track,age,load_amount,station.daylight))
	surface.set_shader_parameter("conditions",Vector2(station.cloud,station.flash))
	surface.set_shader_parameter("samples",[10,16,24][int(GameSettings.value("quality"))])
