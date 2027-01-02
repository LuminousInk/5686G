extends RefCounted

# The rubble and lamps move with each slot. Leave the central approach open.
const STEEL := "4a403b"
const LIME := "cfb890"
const IRON := "883c26"
const AMBER := "ffb750"
var k
var rng := RandomNumberGenerator.new()


func detail(owner, kind: String) -> void:
	k = owner
	rng.seed = kind.hash()
	match kind:
		"capitol_dome":
			for side in [-1,1]:
				orchard(Vector3(side*19,0,32),8.+side)
				for z in [23,35]:
					lantern(Vector3(side*5.6,0,z))
				litter(Vector3(side*10,0,22),32)
				benches(Vector3(side*6,0,29),side)
				broken_fence(Vector3(side*21,0,20))
			for i in 3:
				box(Vector3(0,.06-i*.03,16+i*.59),Vector3(8,.1,.6),LIME)
		"mission_facade":
			# The western ward occupies x -12..-4, z 8..16 in this frame.
			# Its entrance faces south. The tree shades the eastern bench.
			orchard(Vector3(11.13,0,15.31),6.5)
			for side: int in [-1,1]:
				litter(Vector3(10. if side>0 else -14.3,0,6.03),35)
				litter(Vector3(side*10,0,28.61),23)
				if side<0:
					lantern(Vector3(-9.19,0,5.6))
					lantern(Vector3(-10.9,0,23.7))
					benches(Vector3(-10.49,0,21.3),side)
				else:
					lantern(Vector3(8.8,0,10))
					lantern(Vector3(8.8,0,23))
					benches(Vector3(7.62,0,16.19),side)
				for i in 7:
					var foot := Vector3(side*(2.2+rng.randf_range(-.6,.6)),.0,5.8+rng.randf_range(0,1.1))
					var h := rng.randf_range(.08,.33)
					k.place("drum",foot+Vector3.UP*h*.5,Vector3(.12,h,.12),LIME)
					k.place("lamp",foot+Vector3.UP*(h+.032),Vector3(.041,.085,.041),AMBER)
		"stockyards_arch":
			litter(Vector3(0,0,1),24)
			for z in [-16,6]:
				lantern(Vector3(0,0,z))
			broken_fence(Vector3(0,0,-9))
		"reunion_tower":
			for i in 8:
				var a := Basis(Vector3.UP,i*PI*.25)
				k.place("stone",a*Vector3(0,-1,8),Vector3(5,22,3),STEEL,a)
				k.place("lamp",a*Vector3(0,9,9.6),Vector3(4,.12,.1),AMBER,a)


func box(p: Vector3,size: Vector3,tone: String,basis := Basis.IDENTITY) -> void:
	k.place("stone",p,size,tone,basis)


func litter(p: Vector3,count: int) -> void:
	for i in 8:
		tuft(p+Vector3(rng.randfn()*2.5,-.08,rng.randfn()*1.6),rng.randf_range(.4,1.12))
	for i in count:
		var point := p+Vector3(rng.randfn()*2.1,0,rng.randfn()*1.4)
		var s := rng.randf_range(.07,.51)
		var face := Basis(Vector3.UP,rng.randf()*TAU)*Basis(Vector3.BACK,rng.randf_range(-.59,.59))
		box(point,Vector3(2*s,s,s*1.23),[LIME,IRON,"806e55"][i%3],face)


func benches(p: Vector3,side: int) -> void:
	for i in 4:
		box(p+Vector3(.12*side*i,.51,0),Vector3(.11,.074,2.8),"915638")
		if i!=2:
			box(p+Vector3(.46*side,.7+.14*i,0),Vector3(.07,.12,2.8),"764131")
	for z in [-1.2,1.2]:
		box(p+Vector3(.22*side,.27,z),Vector3(.48,.51,.09),STEEL)
		box(p+Vector3(.48*side,.61,z),Vector3(.09,.96,.09),STEEL)


func broken_fence(p: Vector3) -> void:
	for z in range(-4,5,2):
		box(p+Vector3(0,.89,z),Vector3(.22,1.9,.2),STEEL)
	for i in 3:
		box(p+Vector3(0,.72+i*.46,0),Vector3(.13,.14,8.),IRON,Basis(Vector3.RIGHT,.08 if i==2 else .0))


func lantern(p: Vector3) -> void:
	for row in [[.25,.48,.53],[2.2,.135,4.4],[.64,.31,.34],[3.92,.19,.34],[4.28,.46,.17],[5.13,.71,.14],[5.32,.19,.37]]:
		k.place("drum",p+Vector3.UP*row[0],Vector3(row[1],row[2],row[1]),STEEL)
	k.place("lamp",p+Vector3.UP*4.69,Vector3(.36,.68,.36),AMBER)
	for j in 4:
		var a := Basis(Vector3.UP,j*TAU/4.)
		box(p+a*Vector3(.2,4.7,.2),Vector3(.056,.8,.056),STEEL)


func orchard(p: Vector3, h: float) -> void:
	k.boxes.append([p+Vector3.UP,Vector3(.48,2,.48)])
	var start := p-Vector3.UP*.14
	var fork := p+Vector3(.035,.38,.031)*h
	limb(start,fork,.085*h)
	for j in 5:
		var wind := Vector3.RIGHT.rotated(Vector3.UP,1.2566*j+rng.randf()*.67)
		var mid := fork+(wind*rng.randf_range(.12,.28)+Vector3.UP*rng.randf_range(.03,.22))*h
		limb(fork,mid,h*.055)
		for i in 3:
			var tip := mid+(wind.rotated(Vector3.UP,i-1.)*.21+Vector3.UP*rng.randf_range(.08,.31))*h
			limb(mid,tip,h*.029)
			for l in [-1,1]:
				var bud := tip+(wind.rotated(Vector3.UP,l*rng.randf())*.13+Vector3.UP*rng.randf()*.16)*h
				limb(tip,bud,h*.011)
				if rng.randf()>.45:
					tuft(bud-Vector3.UP*.14*h,h*.36)


func limb(a: Vector3,b: Vector3,w: float) -> void:
	k.place("bough",(a+b)*.5,Vector3(w,a.distance_to(b)+w*.28,w),"513c30",Basis(Quaternion(Vector3.UP,a.direction_to(b))))


func tuft(p: Vector3,h: float) -> void:
	for i in 4:
		var turn := Basis(Vector3.UP,rng.randf()*PI)
		k.place("sprig",p+Vector3.UP*h*.47,Vector3(h*1.55,h,1),"a78a4a" if h<1. else "776331",turn)
