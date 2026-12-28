extends "res://world/population/iron_fittings.gd"

# Incoming scrap is screened and towed downhill from the collapsed loop.
# Keep the nav point, original sentries, and all the road's shoulders clear.
func fill(yard) -> void:
	open(yard,77308)
	crews()
	sorting()
	turnout()
	spoil()
	close()


func crews() -> void:
	var west := gun_deck(35.61,18.417,4.714,-.374,1)
	var east := gun_deck(74.137,22.638,6.572,.335,2)
	var south := gun_deck(72.239,55.849,5.64,-.953,4)
	chain(east+Vector3.UP*3.149,south+Vector3.UP*3.552,3.792,1.21)
	wire(east+Vector3.UP*4.581,south+Vector3.UP*4.461,2.831,.091)
	var a := at(43.58,-6.,17.27)
	var b := at(65.47,-6.,14.26)
	wire(a,west+Vector3.UP*4.47,3.491,.132)
	wire(b,east+Vector3.UP*4.367,2.873,.097)
	wire(a-Vector3.UP*.217,west+Vector3.UP*3.11,3.721,.077)
	chain(west+Vector3.UP*4.21,at(25.968,4.14,5.318),1.632)
	kiln_fence(Vector2(26.412,10.311),Vector2(32.31,28.216),4,3.361,2)
	kiln_fence(Vector2(66.03,33.729),Vector2(89.523,21.06),6,2.611,3)
	# Short deflectors flank the battle area. Leave the centre lane clear.
	for side: int in [-1,1]:
		var anchor := at(55.+side*8.863,31.243)
		site.piece("stockade",anchor,5.124,side*.714,true)
		for n in 6:
			var x := anchor.x+side*(n*.951+.611)
			var z := 31.434-.678*n
			var p := at(x,z)
			beam(p-Vector3.UP*.61,p+Vector3(side*.767,2.83+.533*cos(n),.744),.229,RUSSET[n])
			beam(p-Vector3.UP*.214,p+Vector3(-side*.663,1.41,.879),.163,STEEL)
		brazier(at(55.+side*6.739,32.016),1.137,side>0)
		cinders(anchor.x,anchor.z+1.833,2.6,12)
	for n in 7:
		var x := 32.25+2.841*n
		var z := 23.437+sin(n*.632)*2.433
		if n<4:
			cinders(x,z,2.114,9)
	site.piece("barrels",at(71.472,16.42),1.756,-.274,true)
	site.stack(37.342,13.549,.397,3)
	site.dust.park(site,49.176,28.853,-.138,.943,.461,15.94)
	site.dust.park(site,57.216,33.962,.326,1.271,.613,12.67)


func gun_deck(x: float,z: float,h: float,yaw: float,n: int) -> Vector3:
	var top := at(x,z,h)
	var b := Basis(Vector3.UP,yaw)
	for side: int in [-1,1]:
		for end: int in [-1,1]:
			var q := top+b*Vector3(2.431*side,0,2.162*end)
			var foot := at(q.x,q.z)
			beam(foot-Vector3.UP*.71,q+Vector3.UP*3.618,.289,IRON)
			site.part("flaking",foot+Vector3.UP*.798,Vector3(1.29,2.119,1.29),RUM,b,true)
			if end==1:
				beam(foot,q-b.z*4.212,.246,WELD)
				beam(q,at(q.x-b.z.x*4.119,q.z-b.z.z*4.119),.21,DARK)
			if side>0:
				beam(q-b.x*4.87,foot,.28,DARK)
			for j in 4:
				k.place("steel",foot+Vector3.UP*(.62+j*.317),Vector3(.483,.171,.47),DARK if j%2 else WELD,b)
		var rail := top+b*Vector3(2.583*side,.31,0)
		guard(rail-2.296*b.z,rail+2.296*b.z,5,WELD)
		var base := top+b*Vector3(side*2.75,3.53,1.861)
		var horn := base+b*Vector3(1.07*side,2.347,.917)
		beam(base-b.y*4.,horn,.249,STEEL)
		beam(horn,horn+b*Vector3(-.83*side,.643,.481),.26,WELD)
		if side==1:
			insignia(horn,yaw,1.851,4.977,n)
		else:
			chain(horn,base+b.z*.692,.311,.979)
	site.part("steel",top,Vector3(5.93,.512,5.11),DARK,b,true)
	for i in 11:
		var c := top+b*Vector3((i-5)*.528,3.733+.08*sin(i*.75),.32)
		if i!=n and i!=n+3:
			k.place("steel",c,Vector3(.601,.196,5.967),RUSSET[(i+n)%7],b*Basis(Vector3.RIGHT,-.072))
		var wall := top+b*Vector3((i-5)*.49,.831,2.359)
		k.place("flaking",wall,Vector3(.541,1.232+rng.randf_range(-.18,.43),.178),
			RUSSET[(i+2)%7],b*Basis(Vector3.BACK,.122*sin(i*2.77)))
	for lamp in 3:
		var q := top+b*Vector3((lamp-1)*.891,3.178,2.34)
		k.place("steel",q,Vector3(.77,.748,.612),DARK,b)
		k.place("beacon" if lamp!=n%3 else "round",q+b.z*.311,Vector3(.562,.562,.164),EMBER,b)
	var p := top-b.z*2.369-b.x*.49
	for i in 2:
		var s0 := p+b.x*(i-.5)
		beam(s0-Vector3.UP*(h+1.317),s0+Vector3.UP*1.312,.079,IRON)
	for j in ceili((h+1.)*2.694):
		var a := p-Vector3.UP*(.372*j)
		beam(a-b.x*.515,a+b.x*.515,.066,STEEL)
	site.hire("shale-1" if n==1 else "ironmongers-1",{1:"Crank",2:"Flint",4:"Chisel"}[n],
		x,z,yaw,"No signal on the wire. Wait for the crane to turn.","","",h+.248)
	return top


