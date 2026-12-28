extends "res://world/population/pilgrim_kit.gd"

const LEAF := ["812534","71352f","862e21","ac2b38","5e3127","71402f"]


func fill(yard) -> void:
	begin(yard,284143)
	for row in 5:
		trellis(row)
	wagon()
	burnt_shelter()
	end()


func trellis(row: int) -> void:
	var last := Vector3.ZERO
	var x := -65.861-3.64*row
	var z := -24.412-1.624*row
	for i in 7:
		var base := at(x+.302*sin(i*1.681)-.752*i,z-i*4.177)
		var p := base+Vector3(rng.randf_range(-.18,.191),rng.randf_range(1.821,2.169),.144)
		var broken := (row*12+i)%11==4 or row==1 and i==3
		if broken:
			p += Vector3(.593,-1.043,.491)
		beam(base-Vector3.UP*.418,p,.122,SCRAP[(row+3*i)%6],"timber")
		beam(p-Vector3.RIGHT*.641,p+Vector3.RIGHT*.641,.104,OAK,"timber")
		if i:
			for edge: int in [-1,1]:
				var v := Vector3(.531*edge,.063,0)
				wire(last+v,p+v,.124 if not broken else .623,.029)
			wire(last-Vector3.UP*.55,p-Vector3.UP*.55,.227,.032)
			if not broken and (i+row)%4!=2:
				shoots(last,p,row)
		last = p
		site.dust.gather(site,base.x,base.z,1.331,17)
		if i in [0,4]:
			site.piece("scree_%02d"%(1+(row*5+i)%8),base-Vector3.UP*.068,1.431,.513)


func shoots(a: Vector3,b: Vector3,n: int) -> void:
	for j in 11:
		var t := (j+.5)/11.
		var c := a.lerp(b,t)
		var base := at(c.x,c.z)
		var p := c-Vector3.UP*(.23+.124*sin(j*2.174))
		var reach := p-base
		if j in [2,6,9]:
			beam(base,base+reach*.668,.085,OAK,"timber")
			beam(base+reach*.668,p+Vector3(.344,0,.117),.056,COAL)
			beam(base+reach*.668,p+Vector3(-.441,-.172,.0),.041,OAK)
		for i in 5:
			var q := p+Vector3(.463*sin(j*3.1+i*2.71),rng.randf_range(-.61,.183),rng.randf_range(-.25,.257))
			var angle := Vector3(rng.randfn(-.041,.283),rng.randf_range(.0,PI),rng.randfn(0,.636))
			var size := rng.randf_range(.436,1.16)
			k.place("sprig",q,Vector3(size,size*.921,1.),LEAF[(j+i+n)%6],Basis.from_euler(angle))


func wagon() -> void:
	# The wagon is west of the garden. No props on the approach from the
	# steps or at the three original Navarro spawns, even on a return visit.
	site.truck("ammo",-65.997,-16.804,2.82,.827)
	site.vehicle(41,-71.438,-17.11,-2.59)
	site.stack(-57.917,-18.632,-.391,4)
	wreckage(-68.66,-14.36,2.189,12,false)
	site.piece("oil_drums",at(-69.87,-20.142),2.011,.85,true)
	site.dust.gather(site,-62.37,-21.716,3.369,76)
	var p := at(-65.83,-21.794)
	var r := Basis(Vector3.UP,.49)
	for side: int in [-1,1]:
		var post := p+r.x*1.727*side
		beam(post-Vector3.UP*.89,post+Vector3.UP*3.061,.176,OAK,"timber")
		var h := post+Vector3.UP*2.14
		beam(h,h-Vector3.UP*.496+r.x*side*1.197,.087,IRON)
		beam(h-Vector3.UP*.483+r.x*side*1.183,h+Vector3.UP*.176+r.x*side*1.183,.104,STEEL)
	site.plank_sign(p+Vector3.UP*2.274+r.z*.139,"NAVARRO",4.144,"364941",.49,.862)
	for j in 7:
		var q := p+r*Vector3((j-3)*.434,0.,.0)
		beam(q-Vector3.UP*.69,q+Vector3.UP*1.386,.069,IRON)
	for h: float in [.27,1.37]:
		beam(p+Vector3.UP*h-r.x*1.59,p+Vector3.UP*h+r.x*1.581,.093,RUST)
	site.shape(p+Vector3.UP*.688,Vector3(3.47,1.378,.141),r)
	wire(p+Vector3.UP*2.946+r.x*1.72,at(-66.,-24.37,2.),.391,.061)


func burnt_shelter() -> void:
	# The small smokehouse used to dry the crop. Only one half still stands.
	var a := at(-60.582,-41.39,4.973)
	var b := at(-57.621,-40.731,3.187)
	var c := at(-57.621,-35.934,2.837)
	var d := at(-61.938,-36.011,4.076)
	for p: Vector3 in [a,b,c,d]:
		var foot := at(p.x,p.z,-.91)
		beam(foot,p,.217,COAL,"timber")
		beam(foot,p+Vector3(.481,.377,.677),.116,IRON)
	for i in 8:
		var t := (i+.5)*.125
		var e := a.lerp(d,t)
		var f := b.lerp(c,t)
		beam(e,f,.14,COAL,"timber")
		beam(e,e+Vector3(-1.526,.371,0),.111,COAL,"timber")
		if i in [2,3,6]:
			continue
		var centre := e.lerp(f,.519)
		var r := Basis(Vector3.BACK,atan2(f.y-e.y,f.x-e.x))
		k.place("steel",centre,Vector3(f.distance_to(e)+.628,.114,.676),SCRAP[i%6],r)
	beam(a,d,.213,OAK,"timber")
	beam(a,b,.21,OAK,"timber")
	beam(b,c,.179,OAK,"timber")
	site.piece("barrels",at(-59.117,-39.784),2.13,.332,true)
	site.piece("paint_tins",at(-61.129,-36.951),1.879,-.821,true)
	wreckage(-61.138,-35.446,1.762,15,false)
	site.rubble(-67.019,-45.988,3.224,10,true)
