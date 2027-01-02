extends Node3D

# A wall tent backed up to the brick arc. The door is a real opening in both
# the folded panels and physics. The camera and standing player share a cot.
const Kit = preload("res://first_watch/stage/hardware.gd")
const CANVAS = preload("res://first_watch/stage/canvas.gdshader")
const GRAIN = preload("res://first_watch/art/enamel.webp")
const COT := Vector3(.68,0,-.41)
const HEIGHT := .546
const DOOR := 1.77
const HALF := 1.69
const WING := 1.64
const TOP := 2.55
var k: Kit
var amber: OmniLight3D
var tray: Node3D
var cot: Node3D
var opening: Node3D


func pitch(kit: Kit) -> void:
	k = kit
	_skin()
	_spars()
	_mattress()
	_supplies()
	k.weld(self)
	amber = k.lamp(self,Vector3(-1.02,1.49,.12),"ffb467",4.5,4.9)
	k.lamp(self,Vector3(.93,1.62,-.78),"ffe2af",1.28,2.6)
	k.lamp(self,Vector3(-.35,1.98,1.81),"95c9ff",1.03,3.3)
	k.shadow(self,Vector3.ZERO,4.83,5.36,.52)


func fabric(title: String, color: String, nx: int, ny: int, f: Callable, pieces := 2.) -> MeshInstance3D:
	var mesh := SurfaceTool.new()
	mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
	for j in ny+1:
		for i in nx+1:
			var s := float(i)/nx
			var t := float(j)/ny
			mesh.set_uv(Vector2(s,t))
			mesh.add_vertex(f.call(s,t))
			if i and j:
				var n := j*(nx+1)+i
				for v in [-nx-2,-1,0,-nx-2,0,-nx-1]:
					mesh.add_index(n+v)
	mesh.generate_normals()
	var mat := ShaderMaterial.new()
	mat.shader = CANVAS
	mat.set_shader_parameter("grain",GRAIN)
	mat.set_shader_parameter("cloth",Color(color))
	mat.set_shader_parameter("seams",pieces)
	var piece := k.mount(self,mesh.commit(),Vector3.ZERO,mat)
	piece.name = title
	piece.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED
	return piece


func _skin() -> void:
	for sign_x in [-1.,1.]:
		var side := float(sign_x)
		fabric("Side","baa072",44,16,func(u,v):
			var bend: float = sin(u*PI)*sin(v*PI)
			var folds: float = (.055+.021*sin(49*u+4*v)+.012*sin(23*u-5*v))*bend
			return Vector3(side*(HALF+folds),v*WING,lerpf(-DOOR,DOOR,u)))
		fabric("Fly","d1b17a",40,16,func(u,v):
			var dip: float = (.058+.024*sin(29*u+v)+.012*cos(17*u+2*v))*sin(PI*u)
			return Vector3(side*(1.-v)*1.83,lerpf(WING-.068,TOP,v)-dip,lerpf(-1.93,1.92,u)))
		fabric("Front","c4aa7b",22,24,func(u,v):
			var low: float = .735+.068*sin(PI*v)+.051*v
			var high: float = .76*(1.-smoothstep(.64,1.,v))
			var opening_edge: float = lerpf(low,high,smoothstep(.59,.96,v))
			var x: float = lerpf(opening_edge,HALF,u)
			var y: float = v*(TOP-x*.538)
			var waves: float = .051*sin(24*u+3*v)+.018*sin(47*u-2*v)
			return Vector3(side*x,y,DOOR+.035*sin(PI*v)+waves*(1-u)))
		k.solid(self,Vector3(side*HALF,.97,0),Vector3(.035,1.94,DOOR*2))
		k.solid(self,Vector3(side*1.232,.97,DOOR),Vector3(.93,1.94,.055))
	fabric("Back","ad9569",38,21,func(u,v):
		var x: float = HALF*(2*u-1)
		var shake: float = sin(PI*v)*sin(PI*u)*(.040*sin(32*u+v)+.023*sin(22*u-v*4))
		return Vector3(x,v*(TOP-absf(x)*.54),-DOOR-shake),3)
	k.solid(self,Vector3(0,1,-DOOR),Vector3(HALF*2,2,.05))


