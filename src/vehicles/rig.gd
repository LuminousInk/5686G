class_name VehicleRig
extends RefCounted

const STEEL := Color("464748")


static func block(parent: Node3D, size: Vector3, offset: Vector3, color: Color) -> void:
	var mesh := MeshInstance3D.new()
	mesh.mesh = BoxMesh.new()
	mesh.mesh.size = size
	mesh.position = offset
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mesh.material_override = mat
	parent.add_child(mesh)


static func tire() -> MeshInstance3D:
	var mesh := MeshInstance3D.new()
	var rubber := CylinderMesh.new()
	rubber.top_radius = .43
	rubber.bottom_radius = .43
	rubber.height = .31
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color("242325")
	rubber.material = mat
	mesh.mesh = rubber
	mesh.rotation.z = PI/2
	return mesh


# Draw one mount at its socket. The draw callback keeps the player's yard material.
static func mount(socket: Node3D, slot: String, id: String, mod: Dictionary, draw: Callable) -> void:
	if Visuals.mount(socket,mod):
		return
	match slot:
		"chassis_armor":
			for x in [-.92,.92]:
				draw.call(socket,Vector3(.12,.65,3.74),Vector3.RIGHT*x,STEEL)
		"bumper_mount":
			draw.call(socket,Vector3(1.99,.45,.18),Vector3.ZERO,STEEL)
			for i in range(-3,4):
				draw.call(socket,Vector3(.09,.09,.47),Vector3(i*.27,0,.24),Color("8b5531"))
		_:
			var count := 1
			if id=="rocket_pod":
				count = 4
			elif id in ["auto_turret","twin_smg"]:
				count = 2
			draw.call(socket,Vector3(.6,.32,.49),Vector3.ZERO,STEEL)
			for i in count:
				var size := .16 if count==4 else .085
				draw.call(socket,Vector3(size,size,1.1),Vector3((i-(count-1)*.5)*.22,0,.46),Color("292629"))


# Primitive stand-in for a missing vehicle GLB. Wheels rest at y 0 and the hood faces +Z.
static func hull(visual: Node3D) -> void:
	block(visual,Vector3(1.8,.6,3.8),Vector3(0,.85,0),Color("4d5a30"))
	block(visual,Vector3(1.63,.7,1.75),Vector3(0,1.46,-.26),Color("33392c"))
	block(visual,Vector3(1.76,.12,1.98),Vector3(0,1.83,-.26),Color("6e2f22"))
	for x in [-.93,.93]:
		for z in [-1.28,1.28]:
			var wheel := tire()
			wheel.position = Vector3(x,.43,z)
			visual.add_child(wheel)


# Fit Gate 5 mounts to a hostile hull, imported or primitive.
static func fit(visual: Node3D, mods: Dictionary, fitted: Array) -> void:
	const SOCKETS := {"roof_mount":Vector3(0,2.08,0),"hood_mount":Vector3(0,1.27,1.4),
		"bumper_mount":Vector3(0,.69,2),"chassis_armor":Vector3(0,.88,0)}
	for id in fitted:
		var slot: String = mods[id].slot
		var socket := Visuals.pivot(visual,slot.to_pascal_case(),SOCKETS[slot])
		mount(socket,slot,id,mods[id],block)
