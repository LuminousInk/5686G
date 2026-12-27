extends RefCounted

# Lightweight camera-only fittings for an empty mesh slot.
const BLUE = Color("293136")
const STEEL = Color("485153")
const BLACK = Color("151a1d")
const BRASS = Color("ba813d")
const GRIP = Color("4d281e")
const ENAMEL = ["983a25","595e39","a3692d","266367","6b4244"]


static func piece(body,mesh,at,color,metal:=.65):
	var node := MeshInstance3D.new()
	node.mesh=mesh
	node.position=at
	node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var material := StandardMaterial3D.new()
	material.albedo_color=color
	material.metallic=metal
	material.roughness=.38 if metal>.5 else .72
	if color==Color("8df9c9"):
		material.emission_enabled=true
		material.emission=color
		material.emission_energy_multiplier=.8
	node.material_override=material
	body.add_child(node)
	return node


static func plate(body,at,size,color,metal:=.65):
	var mesh := BoxMesh.new()
	mesh.size=size
	return piece(body,mesh,at,color,metal)


static func ring(body,at,radius,length,color,metal:=.65):
	var mesh := CylinderMesh.new()
	mesh.top_radius=radius
	mesh.bottom_radius=radius
	mesh.height=length
	mesh.radial_segments=12
	var node = piece(body,mesh,at,color,metal)
	node.rotation.x=PI/2
	return node


static func fit(body,index):
	var paint = Color(ENAMEL[index%ENAMEL.size()])
	var length := .11+.018*int(index)
	ring(body,Vector3(0,.004,-.07),.027,length+.06,BLUE)
	ring(body,Vector3(0,.004,-.097-length*.5),.028,.015,STEEL)
	ring(body,Vector3(0,.004,-.081-length*.5),.029,.008,BRASS)
	plate(body,Vector3(0,-.019,-.019),Vector3(.056,.039,.21),BLUE)
	ring(body,Vector3(0,.007,.028),.042,.123,STEEL)
	ring(body,Vector3(0,.007,.087),.043,.009,BLACK)
	ring(body,Vector3(0,.007,.092),.034,.005,BLUE)
	ring(body,Vector3(0,.007,.097),.016,.009,BRASS)
	ring(body,Vector3(0,.007,.102),.010,.004,BLACK)
	for i in 8:
		var angle := i*PI/4
		var center := Vector3(cos(angle)*.032,.007+sin(angle)*.032,.03)
		ring(body,center,.014,.092,BLUE)
		ring(body,center+Vector3(0,0,.064),.004,.01,BRASS)
	plate(body,Vector3(0,.044,-.006),Vector3(.029,.015,.223),BLACK)
	plate(body,Vector3(0,.052,-.006),Vector3(.016,.003,.22),STEEL)
	for sign_x in [-1.,1.]:
		plate(body,Vector3(.035*sign_x,.003,-.072),Vector3(.008,.057,.073),paint,.44)
		for i in 4:
			plate(body,Vector3(.04*sign_x,.003,-.095+i*.012),Vector3(.003,.036,.006),BLACK)
		plate(body,Vector3(.013*sign_x,.058,.085),Vector3(.012,.014,.017),BLACK)
		plate(body,Vector3(.013*sign_x,.061,.094),Vector3(.005,.004,.002),Color("8df9c9"))
	plate(body,Vector3(0,.057,-.103),Vector3(.006,.011,.012),BRASS)
	plate(body,Vector3(0,.061,-.096),Vector3(.004,.005,.002),Color("8df9c9"))
	plate(body,Vector3(0,-.069,.066),Vector3(.052,.115,.063),GRIP,.05).rotation.x=-.25
	# A dark leather cuff and thumb sit below the cylinder.
	ring(body,Vector3(.012,-.092,.124),.055,.11,Color("302521"),.03).rotation.x=.5
	for i in 4:
		ring(body,Vector3(.017,-.108-i*.005,.146+i*.011),.059,.01,BLACK,.1).rotation.x=.45
	var thumb=ring(body,Vector3(-.027,-.049,.064),.02,.086,Color("44342a"),.04)
	thumb.rotation.x=.98
	thumb.rotation.y=.46
	Visuals.pivot(body,"MuzzlePoint",Vector3(0,.004,-.12-length*.5))
