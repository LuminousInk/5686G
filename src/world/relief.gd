extends RefCounted

# The atlas origin remains downtown San Antonio. Only the simulation origin moves.
const SCALE := 28.95216
const DATUM := 220.0
var grid := FileAccess.get_file_as_bytes("res://world/texas.bin")
var depot: Vector3
var crossings: Array[Vector3] = []


func _init(plan: Dictionary) -> void:
	depot = Vector3(plan.yard_origin[0],0,plan.yard_origin[1])
	for station in plan.stations:
		if station.type not in ["bridge","scrapyard"]:
			continue
		for p in plan.i35:
			if p[1]==-station.north:
				crossings.append(Vector3(p[0],sample(p[0],p[1]),p[1]))
				break


# Bilinear lookup on the same signed 32 m grid as the offline atlas.
func sample(x: float, z: float) -> float:
	var col := clampf((x+2528)/32,0,157.99999)
	var row := clampf((z+14208)/32,0,456.99999)
	var i := (int(row)*159+int(col))*2
	var u := col-floorf(col)
	var top := lerpf(grid.decode_s16(i),grid.decode_s16(i+2),u)
	var bottom := lerpf(grid.decode_s16(i+318),grid.decode_s16(i+320),u)
	return (lerpf(top,bottom,row-floorf(row))-DATUM)/SCALE


func grade(x: float, z: float) -> float:
	var radius := maxf(absf(x-depot.x),absf(z-depot.z))
	if radius<116:
		return 0.0
	var h := sample(x,z)*smoothstep(116,192,radius)
	for bridge in crossings:
		var d := maxf(absf(x-bridge.x),absf(z-bridge.z))
		if d<160:
			return lerpf(bridge.y,h,smoothstep(75,160,d))
	return h


# Local bridge cuts taper into the source relief beyond the crossing.
func channel(x: float, origin: Vector3) -> float:
	var dx := x-origin.x
	return origin.z+sin(dx*.014)*42.0+sin(dx*.039)*7.0
