extends "res://world/towns/fittings.gd"

# Keep the two original tower volumes. Worker-safe trim is expressed in
# each furnace's own coordinate frame. Hot taps always face the gate.
const COKE := "272323"
const SLAG := "423930"
const STEAM := "887660"
const FLAKE := ["69341f","653527","86452f","724731","876249","855341"]
const POUR := "f56b20"
const FIRE := "ffd285"
const BURNT := "8b2612"


func dress(kit,kind: String,size: Vector3) -> void:
	start(kit,size)
	match kind:
		"crucible":
			wall()
			stack(number%2)
			taps()
		"iron_rampart": rim()
		"fev_furnace": outlet()
		"calix_core": capacitors()


func wall() -> void:
	var front := s.z*.5
	for side: int in [-1,1]:
		var x := (s.x*.5+.216)*side
		for j in 6:
			var z := -front+j*(s.z/5.)
			var footing := Vector3(x+.734*side,-4.823,z)
			var top := Vector3(x+side*.111,s.y+2.413,z)
			beam(footing,top,.439,oxide(j))
			if j==5:
				continue
			var u := foot_level(j)
			var offset := Vector3(0,u,s.z*.1)
			var slab := Vector3(x,u*.5-2.83,z+s.z*.1)
			k.place("flaking",slab,Vector3(.267,u+5.249,s.z*.195),FLAKE[(j+number)%6],
				Basis(Vector3.RIGHT,.044*sin(number+j)))
			beam(footing+Vector3.UP*1.43,footing+offset,.217,oxide(j+1))
			for m in 3:
				var y := 4.61*m+1.17
				var left := Vector3(x+.493*side,y,z)
				beam(left,left+Vector3(0,4.423,s.z*.198),.184,STEEL)
				beam(left,left+Vector3(0,0,s.z*.198),.26,SLAG)
			if j%2==0:
				var vent := Vector3(x+side*1.03,9.4,z+1.91)
				k.place("patinated",vent,Vector3(1.42,21.737,1.42),oxide(j))
				for t in 6:
					var q := vent+Vector3.UP*(t*3.21-7.822)
					k.place("patinated",q,Vector3(1.636,.194,1.636),COKE)
					k.place("patinated",q+Vector3.UP*.16,Vector3(1.493,.119,1.493),GOLD if t==5 else STEEL)
		for level: int in [0,1]:
			var y := 7.618+level*8.52
			var down := Vector3(x+side*1.243,y,-front-1.32)
			var up := Vector3(down.x,y,front+1.424)
			beam(down,up,1.75,IRON,"steel",.247)
			guard(down+Vector3(.83*side,.13,0),up+Vector3(.83*side,.13,0),10,RUST)
			for row in 7:
				var a := down.lerp(up,row/6.)
				beam(a+Vector3.DOWN*1.827,a+Vector3(.74*side,.0,0),.146,STEAM)
	for deck: float in [7.618,16.138]:
		var c := Vector3(0,deck,front+1.387)
		k.place("steel",c,Vector3(16.748,.27,2.513),SLAG)
		guard(c+Vector3(-8.134,.094,1.186),c+Vector3(8.134,.094,1.186),8,RUST)
		for j in 7:
			var p := c+Vector3(2.233*(j-3.),-.182,1.15)
			beam(p,p-Vector3(0,1.835,2.43),.187,STEEL)
			k.place("lamp" if j%3 else "steel",p,Vector3(.817,.073,.145),POUR)
	for j in 9:
		var x := (j-4)*1.291
		var p := Vector3(x,12.06,front+.562)
		k.place("steel",p,Vector3(1.384,6.451,.422),COKE)
		var h := rng.randf_range(1.674,4.171)
		var vents := p+Vector3(0,-.774,.251)
		k.place("lamp" if j%4!=number%4 else "stone",vents,Vector3(.723,h,.076),POUR if j%2 else BURNT)
		for v in 5:
			var bar := vents+Vector3(0,(v-2)*.69,.061)
			k.place("steel",bar,Vector3(.907,.087,.161),SLAG)
		beam(p+Vector3(-.549,-3.65,.673),p+Vector3(-.549,4.03,.871),.193,STEEL)
	for side: int in [-1,1]:
		for j in 6:
			var c := Vector3(5.76*side,1.942+j*2.61,front+1.18)
			k.place("flaking",c,Vector3(1.74,2.729,.631),oxide(j))
			k.place("steel",c,Vector3(1.811,.326,.751),SLAG)
		ladder(6.79*side,front+2.97,1.099,17.462)
	var signboard := Vector3(0.,s.y-1.02,front+1.168)
	k.place("steel",signboard,Vector3(10.58,2.838,.332),COKE)
	label(signboard+Vector3.BACK*.22,1.84,"CAST   01" if number%2==0 else "CAST   02",GOLD)


func oxide(i: int) -> String:
	return FLAKE[(i+number)%6]


func foot_level(j: int) -> float:
	return 13.464+sin(number+j*3.71)*3.629


