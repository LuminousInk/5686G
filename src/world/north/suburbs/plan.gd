extends RefCounted

# Depot-relative XZ metres, as in cities/plan.gd. Front is local +Z on
# prepared architecture. Archive references identify sources, never raw scenes.
const RUIN := "LS-8433035F49"
const CABIN := "LS-C1CF633715"
const SOURCES := {RUIN:"roblox:328900553", CABIN:"roblox:103871163110674"}
const HALF_LOT := Vector2(4,5)
# North to south, west to east. R = Empty Ruined House, C = the structural
# group of Old Furnished. Surviving pairs face each other across the street.
# The first two feeders meet surveyed road segments, the last meets the end
# of the Waco approach. No changes to the through routes or city census.
const BLOCKS := {
	# Haslet approach. The wide central passage connects both streets
	# through the back lane. Drives face in from the two ends of each row.
	"fort_worth":{
		"place":"Haslet","city":"dfw","centre":Vector2(-3040,-6574),"street":22.,"bend":75.,
		"frontage":[[-65,-51,-37,-23,-9,9,23,37,51,65],[-65,-51,-37,-23,-9,9,23,37,51,65]],
		"setbacks":[[13,13,12,12,12,14,13,12,12,13],[12,13,13,12,12,12,13,13,12,12],
			[12,12,13,13,12,12,12,13,13,12],[13,13,14,12,12,12,12,13,14,14]],
		"join":Vector2(-2940.333333,-6596),"entry":Vector2(1,-1),
		"rows":["RRRCRRRRCC","RRCCRRRCCR","RRRRRCRRRC","CRRRRCCRRR"]
	},
	# Bear Creek Ranch approach. Two offset cuts lead through the alley
	# behind the remaining pairs. The south street stops short of old lots.
	"dallas":{
		"place":"Bear Creek Ranch","city":"dfw","centre":Vector2(-412,-5953),"street":22.,"bend":75.,
		"frontage":[[-64,-50,-36,-22,-8,6,20,34,48,62],[-62,-48,-34,-20,-6,8,22,36,50,64]],
		"setbacks":[[12,12,13,13,13,14,12,14,13,14],[12,12,13,12,12,12,13,13,12,12],
			[13,12,12,12,12,13,12,12,13,13],[13,12,15,12,12,12,14,14,13,13]],
		"join":Vector2(-536.388889,-5975),"entry":Vector2(-1,-1),
		"rows":["CCRRCRRRRR","RCRRCCRRRR","RRRCCRRRCR","CRRCRRRRRC"]
	},
	# Crawford approach. Deeper yards and two through drives let carts
	# reach the alley without using the entrance on the east return.
	"waco":{
		"place":"Crawford","city":"waco","centre":Vector2(-849,-1556),"street":27.,"bend":43.,
		"frontage":[[-30,-16,-2,13,28],[-29,-14,1,16,31]],
		"setbacks":[[14,13,12,13,15],[13,12,12,13,13],[13,13,12,12,13],[15,14,12,12,14]],
		"join":Vector2(-806,-1495),"entry":Vector2(1,1),
		"rows":["RRRCR","CRRCC","RRRRC","RCRRR"]
	}
}


static func bound(references: Dictionary) -> bool:
	for code: String in SOURCES:
		var record = references.get(code)
		if not record is Dictionary:
			return false
		if record.get("provider_id")!=SOURCES[code] or record.get("kind")!="building":
			return false
		if record.get("size")!=[8.,4.5,10.]:
			return false
	return true


static func corridor(kind: String, start: Vector2, end: Vector2, width: float) -> Dictionary:
	return {"kind":kind,"start":start,"end":end,"width":width}


