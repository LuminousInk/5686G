extends RefCounted

# Compressed precincts around the atlas centres. Parameters are long radius,
# short radius and bearing, in metres and degrees in the depot XZ plane.
# These land uses are fictional. Major street bearings come from TIGER.
const ZONES := {
	"dfw":[
		["exchange",-2570,-5890,440,235,-20],
		["freight",-1990,-5910,490,210,-12],
		["bank",-1120,-6400,510,280,-26],
		["freight",-874,-5690,430,255,-21],
		["market",-1710,-5290,590,190,14]],
	"austin":[
		["bank",120,3500,330,210,8],
		["market",-120,3040,440,195,-34],
		["freight",546,3620,390,220,21]],
	"waco":[
		["exchange",-116,-1930,325,186,-32],
		["freight",198,-1600,366,170,-31]],
	"antone":[
		["market",-926,7090,395,277,-9],
		["freight",-1175,6760,440,148,68],
		["exchange",-660,6500,300,174,18]]
}

var zones := []
var lanes := {}
var major := {}


func setup(id: String, atlas: Dictionary) -> void:
	for row in ZONES[id]:
		zones.append([row[0],Vector2(row[1],row[2]),Vector2(row[3],row[4]),-deg_to_rad(row[5])])
	# Store bounded segments in a worker-local index. The city atlas already
	# clips and simplifies these shared boundaries. Never read scene nodes here.
	for kind in ["roads","edges"]:
		for line in atlas[kind]:
			var a := Vector2(line[0],line[1])
			for i in range(2,line.size(),2):
				var b := Vector2(line[i],line[i+1])
				var n := maxi(1,ceili(a.distance_to(b)/32.))
				for j in n:
					var from := a.lerp(b,float(j)/n)
					var to := a.lerp(b,float(j+1)/n)
					var bin := Vector2i(((from+to)/96.).floor())
					if not lanes.has(bin):
						lanes[bin] = []
					var segment := Vector4(from.x,from.y,to.x,to.y)
					lanes[bin].append(segment)
					if kind=="roads":
						major[segment] = true
				a = b


func use_at(p: Vector2) -> String:
	for zone in zones:
		var offset: Vector2 = p-zone[1]
		if (offset.rotated(zone[3])/zone[2]).length_squared()<1.:
			return zone[0]
	return "residential"


func frontage(p: Vector2, angle: float, fallback: int) -> int:
	# Local +Z faces right of the atlas tangent. Open the ruined side towards
	# the closest parallel lane, preserving a back wall on the alley side.
	var right := Vector2(-sin(angle),cos(angle))
	var bin := Vector2i((p/48.).floor())
	var best := 32.*32.
	var face := fallback
	for x in range(-1,2):
		for y in range(-1,2):
			var cell := bin+Vector2i(x,y)
			if not lanes.has(cell):
				continue
			for s: Vector4 in lanes[cell]:
				var point := Geometry2D.get_closest_point_to_segment(p,Vector2(s.x,s.y),Vector2(s.z,s.w))
				var v := point-p
				var distance := v.length_squared()
				if distance>=best:
					continue
				var side := v.dot(right)
				if side*side<distance*.64:
					continue
				best = distance
				face = 1 if side>0 else -1
	return face


func zone_lot(lot: Array) -> void:
	var use := use_at(Vector2(lot[0]))
	var face := frontage(Vector2(lot[0]),lot[5],-1 if lot[3]&16 else 1)
	lot[3] = (lot[3] & ~16) | (16 if face<0 else 0)
	lot.append(use)
	lot.append(face)


func buildable(p: Vector2) -> bool:
	var bin := Vector2i((p/48.).floor())
	for x in range(-1,2):
		for y in range(-1,2):
			for s: Vector4 in lanes.get(bin+Vector2i(x,y),[]):
				var nearest := Geometry2D.get_closest_point_to_segment(p,Vector2(s.x,s.y),Vector2(s.z,s.w))
				if p.distance_to(nearest)<(16. if major.has(s) else 11.):
					return false
	return true