func sorting() -> void:
	# The crane straddles the salvage cut, leaving the service road below.
	var pivot := at(75.21,42.14,12.88)
	for side: int in [-1,1]:
		var p := pivot+Vector3(3.028*side,0,0)
		for end: int in [-1,1]:
			var q := p+Vector3(0,0,2.641*end)
			var a := at(q.x,q.z)
			beam(a-Vector3.UP*.784,q,.369,IRON)
			site.part("flaking",a,Vector3(1.93,2.461,1.93),DARK,Basis.IDENTITY,true)
			if end>0:
				for j in 3:
					var low := q-Vector3.UP*(j+1)*4.129
					var high := low+Vector3.UP*4.129
					beam(low,high-Vector3.BACK*5.288,.289,WELD)
					beam(high,low-Vector3.BACK*5.288,.262,STEEL)
					beam(low,low-Vector3.BACK*5.288,.337,IRON)
		if side>0:
			for end: int in [-1,1]:
				var q := p+Vector3(0,0,2.641*end)
				for j in 3:
					var low := q-Vector3.UP*4.129*(j+1)
					beam(low,low+Vector3(-6.052,4.129,0),.228,STEEL)
					beam(low+Vector3.UP*4.129,low+Vector3.LEFT*6.052,.258,RUM)
	var head := pivot+Vector3.UP*9.624
	var end := pivot+Vector3(-13.843,4.092,5.216)
	var weight := pivot+Vector3(6.473,.881,-2.123)
	var jib := weight.direction_to(end).cross(Vector3.UP).normalized()
	k.place("steel",pivot,Vector3(8.133,.79,7.261),DARK)
	k.place("patinated",pivot+Vector3.UP*.597,Vector3(5.91,1.056,5.91),WELD)
	k.place("flaking",weight-Vector3.UP*1.116,Vector3(4.054,4.41,4.693),RUM)
	for side: int in [-1,1]:
		var offset := jib*.915*side
		gantry(weight+offset,end+offset,1.742,17,.221,HAZARD)
		beam(pivot+offset,head,.362,DARK)
		wire(head,weight+offset+Vector3.UP*1.739,.657,.119)
		wire(head,end+offset+Vector3.UP*1.742,.813,.142)
	for j in 6:
		var q := weight.lerp(end,j*.2)
		beam(q-jib,q+jib,.196,IRON)
	k.place("beacon",head,Vector3.ONE*.451,EMBER)
	var load := at(end.x,end.z,5.67)
	k.place("patinated",load,Vector3(2.682,3.331,2.682),WELD)
	for side: int in [-1,1]:
		chain(end+Vector3.RIGHT*.73*side,load+Vector3.RIGHT*1.07*side,.177)
		k.place("patinated",load+Vector3.UP*1.383*side,Vector3(2.996,.497,2.996),DARK)
	k.place("beacon",load+Vector3.UP*1.66,Vector3(2.698,.251,2.668),EMBER)
	radiance(load+Vector3.UP*1.982,6.69,4.021)
	brazier(at(70.84,46.22),1.41,true)
	site.piece("skip",at(72.673,48.714),5.882,.371,true)
	site.hire("porter-ironmongers-1","Burt Tin",69.813,42.113,-1.337,
		"They used to pour rails. Now it's armour, all day and all night.","parts","case")


func turnout() -> void:
	site.truck("ammo",34.26,36.21,-1.723,.998)
	site.vehicle(44,61.864,38.79,-.587)
	site.vehicle(45,39.137,32.696,2.634)
	site.vehicle(46,69.85,64.636,-.419)
	site.piece("hauler",at(76.492,70.124),8.698,.726,true)
	site.piece("crawler",at(82.614,65.99),7.91,1.764,true)
	site.piece("barrels",at(41.316,36.812),2.287,-.109,true)
	site.stack(42.19,34.332,.629,4)
	site.hire("tubeheads-2","Kiln Nine",38.885,37.993,1.071,
		"That's the last load. They lost the other rig at the old arena.")
	site.dust.park(site,35.414,42.331,1.342,1.351,.587,22.941)
	site.dust.park(site,64.322,68.166,-1.059,1.162,.44,16.664)
	for j in 7:
		var x := 27.336+j*3.54
		var z := 57.433+sin(j*.662)*1.786
		var a := at(x,z)
		if j!=4:
			var tip := a+Vector3(1.726*sin(j*3.421),rng.randf_range(2.164,6.372),1.853)
			beam(a-Vector3.UP*.714,tip,.236,STEEL)
			beam(a+Vector3(0,1.242,0),tip+Vector3(-.961,-.688,0),.161,WELD)
		cinders(x,z,2.269,9)


func spoil() -> void:
	for j in 11:
		var x := 91.647+j*.716+3.276*sin(j)
		var z := 67.11-j*7.171
		var p := at(x,z)
		if j in [2,4,9]:
			site.piece("breaker",p,8.187,.467*j,true)
		for m in 5:
			var dx := rng.randf_range(-1.941,3.839)
			var dz := rng.randf_range(-3.179,3.248)
			var spot := at(x+dx,z+dz)
			var reach := rng.randf_range(2.363,6.341)
			var b := Basis.from_euler(Vector3(-.31,2.18*j*m,.193*j))
			k.place("scree"+str(m%4),spot-Vector3.UP*.877,Vector3(.74,1.,.81)*reach,SOOT,b)
			if m%2:
				beam(spot,spot+Vector3(1.67,reach+1.25,1.384),.351,RUST,"steel",.591)
		cinders(x,z,4.182,11)