func stack(index: int) -> void:
	var deck := Vector3(0,s.y+.31,0)
	for side: int in [-1,1]:
		var middle := deck+Vector3(side*4.187,0.,-4.72+side*1.49)
		var height := 12.77+side*5.82+index*4.92
		for j in 8:
			var t := (j+.5)/8.
			var r := 3.623-1.21*t
			var p := middle+Vector3.UP*height*t
			k.place("patinated",p,Vector3(r,height/8.+.037,r),oxide(j))
			k.place("patinated",p-Vector3.UP*(height/16.),Vector3(r+.232,.239,r+.232),STEAM)
			if j in [3,6]:
				k.place("patinated",p,Vector3(r+.16,.219,r+.16),COKE)
			if j==7:
				k.place("beacon",p+Vector3.UP*height*.056,Vector3(2.563,.55,2.563),POUR)
		var tip := middle+Vector3.UP*height
		for n in 9:
			var offset := Vector3.RIGHT.rotated(Vector3.UP,n*TAU/9.)*1.436
			var a := tip+offset
			beam(a-Vector3.UP*2.136,a+Vector3.UP*rng.randf_range(.277,1.61),.162,COKE)
		wire(tip-Vector3.UP*2.28,deck+Vector3(-side*6.02,0,7.),1.472,.089)
		var s0 := deck+Vector3(4.46*side,.17,8.561)
		var end := s0+Vector3(1.128*side,5.47+index,1.714)
		beam(s0,end,.343,SLAG)
		beam(s0-Vector3.BACK*3.83,end-Vector3.UP*1.64,.192,STEEL)
		for j in 4:
			var q := s0.lerp(end,.44+j*.131)
			k.place("steel",q,Vector3(.683,.186,.672),GOLD)
		k.place("beacon",end,Vector3.ONE*.444,RED)
	gantry(deck+Vector3(-6.873,.021,4.82),deck+Vector3(6.873,.021,4.82),1.63,13,.22,RUST)


func taps() -> void:
	var center := Vector3(.0,3.941,s.z*.5+.74)
	k.place("flaking",center+Vector3.DOWN*2.161,Vector3(9.963,9.518,1.23),SLAG)
	k.place("steel",center,Vector3(7.827,4.952,1.372),COKE)
	for j in 13:
		var p := center+Vector3((j-6)*.512,-.763,.784)
		var h := 2.41+sin(j*3.736+number)*1.197
		k.place("lamp",p,Vector3(.421,h,.129),FIRE if j==3 or j==10 else POUR)
		beam(p+Vector3(-.261,-1.521,.146),p+Vector3(-.261,3.022,.146),.112,SLAG)
		for n in 3:
			k.place("steel",p+Vector3(0,n*.561-1.,.087),Vector3(.561,.09,.182),oxide(n))
	for side: int in [-1,1]:
		var p := center+Vector3(side*4.11,-.141,1.288)
		beam(p-Vector3.UP*4.285,p+Vector3.UP*2.,.518,oxide(2),"patinated")
		for j in 4:
			k.place("patinated",p+Vector3.UP*(1.-j*.961),Vector3(.696,.187,.696),STEEL)
		beam(p-Vector3.UP*.386,p+Vector3(1.652*side,-1.61,1.774),.43,COKE,"steel",.691)
		for j in 6:
			var tooth := center+Vector3(side*(.337+j*.611),1.837,.983)
			beam(tooth,tooth+Vector3(side*.231,-.291-j*.136,.514),.271,IRON,"steel",.573)


func rim() -> void:
	for side: int in [-1,1]:
		for j in 7:
			var p := Vector3((j-3)*2.184,6.66,side*(s.z*.5+.36))
			var h := 14.+rng.randf_range(-1.72,2.239)
			k.place("flaking",p,Vector3(2.243,h,.346),oxide(j),
				Basis(Vector3.BACK,rng.randf_range(-.113,.106)))
			var cap := p+Vector3(0,h*.5,.37*side)
			beam(cap-Vector3.UP*3.4,cap+Vector3(.59,rng.randf_range(.56,3.917),.316*side),.361,IRON)
			if j%2:
				beam(p+Vector3(-1.29,-5.32,.291*side),p+Vector3(1.217,5.327,.763*side),.452,SLAG)
	if number%4==0:
		var deck := Vector3(0,s.y+.873,0)
		k.place("steel",deck,Vector3(7.11,.417,8.247),COKE)
		for side: int in [-1,1]:
			for end: int in [-1,1]:
				var a := deck+Vector3(side*3.01,0,end*3.34)
				beam(a,a+Vector3.UP*4.68,.318,STEAM)
			var h := deck+Vector3(side*3.07,4.27,0.)
			k.place("steel",h,Vector3(.41,.521,7.821),oxide(side+2))
			k.place("lamp",h+Vector3.BACK*3.91,Vector3(.341,.193,.123),POUR)
		for j in 6:
			k.place("steel",deck+Vector3((j-2.5)*1.246,4.57,.43),Vector3(1.31,.22,8.92),oxide(j),
				Basis(Vector3.RIGHT,.093))


func outlet() -> void:
	var p := Vector3(0,s.y*.47,s.z*.5+.452)
	for j in 6:
		var q := p+Vector3((j-2.5)*1.149,.33*sin(j*1.76),.0)
		k.place("patinated",q,Vector3(.798,7.601,.811),SLAG)
		k.place("patinated",q+Vector3.UP*3.211,Vector3(.919,.881,.936),RUST)
		k.place("patinated",q+Vector3.DOWN*2.278,Vector3(.921,.677,.956),POUR)
	k.place("steel",p+Vector3(0,1.264,.57),Vector3(7.851,1.617,.41),COKE)
	label(p+Vector3(0,1.264,.81),.852,"QUENCH    /    3",FIRE)


func capacitors() -> void:
	for side: int in [-1,1]:
		for j in 3:
			var p := Vector3(3.19*side,3.322,(j-1)*1.864)
			k.place("patinated",p,Vector3(1.41,7.441,1.41),SLAG)
			for n in 9:
				k.place("patinated",p+Vector3.UP*(3.-n*.741),Vector3(1.59,.232,1.59),STEEL if n%3 else "657344")
			k.place("beacon",p+Vector3.UP*3.812,Vector3(.88,.69,.88),"98c241")
