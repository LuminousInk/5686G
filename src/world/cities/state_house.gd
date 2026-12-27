extends RefCounted

# The owner pack contains one intact model, while the procedural composition
# occupies ten slots. Keep every address for streaming, save data and labels.
const Parts = preload("res://world/cities/city_parts.gd")
const Facade = preload("res://world/cities/frontage.gd")
const Post = preload("res://world/cities/ranger_post.gd")
const Civic = preload("res://world/civic.gd")
const PATH := "res://texas_ruins/texas-state-capitol-1k/model.glb"
const ANCHOR := "capitol_dome_00"
const GROUP := [ANCHOR,"capitol_wing_01","capitol_wing_03","capitol_column_05",
	"capitol_column_06","capitol_column_07","capitol_column_08","capitol_column_09",
	"capitol_column_10","capitol_column_11"]
const SCALE := .2923042522
# The cook has already centred the source at its lowest point. South faces
# the public steps on Congress. The pad is level at -7 m across both wings.
const OFFSET := Vector3(0.,0.,4.047)
static var shape: ConcavePolygonShape3D


static func install(item: Dictionary,body: StaticBody3D,visual: Node3D) -> bool:
	if item.id not in GROUP or not Parts.ready():
		return false
	var mesh := Parts.acquire("legislature")
	if not mesh or not mesh.get_aabb().size.is_equal_approx(Vector3(176.94284,87.86514,84.48046)):
		return false
	var pose := Transform3D(Basis.IDENTITY.scaled(Vector3.ONE*SCALE),OFFSET)
	if not shape:
		var faces := mesh.get_faces()
		if faces.size()!=3231*3:
			return false
		shape = ConcavePolygonShape3D.new()
		shape.backface_collision = true
		shape.set_faces(pose*faces)
	body.set_meta("assembly_owner",ANCHOR)
	if item.id==ANCHOR:
		var home := MeshInstance3D.new()
		home.name = "TexasStateCapitol"
		home.mesh = mesh
		home.transform = pose
		home.visibility_range_end = 1120.
		home.visibility_range_end_margin = 36.
		Post.facade(home)
		visual.add_child(home)
		var hit := CollisionShape3D.new()
		hit.name = "CapitolFootprint"
		hit.shape = shape
		body.add_child(hit)
		var park := Civic.new()
		Facade.new().detail(park,"capitol_dome")
		Post.insignia(park,visual)
		park.publish(visual,"capitol_dome",Vector3.ONE)
	return true
