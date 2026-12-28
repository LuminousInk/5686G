extends "res://world/population/recon.gd"

# Desktop mounts the owner's airframe at the surveyed maintenance pad.
# Lightweight projects use an original recovery helicopter on stands.
var hull: Vector3


func fill(yard) -> void:
	open(yard,84501)
	hull = at(74.,-8.81)
	if not Stock.available(40):
		cabin()
		tail()
		engine()
		gear()
		site.shape(hull+Vector3.UP*1.887,Vector3(3.18,2.823,7.83))
	stands()
	close()


func cabin() -> void:
	# Frames around a faceted, narrowing rescue cockpit. Remove the left
	# side hatch and two panes. Finish with longitudinal rails and rivets.
	var stations := [
		Vector4(-3.952,.56,1.84,3.146),Vector4(-2.657,1.267,1.04,3.631),
		Vector4(-1.217,1.532,.816,3.928),Vector4(.542,1.529,.787,3.817),
		Vector4(1.916,1.412,.83,3.779),Vector4(3.111,1.186,1.032,3.281),
		Vector4(3.828,.877,1.477,2.79),Vector4(4.163,.41,1.711,2.321)]
	var previous: Array[Vector3] = []
	var hues := ["3d4437","767762","596049","73674d","4d5947","64513c","4a523b"]
	for i in stations.size():
		var d: Vector4 = stations[i]
		var frame: Array[Vector3] = []
		for side: int in [1,-1]:
			var points: Array[Vector3] = []
			for uv: Vector2 in [Vector2(.0,0.),Vector2(.721,.024),Vector2(.96,.216),
					Vector2(1.,.571),Vector2(.812,.88),Vector2(.592,.99),Vector2(0.,1.)]:
				var p := hull+Vector3(uv.x*d.y*side,lerpf(d.z,d.w,uv.y),d.x)
				points.append(p)
			if side<0:
				points.reverse()
			frame.append_array(points.slice(0,points.size()-1))
		for j in frame.size():
			var f := (j+1)%frame.size()
			beam(frame[j],frame[f],.063,STEEL)
			if previous.is_empty():
				continue
			beam(frame[j],previous[j],.047,IRON)
			if i==3 and j in [8,9]:
				continue
			var glass := i in [2,3,4,5,6] and j in [3,8] or i==6 and j in [4,7]
			if glass and j==3 and i==5:
				continue
			var tone: String = "25373c" if glass else hues[(i+j)%7]
			if j in [2,9] and i in [1,3,4]:
				tone = "b57545"
			var p := frame[j].lerp(previous[j],.5)
			var q := frame[f].lerp(previous[f],.5)
			var back := previous[j].lerp(previous[f],.5)
			var front := frame[j].lerp(frame[f],.5)
			var axis := front.direction_to(back)
			var along := p.direction_to(q)
			var n := axis.cross(along).normalized()
			var b := Basis(along,n,n.cross(along))
			k.place("steel" if glass else "flaking",(p+q)*.5,
				Vector3(maxf(frame[j].distance_to(frame[f]),previous[j].distance_to(previous[f]))+.019,
				.091,front.distance_to(back)+.171),tone,b)
			for rivet in 3:
				var point := front.lerp(back,(rivet+.41)/3.)+n*.059
				if not glass:
					k.place("round",point,Vector3(.067,.056,.067),STEEL)
		previous = frame
	k.place("steel",hull+Vector3(0,1.86,-.61),Vector3(2.11,1.97,3.09),SOOT)
	k.place("steel",hull+Vector3(0,2.172,2.813),Vector3(1.683,1.42,.173),INK)
	k.place("round",hull+Vector3(0,2.061,4.021),Vector3(1.311,.939,.861),MOSS)
	k.place("beacon",hull+Vector3(.19,1.502,3.917),Vector3(.45,.322,.413),LAMP)


func tail() -> void:
	var root := hull+Vector3(0,2.32,-2.8)
	var tip := root+Vector3(0,1.456,-5.02)
	for j in 7:
		var a := root.lerp(tip,j/7.)
		var b := root.lerp(tip,(j+1.)/7.)
		var r := .982-j*.104
		beam(a,b,r,FLAKE[j%6],"patinated")
		beam(a,a+(b-a)*.17,r+.079,STEEL,"patinated")
		beam(a+Vector3.UP*.34,b+Vector3.UP*.31,.124,MOSS)
	var axis := tip+Vector3(.541,1.646,-.514)
	beam(tip-Vector3.UP*.186,axis-Vector3.RIGHT*.532,.251,MOSS,"steel",.988)
	beam(tip,tip+Vector3.DOWN*1.254,.16,OXIDE)
	beam(axis-Vector3.RIGHT*.87,axis+Vector3.RIGHT*.167,.248,IRON,"patinated")
	for j in 3:
		var ray := Vector3.UP.rotated(Vector3.RIGHT,j*TAU/3.+.614)
		beam(axis,axis+ray*1.16,.127,SOOT,"steel",.198)
		beam(axis+ray*1.147,axis+ray*1.292,.127,GOLD,"steel",.21)
	k.place("beacon",axis-Vector3(.56,-.12,.0),Vector3.ONE*.171,RED)


