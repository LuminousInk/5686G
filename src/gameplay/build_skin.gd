extends RefCounted

# How a piece looks: its authored model, plain blocks when the art is missing, and lighter stand-ins for phones.
const TINT := {"structure":Color("7a5a40"),"defense":Color("86563e"),"power":Color("526062"),"comfort":Color("6d6247")}
const QUILTS := ["wall","wall_b","wall_c"]
const SMALL := ["bed","water_pump","campfire","crate_box"]
const FAR := 18.0
# Both show for this short stretch. A margin instead would leave a gap when a piece first appears inside it.
const LAP := .1
const GONE := 45.0
# A shadow stand-in sits just inside the surface it speaks for, so it never shades that surface itself.
const TUCK := {"roof":Vector3(.99,.88,.99),"foundation":Vector3(.99,.98,.99),"corrugated_wall":Vector3(1,1,.7)}
var yard
var metal: Material


func _init(owner) -> void:
	yard = owner
	var path: String = yard.game.data("assets/archive_manifest").slots.metal.local_path
	if ResourceLoader.exists(path,"Material"):
		metal = load(path)


static func model(id: String) -> String:
	return "res://archive/build/%s.gltf" % id


# Neighbouring walls take turns at three patchworks, always the same one in the same place.
static func quilt(id: String, at: Vector3) -> String:
	if id!="wall" or not at.is_finite():
		return id
	var pick: String = QUILTS[posmod(roundi(at.x)+roundi(at.z)*2+roundi(at.y/2.6),3)]
	return pick if ResourceLoader.exists(model(pick),"PackedScene") else id


# Without a place it is the piece in hand: one plain model with no stand-ins.
func dress(visual: Node3D, id: String, at := Vector3.INF) -> void:
	if BuildKits.has(id):
		for row in BuildKits.rows(id,Vector3.ZERO,0):
			var part := Visuals.pivot(visual,"Part",row[1])
			part.rotation.y = deg_to_rad(row[2])
			dress(part,row[0])
		return
	var turret := id == "auto_turret"
	var pivots := ["YawPivot","PitchPivot"] if turret else []
	var look := quilt(id,at)
	for path in [model(look),yard.specs[id].mesh_path]:
		if ResourceLoader.exists(path,"PackedScene") and load(path) is PackedScene and Visuals.mount(visual,{"mesh_path":path},pivots):
			if at.is_finite() and Picture.simple():
				thin(visual,id,look)
			return
	var tint: Color = TINT[yard.specs[id].category]
	for part in BuildBook.parts(id):
		block(visual,part[1],part[0],tint)
	if turret:
		var yaw := Visuals.pivot(visual,"YawPivot",Vector3.UP*(BuildBook.SIZE[id].y+.18))
		var pitch := Visuals.pivot(yaw,"PitchPivot")
		block(yaw,Vector3(.53,.36,.6),Vector3.ZERO,Color("be812e"))
		block(pitch,Vector3(.13,.13,.8),Vector3(0,0,-.55),Color("282827"))


func block(parent: Node3D, size: Vector3, offset: Vector3, color: Color) -> void:
	var mesh := MeshInstance3D.new()
	mesh.mesh = BoxMesh.new()
	mesh.mesh.size = size
	mesh.position = offset
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mesh.material_override = metal if metal else mat
	parent.add_child(mesh)


# Phones: coarser distant shapes, a flat model past FAR, and that same flat model as the shadow close by.
func thin(visual: Node3D, id: String, look: String) -> void:
	var near := visual.find_children("*","MeshInstance3D",true,false)
	for mesh: MeshInstance3D in near:
		mesh.lod_bias = .5
		if id in SMALL:
			mesh.visibility_range_end = GONE
	var path := model(look+"_far")
	if not ResourceLoader.exists(path,"PackedScene") or not load(path) is PackedScene:
		return
	var far := Visuals.mount(visual,{"mesh_path":path})
	var shade := Visuals.mount(visual,{"mesh_path":path})
	if not far or not shade:
		return
	shade.scale = TUCK.get(id,Vector3(1,1,.6))
	for mesh: MeshInstance3D in near:
		mesh.visibility_range_end = FAR+LAP
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for mesh: MeshInstance3D in far.find_children("*","MeshInstance3D",true,false):
		mesh.visibility_range_begin = FAR
	for mesh: MeshInstance3D in shade.find_children("*","MeshInstance3D",true,false):
		mesh.visibility_range_end = FAR+LAP
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
