extends "res://world/towns/fittings.gd"

# Timber joins, roofing and the old electrical service at Gruene. The speaker
# cabinets and the 1878 sign make it recognisable even after the east roof fell.
const DARK := "392b26"
const WHITEWASH := "bba681"
const ROOF := ["76564b","76675a","5d4c43","53433c","86472e","695b52","8e755f"]
const CEDAR := ["674534","62493c","78503b","57362d","765e4e","836650","774534"]
const VINE := ["8c3032","631e2f","b4412f","993132","78242d"]


func build(kit,size: Vector3) -> void:
	start(kit,size)
	rng.seed = 731061
	for side: int in [-1,1]:
		roof(side)
		faces(side)
		joints(side)
	skirt()
	service()
	ivy(Vector3(-10.218,.23,8.266),Vector3(-12.151,7.569,8.996),24)
	ivy(Vector3(4.749,0.,8.237),Vector3(6.051,5.602,8.151),17)
	ivy(Vector3(11.799,.0,8.08),Vector3(9.889,8.63,8.43),30)


func roof(side: int) -> void:
	for j in 10:
		var z := j*1.823-8.158
		var cut := side>0 and j in [2,3,4,5]
		var end := Vector3(side*(8.41 if cut and j%2==1 else 13.56),7.94,z)
		if cut and j%2:
			end.y -= 1.433
		beam(Vector3(0,12.245,z),end,.273,CEDAR[j%7],"timber")
		beam(end,end+Vector3(0,-.32,1.05),.116,DARK,"timber")
		if cut:
			beam(end,end+Vector3(side*.331,1.29,-.521),.122,IRON)
			beam(end,Vector3(side*12.599,8.06,z-1.52),.12,IRON)
	for i in 22:
		var z := (i-10.5)*.814
		var start_x := rng.randf_range(.05,.21)
		var end_x := rng.randf_range(13.051,13.851)
		var fall := rng.randf_range(-.166,.041)
		if side>0 and i in [4,5,6,7,8,9,10,11,12]:
			end_x = [7.2,3.11,1.94,1.81,.91,3.88,7.71,5.49,11.14][i-4]
			fall -= rng.randf_range(.76,2.) if i>7 else rng.randf_range(.1,.71)
		elif side<0 and i in [11,12,13]:
			start_x = [2.17,4.013,3.969][i-11]
			fall -= .512
		var a := Vector3(start_x*side,12.636-.341*start_x,z)
		var b := Vector3(end_x*side,12.636-.341*end_x+fall,z)
		var roll := atan2(b.y-a.y,absf(b.x-a.x))*side
		var p := a.lerp(b,.5)
		var r := Basis.from_euler(Vector3(rng.randfn(.0,.076),0,roll))
		var length := a.distance_to(b)
		var tone: String = ROOF[rng.randi()%7]
		k.place("steel",p,Vector3(length,.134,.832),tone,r)
		for rib: float in [-.31,-.107,.107,.31]:
			k.place("steel",p+r*Vector3(.0,.079,rib),Vector3(length,.067,.037),tone,r)
		k.place("steel",p+r*Vector3(.0,.086,.385),Vector3(length,.119,.087),IRON,r)
		if i%3==2:
			var patch := p+r*Vector3(-.18*length*side,.183,-.046)
			k.place("flaking",patch,Vector3(length*.26,.071,.893),ROOF[(i+4)%7],r)
		if side>0 and i>=5 and i<=10:
			var edge := Vector3(13.34,7.694,z)
			beam(edge,edge+Vector3(-1.104,1.638*sin(i*1.63),.253),.128,DARK,"timber")
			if i in [6,8,9]:
				k.place("steel",edge+Vector3(-.838,-.223,.047),Vector3(2.089,.122,.765),tone,Basis(Vector3.BACK,.799*sin(i)))
	# A few pieces of ridge flashing have pulled up at the nail heads.
	if side<0:
		for i in 11:
			var lean := .351 if i in [5,6] else rng.randfn(0,.034)
			box(.0,12.734,(i-5)*1.62,.613,.228,1.651,ROOF[i%7],"steel",Basis(Vector3.RIGHT,lean))


func faces(side: int) -> void:
	var wall := 13.179*side
	for i in 5:
		var z := i*2.82-5.7
		if i%2 and side<0:
			continue
		for j in 6:
			if (i+j)%4==0:
				continue
			var p := Vector3(wall+.175*side,2.72+j*.54,z+.131*cos(j))
			box(p.x,p.y,p.z,.099,.451,2.648,CEDAR[(j+i)%7],"timber",Basis(Vector3.RIGHT,.241*sin(j*2.61+i)))
		var p := Vector3(wall+.286*side,3.421,z)
		beam(p+Vector3(0,-1.214,-1.27),p+Vector3(.0,1.504,1.263),.143,DARK,"timber")
	for j in 2:
		var z := -3.05+7.11*j
		var p := Vector3(13.389*side,6.612,z)
		var brace := Vector3(15.01*side,-1.841,z+.771)
		beam(brace,p,.294,DARK,"timber")
		beam(p-Vector3.UP*.84,brace.lerp(p,.639)+Vector3(.0,.861,.032),.171,RUST)
	for j in 24:
		var x := (j+.677)*.51*side
		var high := 12.424-.343*absf(x)
		var y := rng.randf_range(.0,3.47)
		var h := rng.randf_range(.169,1.667)
		var shadow := "342623" if j%2 else "644432"
		box(x+.083,y,7.676,.162,h,.064,shadow,"flaking")
		box(x-.063,high-.498,7.681,.217,.789,.032,CEDAR[j%7],"flaking")
		if j%4==1:
			beam(Vector3(x,high-.9,7.706),Vector3(x+.093,high-2.116,7.682),.046,DARK)
	for i in 14:
		var h := rng.randf_range(.65,2.41)
		box(13.12*side,-.121+h*.33,i*1.118-7.21,.071,h,.806,CEDAR[i%7],"flaking")