func _spars() -> void:
	for side in [-1.,1.]:
		var x: float = side*(HALF-.04)
		for end in [-1.,1.]:
			var z: float = end*(DOOR-.04)
			var at := Vector3(x,WING,z)
			k.tube(self,Vector3(x,0,z),at,.032,k.OAK)
			k.tube(self,at,Vector3(0,TOP-.03,z),.032,k.OAK)
			k.tube(self,at-Vector3.UP*.08,at+Vector3.UP*.036,.041,k.IRON,.74)
			if end>0:
				var peg := Vector3(side*2.16,.14,z+.45)
				k.tube(self,at,peg,.009,k.ROPE)
				k.tube(self,peg-Vector3.UP*.15,peg+Vector3(side*.04,.09,0),.018,k.IRON,.8)
		k.tube(self,Vector3(x,WING,-DOOR),Vector3(x,WING,DOOR),.025,k.OAK)
		k.tube(self,Vector3(side*.762,0,DOOR),Vector3(side*.762,2.13,DOOR),.024,k.OAK)
	k.tube(self,Vector3(0,TOP,-1.94),Vector3(0,TOP,1.98),.039,k.OAK)
	k.sag(self,Vector3(-HALF,1.61,-1.55),Vector3(.02,2.49,-.64),.22,.01,k.ROPE)
	k.tube(self,Vector3(0,TOP,1.79),Vector3(0,2.343,1.79),.008,k.IRON,.65)
	k.lantern(self,Vector3(0,2.036,1.79),1.26)
	var patch := k.pivot(self,"Infirmary",Vector3(1.195,1.39,1.867))
	k.block(patch,Vector3.ZERO,Vector3(.609,.71,.024),"cec2a0",0,.012)
	for i in 3:
		var bar := k.block(patch,Vector3(0,.067,.014),Vector3(.098,.39,.005),k.RED)
		bar.rotation.z = PI*i/3.
	k.words(patch,Vector3(0,-.21,.017),"FIELD AID",.084,"493824")


func _mattress() -> void:
	cot = k.pivot(self,"Cot",COT)
	for side in [-1.,1.]:
		var x: float = .427*side
		k.tube(cot,Vector3(x,.428,-1.12),Vector3(x,.428,1.12),.023,k.IRON,.72)
		for z in [-.92,.92,0]:
			k.tube(cot,Vector3(x,.42,z),Vector3(-x,0,z),.018,k.GREEN,.58)
	k.block(cot,Vector3(0,.456,0),Vector3(.837,.165,2.16),"968668",0,.07)
	k.block(cot,Vector3(0,.538,-.756),Vector3(.684,.162,.437),"dfcfab",0,.078)
	k.block(cot,Vector3(0,.534,.71),Vector3(.849,.195,.852),"4b5743",0,.062)
	for z in [.41,.435,.773]:
		k.block(cot,Vector3(0,.534,z),Vector3(.857,.203,.012 if z<.6 else .036),"b39968")
	k.solid(cot,Vector3(0,.264,0),Vector3(.858,.53,2.1))
	k.shadow(cot,Vector3.ZERO,1.6,3.05)
	k.weld(cot)
	tray = k.pivot(self,"Tray",Vector3(.259,.823,-.254),.17)
	k.block(tray,Vector3(0,-.165,0),Vector3(.312,.311,.257),k.OAK,0,.023)
	k.block(tray,Vector3.ZERO,Vector3(.31,.027,.201),"9facab",.87,.012)
	for side in [-1.,1.]:
		k.block(tray,Vector3(.147*side,.023,0),Vector3(.013,.036,.193),k.STEEL,.7,.006)
		k.block(tray,Vector3(0,.023,.093*side),Vector3(.291,.036,.013),k.STEEL,.7,.006)
	k.weld(tray)


func _supplies() -> void:
	var table := k.pivot(self,"Dressings",Vector3(-1.319,0,-.326))
	k.block(table,Vector3(0,.785,0),Vector3(.61,.055,1.89),"806047",0,.016)
	k.solid(table,Vector3(0,.395,0),Vector3(.58,.79,1.81))
	for x in [-.221,.221]:
		for z in [-.797,.797]:
			k.tube(table,Vector3(x,0,z),Vector3(x,.77,z),.024,k.IRON,.75)
	k.lantern(table,Vector3(.04,.819,.026))
	for i in 5:
		var base := Vector3(.024-.101*(i%2),.813,-.26-.136*i)
		var size := .126+i*.016
		k.tube(table,base,base+Vector3.UP*size,.047,"593526",.24)
		k.tube(table,base+Vector3.UP*size,base+Vector3.UP*(size+.023),.026,k.DARK)
		k.tube(table,base+Vector3.UP*.041,base+Vector3.UP*.103,.048,k.IVORY)
	for i in 4:
		var pad := k.block(table,Vector3(0,.838+i*.045,.488),Vector3(.316,.066,.234),k.IVORY,0,.031)
		pad.rotation.y = sin(i*.21)*.2
	k.prop(table,"case",Vector3(0,.007,0),PI/2)
	k.weld(table)
	k.prop(self,"case",Vector3(1.28,0,1.25),.083)
	k.prop(self,"case",Vector3(1.33,.406,1.26),-.082)
	k.lantern(self,Vector3(1.35,.814,1.17))
	k.solid(self,Vector3(1.301,.403,1.25),Vector3(.62,.806,.458))
