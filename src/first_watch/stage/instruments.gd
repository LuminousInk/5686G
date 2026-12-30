extends Node3D

# Local to the cot. Everything stays under an operating drape except a
# thumb-sized opening in the gauze, the forceps tips and the three sutures.
const Kit = preload("res://first_watch/stage/hardware.gd")
const SITE := Vector3(.568,.834,-.743)
const REST := Vector3(.251,.86,-.256)
const TARNISH := "815539"
const NEEDLE := "ced9d9"
var k: Kit
var patient: Node3D
var field: Node3D
var mark: MeshInstance3D
var slug: Node3D
var clamp_tool: Node3D
var pad: Node3D
var point: Node3D
var jaws := []
var lines := []
var stitches := []
var tape: Node3D
var torso: Node3D


func lay(kit: Kit) -> void:
	k = kit
	patient = k.pivot(self,"Blanket")
	torso = k.pivot(patient,"Chest")
	k.block(torso,Vector3(.659,.688,-.677),Vector3(.399,.241,.704),"7b8065",0,.105)
	k.block(torso,Vector3(.665,.671,-.241),Vector3(.364,.198,.422),"70584b",0,.086)
	for side in [-1.,1.]:
		var leg := Vector3(.668+side*.106,.655,-.174)
		k.tube(patient,leg,leg+Vector3(0,-.032,.879),.104,k.OVERALL,.0,.78)
		var boot := k.block(patient,leg+Vector3(0,.026,.874),Vector3(.129,.241,.276),k.LEATHER,0,.056)
		boot.rotation.z = -.25*side
		var shoulder := Vector3(.651+.211*side,.718,-.942)
		k.tube(torso,shoulder,shoulder+Vector3(.087*side,-.095,.416),.101,"7e674c",0,.7)
		k.tube(torso,shoulder+Vector3(.087*side,-.095,.399),shoulder+Vector3(.066*side,-.084,.684),.064,"847557",0,.8)
	k.block(torso,Vector3(.673,.775,-.331),Vector3(.461,.034,.183),"b1a992",0,.016)
	k.block(torso,Vector3(.657,.775,-.646),Vector3(.424,.081,.558),"638780",0,.038)
	k.tube(torso,Vector3(.872,.799,-.96),Vector3(.854,.816,-.271),.024,"5b8073")
	field = k.pivot(torso,"Drape",SITE)
	k.block(field,Vector3(0,-.011,0),Vector3(.228,.022,.19),"e3d5af",0,.01)
	k.block(field,Vector3(.052,-.012,.084),Vector3(.242,.017,.063),"f1dfbb",0,.008).rotation.y=.123
	k.block(field,Vector3(0,.001,0),Vector3(.126,.004,.112),"af7553",0,.0016)
	for side in [-1.,1.]:
		k.block(field,Vector3(0,.004,side*.069),Vector3(.209,.011,.054),"d9cbab",0,.004)
		k.block(field,Vector3(.072*side,.004,0),Vector3(.054,.011,.131),"e5d6ab",0,.004)
	mark = k.ball(field,Vector3(0,.003,0),Vector3(.016,.004,.071),"69352c")
	tape = k.pivot(field,"Bandage",Vector3(0,.018,0))
	k.block(tape,Vector3.ZERO,Vector3(.188,.024,.131),"eae0c2",0,.011)
	for side in [-1.,1.]:
		k.block(tape,Vector3(.067*side,.012,0),Vector3(.039,.004,.19),"cbb78f").rotation.y=.14*side
	pad = k.pivot(self,"Swab")
	k.block(pad,Vector3.ZERO,Vector3(.084,.031,.059),"eee3c3",0,.015)
	k.block(pad,Vector3(.003,.012,.006),Vector3(.071,.021,.064),"ecdebc",0,.008).rotation.y=-.24
	slug = k.pivot(self,"Slug")
	k.tube(slug,Vector3(0,-.018,0),Vector3(0,.01,0),.009,"a6764c",.74,1.18)
	k.ball(slug,Vector3(0,-.017,0),Vector3(.018,.025,.018),"8e6648",.69)
	k.tube(slug,Vector3.UP*.005,Vector3.UP*.011,.0118,"d39f5b",.64,.93)
	_forceps()
	_thread()


func _forceps() -> void:
	clamp_tool = k.pivot(self,"Forceps")
	for side in [-1.,1.]:
		var pivot := k.pivot(clamp_tool,"Jaw",Vector3.UP*.078)
		k.tube(pivot,Vector3(.006*side,-.078,0),Vector3(.002*side,0,.0035*side),.004,NEEDLE,.88,1.17)
		k.tube(pivot,Vector3(0,0,.0035*side),Vector3(-.022*side,.106,0),.005,NEEDLE,.86,.74)
		k.tube(pivot,Vector3(.006*side,-.079,0),Vector3(.009*side,-.058,0),.004,k.STEEL,.64,1.11)
		var circle := TorusMesh.new()
		circle.inner_radius = .014
		circle.outer_radius = .018
		circle.rings = 20
		circle.ring_segments = 8
		k.mount(pivot,circle,Vector3(-.025*side,.121,0),k.finish(NEEDLE,.83)).rotation.x = PI/2
		jaws.append(pivot)
	k.tube(clamp_tool,Vector3(0,.078,-.008),Vector3(0,.078,.008),.006,k.COPPER,.74)


func _thread() -> void:
	point = k.pivot(self,"Needle")
	for i in 11:
		var radius := .021
		var first := PI*i/11.
		var last := PI*(i+1.)/11.
		var a := Vector3(1.-cos(first),sin(first),0)*radius
		var b := Vector3(1.-cos(last),sin(last),0)*radius
		k.tube(point,a,b,.00141,NEEDLE,.91)
	k.tube(point,Vector3(.041,0,0),Vector3(.09,.029,.027),.0033,k.STEEL,.79)
	for i in 11:
		lines.append(k.tube(self,Vector3.ZERO,Vector3.UP,.00094,"30201e"))
	for i in 3:
		var s := k.pivot(field,"Stitch",Vector3(0,.009,.021*(i-1)))
		k.tube(s,Vector3(-.015,0,-.004),Vector3(.016,0,.003),.00139,"3a211d")
		k.tube(s,Vector3(-.014,.001,.004),Vector3(.015,.001,-.004),.00119,"3a211d")
		k.ball(s,Vector3(.012,.002,0),Vector3(.007,.006,.006),"3a211d")
		stitches.append(s)


func seize(tip: Vector3, axis: Vector3, spread: float) -> Vector3:
	var normal := axis.normalized()
	var sideways := normal.cross(Vector3.FORWARD).normalized().rotated(normal,.94)
	clamp_tool.transform = Transform3D(Basis(sideways,normal,sideways.cross(normal)),tip)
	jaws[0].rotation.z = -.109*spread
	jaws[1].rotation.z = .109*spread
	return tip+normal*.199+Vector3(.014,.017,.011)


func sew(from: Vector3, to: Vector3, tension: float) -> void:
	var start := from
	for i in lines.size():
		var t := (i+1.)/lines.size()
		var spin := sin(t*PI)
		var next := from.lerp(to,t)+Vector3(.033*(1.-tension),.021-.04*tension,.021)*spin
		var d := next-start
		var piece: Node3D = lines[i]
		piece.visible = d.length_squared()>.0000001
		if piece.visible:
			piece.position = (next+start)*.5
			piece.scale = Vector3.ONE
			piece.quaternion = Quaternion(Vector3.UP,d.normalized())
			piece.scale.y = d.length()
		start = next
