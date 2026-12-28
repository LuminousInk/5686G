class_name BuildGhost
extends Node3D

# The translucent piece in hand and the outline on the piece in view.
const GOOD := Color(.42,1,.62,.42)
const BAD := Color(1,.26,.2,.42)
var yard
var id := ""
var goal := Transform3D.IDENTITY
var turn := 0.0
var tint := StandardMaterial3D.new()
var wash := StandardMaterial3D.new()
var line := StandardMaterial3D.new()
var marked


func _ready() -> void:
	hide()
	tint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	tint.albedo_color = GOOD
	tint.emission_enabled = true
	tint.emission_energy_multiplier = .35
	tint.roughness = .9
	line.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	line.albedo_color = HudArt.INK
	wash.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	wash.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	wash.albedo_color = Color(HudArt.INK,.06)


func show_piece(next: String) -> void:
	if next==id:
		return
	for child in get_children():
		if child is not AudioStreamPlayer:
			remove_child(child)
			child.queue_free()
	id = next
	hide()
	var visual := Visuals.pivot(self,"VisualRoot")
	yard.skin.dress(visual,id)
	for mesh: MeshInstance3D in visual.find_children("*","MeshInstance3D",true,false):
		mesh.material_override = tint
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func aim(at: Vector3, degrees: float, good: bool) -> void:
	goal.origin = at
	turn = deg_to_rad(degrees)
	tint.albedo_color = GOOD if good else BAD
	tint.emission = Color(tint.albedo_color,1)
	if not visible:
		position = at
		rotation.y = turn
		show()


func clear() -> void:
	hide()
	mark(null)


func mark(body) -> void:
	if is_instance_valid(marked) and marked==body:
		return
	if is_instance_valid(marked):
		skin(marked,null)
		if marked.has_node("Outline"):
			marked.get_node("Outline").free()
	marked = body
	if body:
		skin(body,wash)
		outline(body)


# Twelve amber edges around the piece in view.
func outline(body: Node3D) -> void:
	var box := AABB()
	for part in BuildBook.parts(body.get_meta("piece")):
		var piece := AABB(part[0]-part[1]*.5,part[1])
		box = piece if box.size==Vector3.ZERO else box.merge(piece)
	box = box.grow(.03)
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for axis in 3:
		for i in 4:
			var at := box.position
			at[(axis+1)%3] += box.size[(axis+1)%3]*(i&1)
			at[(axis+2)%3] += box.size[(axis+2)%3]*(i>>1)
			at[axis] += box.size[axis]*.5
			var bar := BoxMesh.new()
			bar.size = Vector3(.022,.022,.022)
			bar.size[axis] = box.size[axis]+.022
			tool.append_from(bar,0,Transform3D(Basis.IDENTITY,at))
	var frame := MeshInstance3D.new()
	frame.name = "Outline"
	frame.mesh = tool.commit()
	frame.material_override = line
	frame.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	body.add_child(frame)


func skin(body: Node3D, material: Material) -> void:
	for mesh: MeshInstance3D in body.get_node("VisualRoot").find_children("*","MeshInstance3D",true,false):
		mesh.material_overlay = material


# Ease between solved positions so a snap glides instead of jumping.
func _process(delta: float) -> void:
	if not visible:
		return
	var share := 1-exp(-24*delta)
	position = position.lerp(goal.origin,share)
	rotation.y = lerp_angle(rotation.y,turn,share)
