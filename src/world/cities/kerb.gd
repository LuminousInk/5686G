extends RefCounted

# Curbside objects live in the same district tile as their lot. The placement
# frame follows the surveyed block. A wheel or support is never placed using
# the elevation of a different building farther up the street.
const Parts = preload("res://world/cities/city_parts.gd")
const TRASH := ["barrels","oil_drums","pallets","paint_tins","cans","skip","bin","cistern"]
const WIDTH := {"skip":2.3,"bin":2.22,"pallets":1.81,"paint_tins":.47,"oil_drums":1.61,
	"cans":1.08,"cistern":1.39,"roadster":5.22,"hauler":5.5,"cycle":.84,"transformer":1.27,
	"outfitter":2.76,"dispenser":1.008,"scrap_tiles":3.72,"slabs_west":7.43,"slabs_east":6.52}
const SEATED := ["roadster","hauler","cycle","crawler","cistern","outfitter","skip","pallets",
	"scrap_tiles","slabs_east","slabs_west","wire","hoarding","stockade","railing","corral","palisade"]
const BOARDS := ["stockade","hoarding","palisade","corral","railing","wire","separator"]


# Fit two gradients through opposing wheel or footing pairs. Preserve a
# uniform model scale and use the same basis for the mesh and Jolt hull.
func settle(spin: Basis,pos: Vector3,span: Vector3,key: String) -> Transform3D:
	var gradient := Vector3.ZERO
	var floor_y := 0.
	for dir: Vector3 in [spin.x*maxf(.24,span.x*.365),spin.z*maxf(.24,span.z*.365)]:
		var a: float = survey.grade(job,pos+dir)
		var b: float = survey.grade(job,pos-dir)
		floor_y += (a+b)*.25
		gradient += dir*(a-b)/maxf(.001,2.*dir.length_squared())
	var limit := .23 if key in ["cistern","outfitter","cycle"] else .52
	var up := (Vector3.UP-gradient.limit_length(limit)).normalized()
	pos.y += minf(.069,floor_y-survey.grade(job,pos))
	return Transform3D(Basis(Quaternion(Vector3.UP,up))*spin,pos)


func drop(key: String,offset: Vector3,turn: float,scale_by: float,solid := false) -> void:
	var dims := Parts.dimensions(key)
	if dims.x<=0.:
		return
	var k := scale_by
	if WIDTH.has(key):
		k *= float(WIDTH[key])/dims.x
	var pos := pivot+bearing*offset
	pos.y = survey.grade(job,pos)+offset.y
	var spin := bearing*Basis(Vector3.UP,turn)
	var tint := Color(.76,.72,.68).lerp(Color(.92,.87,.81),rng.randf())
	if key.begins_with("scree_"):
		tint = Color(.56,.46,.39)
	if key=="lamp_7":
		pos.y -= 1.07
	elif key.begins_with("lamp_"):
		pos.y -= .36
	elif key=="lookout":
		pos.y -= .58
	var pose := Transform3D(spin,pos)
	if key in SEATED or key.begins_with("scree_"):
		pose = settle(spin,pos,dims*k,key)
	pose.basis = pose.basis.scaled_local(Vector3.ONE*k)
	Parts.add(job,key,pose,tint,solid)


var survey
var job: Dictionary
var pivot: Vector3
var bearing: Basis
var rng := RandomNumberGenerator.new()


func scatter(source,host,work: Dictionary,id: String,lot: Array,installed: bool) -> void:
	if not source.available:
		return
	survey = source
	job = work
	pivot = host.pivot
	bearing = host.bearing
	var n: int = lot[3]
	rng.seed = n*37+439
	var at: Vector2i = lot[0]
	var span: Vector3 = lot[2]
	var corner: bool = source.CORNERS.has(at)
	var x := span.x*.5
	var z := span.z*.5
	var sign_x := -1. if n&4 else 1.
	var sign_z := -1. if n&64 else 1.
	var edge := (z+1.53)*sign_z
	if installed or corner or n%5==3:
		var q := Vector3(sign_x*(x-1.44),-.077,edge)
		var cargo: String = TRASH[(n>>5)%TRASH.size()]
		if n%13==4 or (corner and id=="waco"):
			cargo = "outfitter"
		drop(cargo,q,rng.randf_range(-.2,.3),rng.randf_range(.86,1.14))
		if corner or (n>>15)%3==1:
			drop(BOARDS[(n>>9)%BOARDS.size()],Vector3(-x*sign_x*.67,-.14,-edge),
				rng.randf_range(-.21,.13),.93)
	if lot[4] and (corner or (n>>12)%5!=0):
		var k := 1+(n>>17)%8
		var turn := rng.randf_range(-.47,.47)+PI*.5
		var p := Vector3(sign_x*x*.43,-.227,-edge)
		drop("scree_%02d"%k,p,turn,rng.randf_range(.75,1.17))
		if k<=2 and installed:
			drop("sheet",p+Vector3(1.06,-.07,-.78),turn-.43,.62)
	if corner or (n>>4)%10<3:
		var post := Vector3(-sign_x*(x-.34),-.14,edge+.17*sign_z)
		drop("lamp_%d"%(5+(n>>21)%4) if n%6 else "junction",post,PI if sign_z<0. else 0.,1.)
	if installed and n%19==1:
		drop("canopy",Vector3(sign_x*(x+1.18),-.13,-sign_z*.14),0.,1.)
	if id=="waco" and n%59==1 or id=="antone" and n%107==6:
		drop("lookout",Vector3(-sign_x*(x+.91),0.,-sign_z*(z+.7)),.06,1.09,true)
	if installed and (n>>16)%31==2:
		drop("transformer",Vector3(-sign_x*(x+.56),-.3,-sign_z*(z+.3)),PI*.5,1.)
	if corner or (n>>8)%23==4:
		var wheel := Vector3(-sign_x*(x+2.32),-.10,sign_z*.23*z)
		var choice := (n>>15)%9
		var key := "roadster"
		if choice==3 or choice==4:
			key = "cycle"
		elif choice==5:
			key = "hauler"
		elif choice==6 and id=="dfw":
			key = "crawler"
		var angle := rng.randf_range(-.28,.28)
		if key in ["roadster","hauler"]:
			angle += PI*.5
		drop(key,wheel,angle,.96,true)
	if installed and (n%24==4 or (corner and id in ["austin","antone"])):
		var machine := Vector3(-sign_x*(x*.52),-.052,edge-.86*sign_z)
		drop("dispenser",machine,sign_z*PI*.5+.08,.98,true)
	if lot[4] and not installed and (n>>9)%3!=0:
		# Place the broken beam pile on the collapsed half of the footprint.
		var wall_z := 1. if n&16 else -1.
		var bay := Vector3(sign_x*1.3,-.48,wall_z*(z*.29))
		var heap := "slabs_east" if n&128 else "slabs_west"
		drop(heap,bay,rng.randf_range(-.26,.22),.91,true)
	if lot[4] and ((corner and at==Vector2i(-1033,-6342)) or (not corner and (n>>11)%17==4)):
		drop("scrap_tiles",Vector3(sign_x*(x+1.14),-.165,sign_z*z*.49),.11*(n%7),.9)
	job = {}
	survey = null
