extends "res://world/population/pilgrim_kit.gd"

# The old draw well is east of the nave axis. Leave the route from the
# south gate to Mother Superia clear, including the turn into the ward.
const OCHRE := "b87144"
const DARK := "372923"
const ROPE := "b59059"
const RIM := ["c8ac88","b59672","b58257","ae8763","cca987","d1b691"]
const LEAF := ["768352","687248","9e995c","53705a","474c39"]
const RADII := [1.031,1.024,1.07,1.041]
const WIDE := [.416,.354,.388,.493]


func fill(yard) -> void:
	begin(yard,169409)
	var p := at(54.826,-17.819)
	apron(p)
	stonework(p)
	windlass(p,Basis(Vector3.UP,.417))
	meals()
	shade()
	end()


func apron(p: Vector3) -> void:
	# The remnants of an eight-point tile pattern radiate into the dust.
	for ring in 5:
		var n := 32 if ring>1 else 24
		var radius := 1.491+.391*ring
		for i in n:
			var worn := rng.randf()
			if worn<.058*ring:
				continue
			var b := Basis(Vector3.UP,(i+.5*(ring%2))*TAU/n)
			var q := p+b.z*radius
			var base := at(q.x,q.z,-.047-.019*worn)
			var tone: String = RIM[(i*5+ring)%6]
			if ring==0 or ring==4:
				tone = OXIDE if i%4 else LINEN
			elif i%(n/8)==0:
				tone = OCHRE if ring%2 else TABARD
			elif ring==2 and i%2:
				tone = "785642"
			var w := 2.*radius*tan(PI/n)
			var axis := b*Basis(Vector3.BACK,.031*sin(i))
			k.place("flaking",base,Vector3(w-.012,.179,.375),tone,axis)
	site.dust.gather(site,p.x,p.z,3.763,58)


func stonework(p: Vector3) -> void:
	var wall := CylinderShape3D.new()
	wall.radius = 1.272
	wall.height = 1.087
	var owner_id: int = site.body.create_shape_owner(site.body)
	site.body.shape_owner_set_transform(owner_id,Transform3D(Basis.IDENTITY,p+Vector3.UP*.47))
	site.body.shape_owner_add_shape(owner_id,wall)
	# A dark inner lining keeps the ground out of sight inside the curb.
	k.place("patinated",p+Vector3.UP*.148,Vector3(1.941,.062,1.941),"192121")
	k.place("patinated",p+Vector3.UP*.184,Vector3(1.666,.038,1.666),"325051")
	for j in 4:
		var n := 16 if j<3 else 20
		var r: float = RADII[j]
		for i in n:
			var b := Basis(Vector3.UP,(i+.5*(j%2))*TAU/n)
			var q := p+b.z*r
			var w := 2.*r*tan(PI/n)
			var h := .257 if j<3 else .223
			var y := .117+j*.263
			var tone: String = RIM[(i*5+j*3)%6] if j==3 else QUARRY[(i+5*j)%7]
			k.place("stone",q+b.y*(y-.012),Vector3(w*1.171,h+.02,.243),"685040",b)
			var axis := b*Basis(Vector3.BACK,.023*sin(i*1.81))
			k.place("flaking",q+b.y*(y+rng.randfn(.0,.008)),Vector3(w*1.074,h,WIDE[j]),tone,axis)
	# A small metal cup, left at the water level mark on the front lip.
	var cup := p+Vector3(-.38,1.105,.939)
	k.place("patinated",cup,Vector3(.167,.179,.167),STEEL)
	k.place("patinated",cup+Vector3.UP*.091,Vector3(.144,.009,.144),DARK)
	beam(cup+Vector3(.022,.06,0),cup+Vector3(.166,.06,0),.022,IRON)
	beam(cup+Vector3(.166,.06,0),cup+Vector3(.068,-.058,0),.021,IRON)


