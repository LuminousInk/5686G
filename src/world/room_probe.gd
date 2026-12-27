extends ReflectionProbe

# Keep distant streamed rooms out of the reflection atlas. UPDATE_ONCE
# renders only on entry, before the viewer reaches the inner volume.
func _ready() -> void:
	visible = false
	if DisplayServer.get_name()=="headless":
		set_process(false)


func _process(_delta: float) -> void:
	var camera := get_viewport().get_camera_3d()
	if camera:
		var radius := size.length()*.5+(18. if visible else 10.)
		visible = camera.global_position.distance_squared_to(global_position)<radius*radius