static func layout(id: String) -> Dictionary:
	if not BLOCKS.has(id):
		return {}
	var block: Dictionary = BLOCKS[id]
	var centre: Vector2 = block.centre
	var street: float = block.street
	var bend: float = block.bend
	var corner: Vector2 = centre+block.entry*Vector2(bend,street)
	var paths := [corridor("approach",block.join,corner,6.)]
	# A continuous one-block circuit with the back lane through its middle.
	for side: float in [-1.,1.]:
		var turn := centre+Vector2(side*bend,0)
		paths.append(corridor("turn",turn-Vector2(0,street),turn+Vector2(0,street),6.))
		var at := centre+Vector2(0,side*street)
		paths.append(corridor("street",at-Vector2(bend,0),at+Vector2(bend,0),6.))
	paths.append(corridor("alley",centre-Vector2(bend,0),centre+Vector2(bend,0),3.6))
	var outer := bend+4.5
	for side: float in [-1.,1.]:
		var across := centre+Vector2(side*outer,0)
		paths.append(corridor("walk",across-Vector2(0,street+5.3),across+Vector2(0,street+5.3),1.6))
	if id=="fort_worth":
		paths.append(corridor("cut",centre-Vector2(0,17.5),centre+Vector2(0,17.5),2.4))
	if id=="dallas":
		for side: float in [-1.,1.]:
			paths.append(corridor("cut",centre+side*Vector2(29,17.5),centre+side*Vector2(29,0),1.6))
	var lots := []
	for row in 4:
		var front := 1. if row%2==0 else -1.
		var curb := centre.y+(-street if row<2 else street)
		var walk := curb-front*4.5
		paths.append(corridor("walk",Vector2(centre.x-outer,walk),Vector2(centre.x+outer,walk),1.6))
		var frontage: Array = block.frontage[row/2]
		for col in frontage.size():
			var x: float = centre.x+frontage[col]
			var position := Vector2(x,curb-front*block.setbacks[row][col])
			var code := RUIN if block.rows[row][col]=="R" else CABIN
			var address := "north_%s_%d_%02d"%[id,row+1,col+1]
			# Side drives leave the centre of each frontage open for pedestrians.
			var on_right := row<2
			if id=="fort_worth":
				on_right = col<5
			elif id=="dallas":
				on_right = col>=(3 if row<2 else 7)
			var drive := x+(5.5 if on_right else -5.5)
			var through := id=="waco" and ((row==1 and col==0) or (row==2 and col==4))
			var back := centre.y if through else position.y
			paths.append(corridor("drive",Vector2(drive,curb-front*3.),Vector2(drive,back),2.6))
			paths.append(corridor("foot",Vector2(x,walk),position+Vector2(0,front*5.3),1.1))
			lots.append({"instance_id":address,"ls_tag":code,"xz":position,"front":Vector2(0,front),
				"curb":Vector2(x,curb),"drive":Vector2(drive,position.y)})
	return {"id":id,"place":block.place,"city":block.city,"lots":lots,"paths":paths}


# Terrain3D/Jolt and relief.grade use opposite diagonals on the 8 m lattice.
static func heights(profile, p: Vector2, cache: Dictionary) -> Vector2:
	var step: int = profile.STEP
	var q := p+Vector2(profile.depot.x,profile.depot.z)
	var a := (q/step).floor()*step
	var uv := (q-a)/step
	var nw: float = profile.node_height(a.x,a.y,cache)
	var ne: float = profile.node_height(a.x+step,a.y,cache)
	var sw: float = profile.node_height(a.x,a.y+step,cache)
	var se: float = profile.node_height(a.x+step,a.y+step,cache)
	var jolt := nw*(1.-maxf(uv.x,uv.y))+se*minf(uv.x,uv.y)
	jolt += ne*maxf(uv.x-uv.y,0.)+sw*maxf(uv.y-uv.x,0.)
	return Vector2(profile.grade(q.x,q.y,cache),jolt)-Vector2.ONE*profile.depot.y


# Fit a single support plane. No nonuniform scaling or terrain edits.
static func support(profile, lot: Dictionary, cache: Dictionary) -> Dictionary:
	var p: Vector2 = lot.xz
	var rise := Vector2.ZERO
	var mean := 0.
	for sx: float in [-1.,1.]:
		for sz: float in [-1.,1.]:
			var corner := Vector2(sx,sz)*HALF_LOT
			var h := heights(profile,p+corner,cache)
			var weight := (h.x+h.y)*.125
			mean += weight
			rise += Vector2(sx,sz)*weight/HALF_LOT
	var up := Vector3(-rise.x,1.,-rise.y).normalized()
	var yaw := 0. if lot.front.y>0 else PI
	var basis := Basis(Quaternion(Vector3.UP,up))*Basis(Vector3.UP,yaw)
	var low := INF
	var high := -INF
	# All pad edges and lattice diagonals intersect at integer metre samples.
	for ix in range(-4,5):
		for iz in range(-5,6):
			var delta := Vector2(ix,iz)
			var h := heights(profile,p+delta,cache)
			var plane := mean+rise.dot(delta)
			low = minf(low,minf(h.x,h.y)-plane)
			high = maxf(high,maxf(h.x,h.y)-plane)
	var foot := Vector3(p.x,mean+low-.005,p.y)
	return {"pose":Transform3D(basis,foot),"slope":rise.length(),"burial":high-low+.005}