func windlass(p: Vector3,b: Basis) -> void:
	var t := p+b.y*2.831
	var centre := p+b.y*2.208
	var axis := b*Basis(Vector3.BACK,PI*.5)
	for side: int in [-1,1]:
		var d := b.x*1.024*side
		var base := p+d+b.y*.849
		beam(base,t+d+b.y*.273,.227,OAK,"timber")
		site.shape(base+b.y*1.037,Vector3(.246,2.112,.247),b)
		for y: float in [1.157,1.369,2.208,2.774]:
			k.place("steel",p+d+b.y*y,Vector3(.251,.125,.257),IRON,b)
		beam(t+d-b.y*.498,t+d*.513,.126,COAL,"timber")
		k.place("patinated",centre+d*1.149,Vector3(.307,.097,.309),RUST,axis)
		k.place("patinated",centre+d*.513,Vector3(.364,.086,.364),IRON,axis)
	beam(t-b.x*1.406,t+b.x*1.406,.191,OAK,"timber")
	k.place("patinated",centre,Vector3(.223,2.739,.223),COAL,axis)
	for i in 20:
		var c := centre+b.x*(i-9.5)*.043
		k.place("patinated",c,Vector3(.298,.039,.298),ROPE if i%4 else OCHRE,axis)
	var handle := centre+b.x*1.334
	var crank := handle+b*Vector3(.0,-.393,.229)
	beam(handle,crank,.068,IRON)
	beam(crank,crank+b.x*.276,.087,OAK,"timber")
	var knot := centre+b*Vector3(-.147,-.811,.144)
	beam(knot,knot+b.y*.813,.041,ROPE,"patinated")
	var bucket := knot-b.y*.444
	for side: int in [-1,1]:
		beam(knot,bucket+b*Vector3(side*.226,.132,.0),.028,IRON)
	k.place("patinated",bucket,Vector3(.457,.468,.457),OAK,b)
	for y: float in [-.167,.141,.233]:
		k.place("patinated",bucket+b.y*y,Vector3(.485,.038,.485),IRON,b)
	k.place("patinated",bucket+b.y*.254,Vector3(.409,.008,.409),DARK,b)
	crossing(t+b*Vector3(0,.118,.119),.417,.686,OXIDE)


func meals() -> void:
	# Leave the whole east promenade free behind the serving hatch.
	var b := Basis(Vector3.UP,-PI*.5)
	var p := at(65.012,-24.397)
	var tray := p+b.y*.917
	for side: int in [-1,1]:
		var leg := p+b.x*side*1.226
		k.place("flaking",leg+b.y*.414,Vector3(.319,.923,.816),QUARRY[3],b)
	for j in 4:
		k.place("timber",tray+b.z*(j-1.5)*.253,Vector3(3.279,.104,.244),SCRAP[j],b)
	site.shape(p+Vector3.UP*.494,Vector3(3.233,.945,.933),b)
	for j in 5:
		var pot := tray+b*Vector3(-1.227+.305*j,.091,.162+.142*sin(j*3.73))
		k.place("round",pot,Vector3(.283,.164,.283),LINEN,b)
		k.place("patinated",pot+b.y*.068,Vector3(.238,.024,.237),OCHRE,b)
	var tin := tray+b*Vector3(.793,.301,-.072)
	k.place("patinated",tin,Vector3(.573,.495,.573),IRON)
	for y: float in [.247,-.198]:
		k.place("patinated",tin+b.y*y,Vector3(.599,.058,.599),STEEL)
	k.place("patinated",tin+b.y*.292,Vector3(.167,.078,.167),DARK)
	beam(tin+b.y*.19,tin+b*Vector3(.047,.636,.322),.041,OAK,"timber")
	site.hire("porter-pecos-2","Sister Nena",66.132,-24.739,-1.513,
		"One tin goes to the ward. The rest is supper.|Go on, take the crisp ones. They keep on the road.","lunch","food")
	for z: float in [-15.188,-29.449]:
		var foot := at(66.815,z)
		var seat := foot+Vector3.UP*.538
		for side: int in [-1,1]:
			var q := foot+b.x*.971*side
			k.place("flaking",q+b.y*.214,Vector3(.319,.552,.519),QUARRY[4],b)
		k.place("timber",seat,Vector3(2.638,.15,.613),OAK,b)
		site.shape(foot+b.y*.304,Vector3(2.618,.637,.603),b)


func shade() -> void:
	for pos: Vector2 in [Vector2(66.97,-20.7),Vector2(67.12,-33.75),
			Vector2(41.221,-10.441),Vector2(41.181,-18.993),Vector2(41.437,-36.841)]:
		var p := at(pos.x,pos.y)
		for j in 3:
			var h := .194*j+.094
			var d := .513+.112*j
			k.place("patinated",p+Vector3.UP*h,Vector3(d,.211,d),OXIDE if j!=1 else OCHRE)
		k.place("patinated",p+Vector3.UP*.593,Vector3(.694,.029,.694),DARK)
		site.shape(p+Vector3.UP*.302,Vector3(.563,.614,.597))
		for j in 9:
			var b := Basis(Vector3.UP,j*2.4)
			var height := rng.randf_range(.429,.982)
			var leaf := p+b*Vector3(.0,.57+.33*height,.218)
			var angle := b*Basis(Vector3.RIGHT,.877 if j<4 else .476)
			k.place("sprig",leaf,Vector3(.549,height,.72),LEAF[j%5],angle)
