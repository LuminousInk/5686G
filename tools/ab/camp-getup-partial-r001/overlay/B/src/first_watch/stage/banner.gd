extends Node3D

const Kit = preload("res://first_watch/stage/hardware.gd")
const Prefs = preload("res://first_watch/ui/preferences.gd")
const Flag = preload("res://first_watch/ui/colors.gd")
var paint := SubViewport.new()
var ink := Control.new()
var sheet := MeshInstance3D.new()
var fabric := ShaderMaterial.new()
var profile := {}
var hoist := .0


func build(k: Kit) -> void:
	k.tube(self,Vector3.ZERO,Vector3.UP*3.82,.037,k.OAK,.0,.81)
	k.tube(self,Vector3.UP*3.75,Vector3.UP*3.844,.043,k.TRIM,.7)
	k.ball(self,Vector3.UP*3.914,Vector3(.107,.14,.107),k.TRIM,.58)
	k.tube(self,Vector3(.044,.31,0),Vector3(.044,3.797,0),.006,k.ROPE)
	k.tube(self,Vector3(-.082,.64,0),Vector3(.082,.64,0),.016,k.TRIM,.63)
	k.tube(self,Vector3.ZERO,Vector3.UP*.367,.092,k.IRON,.52,.64)
	k.weld(self)
	k.solid(self,Vector3(0,.9,0),Vector3(.116,1.8,.116))
	paint.size = Vector2i(576,352)
	paint.transparent_bg = false
	paint.disable_3d = true
	paint.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(paint)
	ink.size = paint.size
	paint.add_child(ink)
	ink.draw.connect(_insignia)
	var plane := PlaneMesh.new()
	plane.orientation = PlaneMesh.FACE_Z
	plane.size = Vector2(1.46,.89)
	plane.subdivide_width = 32
	plane.subdivide_depth = 12
	sheet.mesh = plane
	sheet.position = Vector3(.043,3.28,0)
	sheet.extra_cull_margin = 1.3
	fabric.shader = preload("res://first_watch/stage/flag.gdshader")
	fabric.set_shader_parameter("banner",paint.get_texture())
	sheet.material_override = fabric
	sheet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED
	add_child(sheet)
	sheet.hide()
	set_process(false)


func lift(record: Dictionary, animate: bool) -> void:
	profile = record.duplicate()
	sheet.visible = not profile.is_empty()
	if profile.is_empty():
		return
	ink.queue_redraw()
	paint.render_target_update_mode = SubViewport.UPDATE_ONCE
	hoist = .0 if animate and not Prefs.options.motion else 1.
	fabric.set_shader_parameter("movement",.25 if Prefs.options.motion else 1.)
	_process(0.)


func _insignia() -> void:
	if profile:
		Flag.paint(ink,Rect2(Vector2.ZERO,ink.size),profile)


func _process(delta: float) -> void:
	hoist = minf(1.,hoist+delta*.61)
	sheet.position.y = 1.44+smoothstep(0.,.87,hoist)*1.84
	fabric.set_shader_parameter("unfurl",.21+.79*smoothstep(.2,1.,hoist))
	set_process(hoist<1.)
