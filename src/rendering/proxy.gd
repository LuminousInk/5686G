extends Node3D

# Y is height above the sole. Limb pivots are the proximal joints.
func _ready() -> void:
	name = "LightProbeDummy"
	var waist := joint(self, "Pelvis", Vector3(0,.94,0))
	part(waist, Vector3.ZERO, Vector3(.33,.23,.23))
	var chest := joint(waist, "Spine", Vector3(0,.12,0))
	part(chest, Vector3(0,.195,0), Vector3(.416,.45,.26))
	part(chest, Vector3(0,.438,0), Vector3(.14,.14,.14), true)
	var neck := joint(chest, "Neck", Vector3(0,.48,0))
	part(neck, Vector3(0,.13,0), Vector3(.195,.26,.222))
	for side in [-1,1]:
		var suffix := "L" if side < 0 else "R"
		var hip := joint(waist, "Hip"+suffix, Vector3(.097*side,-.01,0))
		part(hip, Vector3(0,-.2,0), Vector3(.154,.44,.17))
		var knee := joint(hip, "Knee"+suffix, Vector3(0,-.425,0))
		part(knee, Vector3.ZERO, Vector3(.124,.124,.124), true)
		part(knee, Vector3(0,-.207,0), Vector3(.123,.39,.133))
		part(knee, Vector3(0,-.44,.042), Vector3(.139,.13,.251), false, true)
		var shoulder := joint(chest, "Shoulder"+suffix, Vector3(side*.225,.325,0))
		shoulder.rotation.z = side*.12
		part(shoulder, Vector3.ZERO, Vector3(.14,.14,.14), true)
		part(shoulder, Vector3(0,-.15,0), Vector3(.13,.327,.13))
		var elbow := joint(shoulder, "Elbow"+suffix, Vector3(0,-.31,0))
		elbow.rotation.x = -.25
		part(elbow, Vector3.ZERO, Vector3(.105,.105,.105), true)
		part(elbow, Vector3(0,-.15,0), Vector3(.113,.275,.105))
		part(elbow, Vector3(0,-.345,0), Vector3(.085,.155,.099))


func joint(parent: Node3D, label: String, offset: Vector3) -> Node3D:
	var pivot := Node3D.new()
	pivot.name = label
	pivot.position = offset
	parent.add_child(pivot)
	return pivot


func part(parent: Node3D, offset: Vector3, size: Vector3, dark := false, boot := false) -> void:
	var body := MeshInstance3D.new()
	var mesh := SphereMesh.new()
	mesh.radial_segments = 20
	mesh.rings = 10
	body.mesh = mesh
	body.scale = size
	if boot:
		var sole := BoxMesh.new()
		sole.size = size
		body.mesh = sole
		body.scale = Vector3.ONE
	body.position = offset
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color("575856") if dark else Color("c2c2be")
	mat.resource_name = "Dummy"
	body.material_override = mat
	parent.add_child(body)
