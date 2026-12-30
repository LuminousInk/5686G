extends MultiMeshInstance3D

# One inertial field, not a camera-space overlay. The eye selects a continuous
# slice of a tiling volume. Returning to a location reveals the same drops.
const DROP := preload("rain.gdshader")
const ELEVATION := preload("catchment.png")
const DENSITIES := [3584,7680,12288]
var host
var finish := ShaderMaterial.new()
var advection := Vector2.ZERO
var level := -1
var time := 0.


func setup(station) -> void:
	host = station
	name = "Rain"
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	ignore_occlusion_culling = true
	finish.shader = DROP
	finish.set_shader_parameter("elevation",ELEVATION)
	finish.render_priority = 1
	host.skyline.bind_shelter(finish)
	material_override = finish
	var screen := MultiMesh.new()
	screen.transform_format = MultiMesh.TRANSFORM_3D
	screen.instance_count = DENSITIES[-1]
	screen.mesh = QuadMesh.new()
	# All positions are calculated by the GPU. Upload identity transforms
	# in one call. No per-particle nodes, scripts, or read-backs.
	var block := PackedFloat32Array([1.,0.,0.,0.,0.,1.,0.,0.,0.,0.,1.,0.])
	while block.size()<screen.instance_count*12:
		block.append_array(block.duplicate())
	block.resize(screen.instance_count*12)
	screen.buffer = block
	multimesh = screen
	custom_aabb = AABB(Vector3(-205,-4,-205),Vector3(410,61,410))
	hide()


func tick(delta: float) -> void:
	var rate: float = host.rain
	if rate<.007 or not host.skyline.visible:
		if visible:
			hide()
		return
	show()
	var grade := int(GameSettings.value("quality"))
	if level!=grade:
		level = grade
		multimesh.visible_instance_count = DENSITIES[level]
		finish.set_shader_parameter("patch",[23.,30.,36.][level])
	time += delta
	var wind: Vector3 = host.wind
	var slope := Vector2(wind.x,wind.z)*.021
	advection += slope*delta
	finish.set_shader_parameter("drift",slope)
	finish.set_shader_parameter("motion",Vector4(advection.x,advection.y,time,rate))
	finish.set_shader_parameter("light",Vector3(host.daylight,host.flash,host.grid.line))
