extends "res://world/population/pilgrim_kit.gd"

# A San Antone ambulance broke down beside the railroad. The crew
# left their pickup below the hall. Leave the highway and rails open.
func fill(yard) -> void:
	begin(yard,79011)
	ambulance()
	loading()
	phone_line()
	lay_by()
	end()


func ambulance() -> void:
	var p := at(-23.441,-19.13)
	var yaw := -.526
	var factor := .928
	site.truck("cargo",p.x,p.z,yaw,factor)
	if not Cast.ready() or not Cast.records.has("cargo"):
		return
	# Derive the rescue box from the same two axles as the truck model.
	var r := Basis(Vector3.UP,yaw)
	var front := at(p.x+r.z.x*1.9,p.z+r.z.z*1.9)
	var rear := at(p.x-r.z.x*2.,p.z-r.z.z*2.)
	var right := at(p.x+r.x.x*1.18,p.z+r.x.z*1.18)
	var left := at(p.x-r.x.x*1.18,p.z-r.x.z*1.18)
	var forward := rear.direction_to(front)
	var up := forward.cross(left.direction_to(right)).normalized()
	p = (front+rear+right+left)*.25-Vector3.UP*.016
	var b := Basis.looking_at(forward,up,true).scaled_local(Vector3.ONE*factor)
	var box := p+b*Vector3(0,2.831,-1.691)
	var panel := b*Basis(Vector3.RIGHT,-.026)
	for side: int in [-1,1]:
		var edge := box+b.x*side*1.681
		for j in 6:
			var q := edge+b.z*((j-2.5)*.728)
			k.place("flaking",q,Vector3(.12,2.267,.726),QUARRY[4] if j%3 else LINEN,panel)
			k.place("steel",q-b.y*.831,Vector3(.156,.224,.734),TABARD,panel)
			if j%2:
				k.place("steel",q+b.z*.326,Vector3(.182,2.427,.081),IRON,panel)
			for i in 4:
				if i==2 or (i+j+side)%3:
					continue
				var pit := q+panel*Vector3(.094*side,.197*i+.161,.163*sin(i+j))
				k.place("steel",pit,Vector3(.017,.104,.087),COAL,panel)
		for j: float in [-1.,1.]:
			var beam_at := edge+b.y*1.161*j
			beam(beam_at-b.z*2.19,beam_at+b.z*2.19,.133,STEEL)
		var red := edge+b.x*.137*side
		k.place("timber",red,Vector3(.083,1.49,.364),BLOOD,panel)
		k.place("timber",red+b.y*.07,Vector3(.089,.367,1.44),BLOOD,panel)
		var wing := box+b*Vector3(side*.832,.031,-2.201)
		k.place("timber",wing,Vector3(1.612,2.206,.179),LINEN,panel)
		k.place("steel",wing+b*Vector3(0,.369,-.113),Vector3(1.221,.678,.173),GLASS,panel)
		for j in 4:
			k.place("steel",wing+b*Vector3(-.474+j*.311,.36,-.246),Vector3(.043,.748,.073),IRON,panel)
		k.place("beacon",wing+b*Vector3(.579*side,.864,-.188),Vector3(.251,.207,.19),"ef4016",panel)
	for j in 7:
		var q := box+b*Vector3(0,1.143,(j-3)*.64)
		if j!=4:
			k.place("steel",q,Vector3(3.551,.106,.653),SCRAP[j%6],panel)
		beam(q-b.x*1.775,q+b.x*1.775,.11,IRON)
	var hi := box+b*Vector3(0,1.282,1.78)
	k.place("steel",hi,Vector3(2.047,.116,.376),IRON,b)
	for j: int in [-1,1]:
		k.place("beacon",hi+b*Vector3(.723*j,.198,0),Vector3(.441,.381,.364),"f24421",b)
	site.shape(box,Vector3(3.44,2.36,4.454)*factor,b.orthonormalized())


