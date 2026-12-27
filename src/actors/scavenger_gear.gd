extends Node3D

# A scavenger's webbing moves in the local space of the upper chest. Pieces
# on the straps are decorative and never become additional loot or hitboxes.
const Stock = preload("res://world/model_stock.gd")
const Kit = preload("res://world/civic.gd")
const PAINT := ["ac4a2d","436971","b68c45"]
const DARK := "413730"
const LEATHER := "735539"
const BUCKLE := "a69470"
var kit := Kit.new()
var chest: int
var bind := Vector3.ZERO
var rest := Basis.IDENTITY


func dress(suit: Skeleton3D,at: Transform3D,index: int,style: int) -> void:
	chest = index
	var origin := at*suit.get_bone_global_pose(chest)
	bind = origin.origin
	rest = origin.basis.orthonormalized()
	if style!=1:
		var pack := Stock.place(self,65,Vector3(0.,1.025,-.288),PI,.541 if style==2 else .461,62.)
		if pack:
			pack.remove_from_group(&"field_model")
		for sign_x: float in [-1.,1.]:
			shoulder(sign_x)
		if style==2:
			kit.place("steel",Vector3(.091,1.391,.122),Vector3(.084,.148,.053),DARK,
				Basis(Vector3.BACK,-.24))
			kit.place("drum",Vector3(.124,1.501,.09),Vector3(.007,.167,.007),"212220",Basis(Vector3.BACK,-.24))
			kit.place("steel",Vector3(.096,1.406,.152),Vector3(.062,.018,.006),"db9935")
	if style!=2:
		bandolier(1. if style==0 else -1.)
	for n in 4:
		var size := .319-n*.024
		var tone: String = PAINT[style] if n!=2 else DARK
		kit.place("drum",Vector3(0.,1.453+n*.022,-.051),Vector3(size,.037,size*.919),
			tone,Basis(Vector3.RIGHT,.18)*Basis(Vector3.BACK,sin(n*2.)*.12))
	# The shared textured metal uses local UVs and follows the moving rig.
	preload("res://vehicles/coachwork.gd").publish(kit,self)
	kit = null


func follow(suit: Skeleton3D,at: Transform3D) -> void:
	var now := at*suit.get_bone_global_pose(chest)
	var direction := now.basis.orthonormalized()*rest.transposed()
	transform = Transform3D(direction,now.origin-direction*bind)


func strap(a: Vector3,b: Vector3,width: float,paint: String) -> void:
	var axis := b-a
	kit.place("steel",(a+b)*.5,Vector3(width,axis.length()+.017,.018),paint,
		Basis(Quaternion(Vector3.UP,axis.normalized())))


func shoulder(side: float) -> void:
	var x := side*.118
	var line := [Vector3(x,1.422,-.204),Vector3(x,1.493,-.123),
		Vector3(x,1.497,-.041),Vector3(x,1.462,.039),
		Vector3(x*.79,1.384,.131),Vector3(x*.81,1.329,.146),
		Vector3(x,1.227,.066),Vector3(x*1.12,1.162,-.037)]
	for i in range(1,line.size()):
		strap(line[i],line[i-1],.043,LEATHER)
	kit.place("steel",Vector3(x*.82,1.346,.151),Vector3(.059,.027,.022),BUCKLE)
	kit.place("steel",Vector3(x*.82,1.346,.165),Vector3(.035,.017,.009),DARK)


func bandolier(side: float) -> void:
	var cross := [Vector3(-side*.145,1.049,.012),Vector3(-side*.085,1.125,.099),
		Vector3(-side*.041,1.2,.131),Vector3(side*.061,1.347,.161),
		Vector3(side*.112,1.436,.093),Vector3(side*.148,1.493,-.043),
		Vector3(side*.137,1.45,-.142),Vector3(side*.042,1.304,-.156),
		Vector3(-side*.098,1.079,-.11),Vector3(-side*.145,1.049,.012)]
	for i in range(1,cross.size()):
		strap(cross[i-1],cross[i],.064,DARK)
	var turn := Basis(Vector3.BACK,side*.95)
	for i in 6:
		var p: Vector3 = cross[2].lerp(cross[3],float(i)/6.)+Vector3(0.,.005,.016)
		kit.place("drum",p,Vector3(.016,.069,.016),BUCKLE,turn)
		kit.place("drum",p+turn.y*.027,Vector3(.019,.015,.019),"945733",turn)
		kit.place("drum",p-turn.y*.021,Vector3(.019,.024,.019),LEATHER,turn)