func joints(side: int) -> void:
	for i in 3:
		var x := side*(4.84+i*3.1)
		for j in 4:
			if j==2 and i==0 or j==1 and side>0:
				continue
			var p := Vector3(x+sin(i+j)*.131,1.99+j*.748,8.153)
			var b := Basis(Vector3.BACK,rng.randf_range(-.514,.441))
			k.place("timber",p,Vector3(2.671,.29+.063*i,.138),CEDAR[(i+j+1)%7],b)
			for sign_x: int in [-1,1]:
				k.place("steel",p+b.x*sign_x*.971+Vector3.BACK*.079,Vector3(.076,.067,.026),BLACK)
		if i==1 and side<0:
			var q := Vector3(x+.96,3.041,8.052)
			beam(q,q+Vector3(-1.917,-.324,2.518),.318,CEDAR[4],"timber")
	# A patch nailed over the crack on each side of the original sign.
	for j in 5:
		var p := Vector3((7.204+.737*j)*side,8.326-.131*j,7.775)
		var b := Basis(Vector3.BACK,-.222*side)
		k.place("timber",p,Vector3(.646,1.881-.284*j,.147),CEDAR[j+1],b)
		k.place("steel",p+Vector3(.03,.227,.102),Vector3(.089,.091,.062),BLACK)
	var p := Vector3(12.27*side,5.433,12.238)
	beam(p,p+Vector3(-1.861*side,-2.121,-.142),.167,DARK,"timber")
	wire(p,p+Vector3(-4.12*side,-.13,-.146),1.01,.044)
	for j in 8:
		var x := side*(.418+.821*j)
		var y := 8.271+rng.randf_range(-.122,.143)
		box(x,y,8.052,.713,.131,.077,ROOF[(j+2)%7],"flaking")
		box(x,10.347+.071*sin(j),8.052,.653,.103,.076,CEDAR[j%7],"timber")


func skirt() -> void:
	var b := Basis(Vector3.RIGHT,.17)
	for i in 33:
		var x := (i-16)*.817
		if i in [3,4,22,28]:
			continue
		var length := rng.randf_range(5.339,5.854)
		var tilt := rng.randfn(.0,.036)
		if i in [5,21,23,27,29]:
			length -= rng.randf_range(1.089,3.65)
			tilt += .248
		var p := Vector3(x,6.303,7.032)
		var a := Basis(Vector3.RIGHT,.17+tilt)*Basis(Vector3.BACK,.023*sin(i*1.611))
		p += a.z*length*.5
		var tint: String = ROOF[(i+2)%7]
		k.place("steel",p,Vector3(.829,.132,length),tint,a)
		for j in 4:
			k.place("steel",p+a*Vector3(-.31+.206*j,.088,0),Vector3(.056,.086,length),tint,a)
		if i%4==3:
			k.place("timber",p+a*Vector3(.077,-.051,length*.454),Vector3(.744,.267,.176),DARK,a)
	for i in [3,4,22,28]:
		var p := Vector3((i-16)*.817,5.879,9.818)
		k.place("timber",p,Vector3(.157,.172,5.752),CEDAR[i%7],b)
	var corner := Vector3(-10.514,5.391,12.084)
	beam(corner,corner+Vector3(-1.622,-1.253,-1.75),.241,CEDAR[4],"timber")
	wire(corner,corner+Vector3(.734,-2.229,-.431),.773,.064)


func service() -> void:
	var foot := Vector3(-8.413,9.68,-3.846)
	var tip := foot+Vector3(-.801,6.031,.546)
	beam(foot-Vector3.UP*1.69,tip,.173,DARK)
	for j in 5:
		var p := tip-Vector3.UP*(j*.32)
		beam(p-Vector3.RIGHT*(.62+j*.187),p+Vector3.RIGHT*(.65+j*.187),.047,IRON)
	wire(tip-Vector3.UP*1.98,Vector3(-12.833,8.263,7.63),1.371,.04)
	wire(tip-Vector3.UP*2.32,Vector3(-1.817,12.167,-7.38),.917,.037)
	var first := Vector3(-13.461,1.448,6.366)
	beam(first-Vector3.UP*1.956,first+Vector3.UP*7.521,.361,RUST,"patinated")
	for h: float in [1.,5.,7.2]:
		beam(first+Vector3.UP*h,first+Vector3.UP*(h+.166),.457,IRON,"patinated")
	for i in 6:
		var p := Vector3(-13.299,7.811,i*2.877-7.316)
		beam(p,p+Vector3(.031,.014,2.943),.263,ROOF[i],"patinated")


func ivy(a: Vector3,b: Vector3,count: int) -> void:
	var last := a
	for j in count:
		var t := (j+1.)/count
		var p := a.lerp(b,t)+Vector3(sin(t*8.321)*.691,.0,cos(t*13.)*.147)
		beam(last,p,.103 if j<12 else .055,DARK,"timber")
		for i in 3:
			var tip := p+Vector3(.683*sin(j*2.131+i*3.713),.451*cos(i*2.384),.134+.622*rng.randf())
			beam(p,tip,.033,"573433","timber")
			for n in 2:
				var roll := Basis.from_euler(Vector3(-.171,.13*i+.941*n,2.*sin(j*.712)))
				k.place("sprig",tip,Vector3(.879,.749,1.),VINE[(j+i)%5],roll)
		last = p
