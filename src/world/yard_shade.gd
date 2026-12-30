class_name YardShade
extends RefCounted

# Freight throws its shadow from a dozen plain blocks instead of twenty thousand triangles in every shadow split.
const CAR := [[Vector3(0,2.33,0),Vector3(6.1,2.5,2.32)],[Vector3(0,.93,0),Vector3(6.6,.3,1.9)],[Vector3(-2.2,.42,0),Vector3(1.35,.6,1.5)],[Vector3(2.2,.42,0),Vector3(1.35,.6,1.5)]]
const TANK := [[Vector3(0,2.15,0),Vector3(5.7,1.3,2.06)],[Vector3(0,2.2,0),Vector3(5.4,1.95,1.3)],[Vector3(0,3.3,0),Vector3(.85,.55,.85)],[Vector3(0,.95,0),Vector3(6.6,.3,1.9)],[Vector3(-2.2,.42,0),Vector3(1.35,.6,1.5)],[Vector3(2.2,.42,0),Vector3(1.35,.6,1.5)]]
const LONG := [[Vector3(0,2.3,0),Vector3(13.4,2.6,2.3)],[Vector3(0,.95,0),Vector3(13.6,.4,1.9)],[Vector3(-4.7,.45,0),Vector3(2.4,.7,1.6)],[Vector3(4.7,.45,0),Vector3(2.4,.7,1.6)]]
const TANKER := [[Vector3(0,2.3,0),Vector3(12.3,1.4,2.2)],[Vector3(0,2.3,0),Vector3(12.1,2.2,1.4)],[Vector3(0,3.6,0),Vector3(1.2,.5,1.2)],[Vector3(0,1.0,0),Vector3(13.4,.4,2.4)],[Vector3(-4.7,.45,0),Vector3(2.4,.7,1.6)],[Vector3(4.7,.45,0),Vector3(2.4,.7,1.6)]]
const FLAT := [[Vector3(0,1.05,0),Vector3(13.3,.3,2.3)],[Vector3(-4.7,.45,0),Vector3(2.4,.7,1.6)],[Vector3(4.7,.45,0),Vector3(2.4,.7,1.6)]]
const LOADED := [[Vector3(0,1.05,0),Vector3(13.3,.3,2.3)],[Vector3(-3.5,1.75,0),Vector3(5,1.1,1.8)],[Vector3(3.2,1.6,0),Vector3(5.6,.8,1.7)],[Vector3(-4.7,.45,0),Vector3(2.4,.7,1.6)],[Vector3(4.7,.45,0),Vector3(2.4,.7,1.6)]]
const BOX := [[Vector3(0,1.27,0),Vector3(5.98,2.5,2.27)]]
static var shapes := {}


static func simplify(model: Node3D, id: String) -> void:
	var rows: Array = BOX if id.begins_with("container") else LONG if id.contains("railcar") else TANKER if id.begins_with("tanker") else LOADED if id.begins_with("flatcar_load") else FLAT if id.begins_with("flatcar") else TANK if id.begins_with("tankcar") else CAR
	if id=="boxcar_gate" or model==null or model is MeshInstance3D:
		return
	if not shapes.has(rows):
		var tool := SurfaceTool.new()
		tool.begin(Mesh.PRIMITIVE_TRIANGLES)
		for row in rows:
			var box := BoxMesh.new()
			box.size = row[1]
			tool.append_from(box,0,Transform3D(Basis(),row[0]))
		shapes[rows] = tool.commit()
	for part in model.find_children("*","GeometryInstance3D",true,false):
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var cast := MeshInstance3D.new()
	cast.name = "Shade"
	cast.mesh = shapes[rows]
	cast.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	cast.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	model.add_child(cast)