func engine() -> void:
	var axle := hull+Vector3(0,5.19,-.23)
	for side: int in [-1,1]:
		var p := hull+Vector3(.67*side,3.81,-1.12)
		var b := Basis(Vector3.RIGHT,PI*.5)
		k.place("patinated",p,Vector3(.93,3.17,.841),MOSS,b)
		k.place("patinated",p+Vector3(0,0,1.57),Vector3(.936,.217,.913),MEDAL,b)
		k.place("drum",p+Vector3(0,0,1.65),Vector3(.756,.116,.74),BLACK,b)
		for j in 8:
			k.place("steel",p+Vector3(.434*side,.15,.82-j*.196),Vector3(.132,.378,.068),SOOT)
		beam(p+Vector3(0,0,-1.16),p+Vector3(.677*side,.17,-2.31),.508,SOOT,"patinated")
		beam(p,axle-Vector3.UP*.419,.19,IRON)
	beam(axle,axle-Vector3.UP*1.636,.278,STEEL,"patinated")
	for j in 4:
		k.place("patinated",axle-Vector3.UP*(.296*j),Vector3(.758,.172,.758),SOOT)
		var ray := Vector3.RIGHT.rotated(Vector3.UP,.363+j*PI*.5)
		var tip := axle+ray*(5.45 if j!=0 else 2.281)
		beam(axle,axle+ray*1.393,.169,STEEL)
		var b := Basis(Vector3.UP,.363+j*PI*.5)*Basis(Vector3.RIGHT,.074*j)
		k.place("steel",(axle+ray+tip)*.5,Vector3((tip-axle).length()-1.,.078,.383),INK,b)
		k.place("steel",tip,Vector3(.391,.082,.388),GOLD,b)
		beam(axle-Vector3.UP*.52,axle+ray*.92,.091,IRON)


func gear() -> void:
	for side: int in [-1,1]:
		for end: int in [-1,1]:
			var p := hull+Vector3(1.714*side,.478,2.32*end)
			beam(p,p+Vector3(-.864*side,1.187,.046),.172,STEEL)
			beam(p,p+Vector3(-.728*side,1.052,-.942*end),.113,IRON)
			var b := Basis(Vector3.BACK,PI*.5)
			k.place("patinated",p,Vector3(.974,.48,.974),BLACK,b)
			k.place("patinated",p,Vector3(.633,.523,.633),OXIDE,b)
			k.place("patinated",p,Vector3(.259,.61,.259),STEEL,b)
			k.place("steel",p+Vector3(0,-.337,.471),Vector3(.733,.288,.28),GOLD)


func stands() -> void:
	for side: int in [-1,1]:
		var c := hull+Vector3(3.811*side,1.647,.22)
		site.part("flaking",c,Vector3(1.384,.261,4.31),MOSS,Basis.IDENTITY,true)
		for end: int in [-1,1]:
			var a := c+Vector3(.589*side,0.,2.053*end)
			var b := c+Vector3(-.589*side,0.,2.053*end)
			beam(a-Vector3.UP*1.681,a+Vector3.UP*1.04,.099,STEEL)
			beam(b-Vector3.UP*1.694,b,.115,OXIDE)
			beam(a-Vector3.UP*1.64,b,.071,STEEL)
		guard(c+Vector3(.589*side,.13,-2.07),c+Vector3(.589*side,.13,2.07),4,GOLD)
		for n in 6:
			var step := c+Vector3(0,-.274*n,2.345+.284*n)
			k.place("steel",step,Vector3(1.149,.124,.31),GOLD if n%3==0 else IRON)
			beam(step,step-Vector3.UP*(1.691-.274*n),.074,IRON)
	site.plank_sign(hull+Vector3(3.838,1.141,2.428),"CAV    12",1.783,SLATE,.0,.614)
	for j in 6:
		for side: int in [-1,1]:
			var p := hull+Vector3(6.1*side,.064,(j-3)*2.221)
			k.place("flaking",p,Vector3(.136,.023,1.814),MEDAL)
			if j%2==0:
				k.place("beacon",p+Vector3.UP*.117,Vector3(.246,.179,.281),LAMP)
