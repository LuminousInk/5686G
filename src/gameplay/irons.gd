class_name Irons
extends Node3D

# Flip-up rear peep and a front post whose tip rests on the middle of the aimed view.
# Height of the sight line above the weapon origin; Viewmodel.ADS lowers the weapon by the same amount.
const SIGHT := .181
const TOP := .144
var leaf := Node3D.new()


func _init() -> void:
	name = "Irons"
	leaf.position = Vector3(0,TOP,-.03)
	leaf.rotation.x = -1.5
	add_child(leaf)
	var steel := StandardMaterial3D.new()
	steel.albedo_color = Color("2b2926")
	steel.metallic = .55
	steel.roughness = .6
	HeldHands.worn(steel,Vector3.ONE*9)
	var ring := TorusMesh.new()
	ring.inner_radius = .0142
	ring.outer_radius = .0164
	ring.rings = 40
	ring.ring_segments = 10
	var foot := SIGHT-.0155-TOP
	part(leaf,slab(.006,foot,.0045),Vector3(0,foot*.5,0),steel)
	part(leaf,ring,Vector3(0,SIGHT-TOP,0),steel).rotation.x = PI/2
	# The feet sink a little into the receiver.
	part(self,slab(.022,.006,.030),Vector3(0,.1425,-.03),steel)
	part(self,slab(.026,.007,.034),Vector3(0,.142,-.505),steel)
	part(self,slab(.0036,SIGHT-.143,.005),Vector3(0,(SIGHT+.143)*.5,-.505),steel)
	part(self,slab(.0034,.0046,.0006),Vector3(0,SIGHT-.0024,-.5022),Viewmodel.light_paint(HudArt.INK,1.7))
	for side in [-1,1]:
		part(self,slab(.0026,.034,.018),Vector3(.0145*side,.160,-.505),steel)


func part(on: Node3D, mesh: Mesh, at: Vector3, paint: Material) -> MeshInstance3D:
	var piece := MeshInstance3D.new()
	piece.mesh = mesh
	piece.material_override = paint
	piece.position = at
	on.add_child(piece)
	return piece


static func slab(x: float, y: float, z: float) -> BoxMesh:
	var box := BoxMesh.new()
	box.size = Vector3(x,y,z)
	return box