func loading() -> void:
	var tail := at(-20.883,-23.784,.225)
	site.piece("pallets",tail-Vector3.UP*.237,1.976,.247,true)
	site.stack(-18.993,-24.461,.116,3)
	canisters(-19.98,-25.743,.417,3)
	site.hire("porter-bayou-1","Virgil Sotelo",-21.919,-24.923,-.451,
		"Brake line snapped. We laid the back doors over the ditch and carried them up one at a time.","","case")
	site.hire("medic","Mercy Seven",-26.317,-21.268,-.51,
		"Returning to San Antone. Please fasten the straps. Route blocked. Returning to San Antone.")
	stretcher(at(-27.543,-22.481,.096),1.111,BLOOD,true)
	site.piece("cycle",at(-22.831,-28.51),2.661,-.171,true)
	site.dust.gather(site,-27.114,-22.261,2.643,62)
	site.dust.gather(site,-22.341,-13.341,4.536,72)
	# A hand winch is propped against the exposed axle.
	var base := at(-25.292,-18.862)
	var high := at(-26.436,-19.221,2.566)
	for p: Vector3 in [base,at(-26.963,-20.389),at(-26.796,-17.417)]:
		beam(p,high,.113,IRON)
	beam(high,high+Vector3(1.379,-.89,.146),.086,RUST)
	k.place("patinated",high,Vector3(.379,.328,.379),IRON,Basis(Vector3.RIGHT,PI*.5))
	var axis := Basis.from_euler(Vector3(.184,.711,.218))
	for i in 3:
		var p := at(-26.713+i*.311,-13.527-i*.366,.176+i*.257)
		k.place("patinated",p,Vector3(1.382,.414,1.382),BLACK,axis)
		k.place("steel",p+axis.y*.22,Vector3(.936,.113,.936),RUST,axis)
		k.place("drum",p+axis.y*.273,Vector3(.689,.086,.689),IRON,axis)
	wreckage(-27.49,-15.887,2.57,23,false)
	bags.run(site,Vector2(-16.39,-16.416),Vector2(-14.961,-20.059),3)
	site.piece("oil_drums",at(-27.217,-27.86),2.136,.287,true)
	site.stack(-25.88,-30.201,.099,3)


func phone_line() -> void:
	var nodes: Array[Vector3] = []
	for pos: Vector2 in [Vector2(-18.126,-36.851),Vector2(-16.741,-14.831),Vector2(-16.149,-5.141)]:
		var base := at(pos.x,pos.y,-1.294)
		var top := base+Vector3(-1.926 if nodes.size()==1 else -.3,9.87 if nodes.size()==1 else 12.886,.167)
		beam(base,top,.261,SCRAP[2],"timber")
		site.shape(base+Vector3.UP*2.237,Vector3(.52,4.74,.468))
		for i in 2:
			var cross := top+Vector3(.0,-.743*i,.0)
			beam(cross-Vector3.RIGHT*1.576,cross+Vector3.RIGHT*1.576,.148,OAK,"timber")
			for side: int in [-1,1]:
				beam(cross+Vector3.RIGHT*side*1.131,cross-Vector3.UP*.911,.069,IRON)
				for j in 2:
					var q := cross+Vector3.RIGHT*side*(.752+.661*j)
					k.place("patinated",q+Vector3.UP*.136,Vector3(.163,.337,.163),BONE)
		if nodes:
			var last := nodes.back() as Vector3
			var drop := 2.69 if nodes.size()==1 else 1.41
			for side: int in [-1,1]:
				var sh := Vector3(1.412*side,.24,0)
				wire(last+sh,top+sh,drop+.317*side,.051)
				wire(last+sh*.536,top+sh*.536,drop-.356,.039)
		nodes.append(top)
	wire(nodes[0],at(-29.76,-36.806,7.978),2.318,.053)
	var failed := nodes[1]+Vector3(-1.319,-.721,.0)
	wire(failed,at(-16.27,-11.016,.148),1.059,.053)
	beam(nodes[1],nodes[1]+Vector3(-2.446,-1.27,.182),.113,IRON)
	lamp_cage(nodes[1]+Vector3(-2.446,-1.476,.182),.41,.243)
	for i in 5:
		var p := at(-19.711,-26.361-1.817*i)
		var q := p+Vector3(-.613,1.317,.189)
		beam(p-Vector3.UP*.594,q,.166,IRON)
		beam(q,q+Vector3(0,-.457,-2.598),.134,OAK,"timber")


func lay_by() -> void:
	# The supply pickup shelters under the cliff, below the stage.
	site.vehicle(46,-50.917,-2.753,.891)
	site.vehicle(47,-55.986,-5.883,.247)
	site.stack(-56.824,-8.736,-.479,4)
	site.hire("porter-los-1","Jules Vega",-54.248,-6.614,1.269,
		"They ran us off the main road. I saved the parts box and the dog.","tire","parts")
	site.dust.gather(site,-54.291,-4.6,4.016,83)
	wreckage(-57.836,-8.419,2.219,16,false)
	site.rubble(-53.264,-8.629,1.867,8)
	var p := at(-42.721,-5.736)
	for j in 4:
		var q := at(-44.743-.817*j,-7.631+.66*j)
		beam(q-Vector3.UP*.381,q+Vector3(.221,1.61,.061),.157,OAK,"timber")
		if j>0:
			var last := at(q.x+.817,q.z-.66)
			beam(last+Vector3.UP*1.319,q+Vector3.UP*1.27,.123,OAK,"timber")
		site.dust.gather(site,q.x,q.z,.96,12)
	site.dust.park(site,p.x+6.511,p.z,-.581,.927,.247,10.93)
