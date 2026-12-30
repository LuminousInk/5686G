extends RefCounted

# An atlas of pre-rotated masks, made on demand. Axis points from heel to toe.
# A stamp has left/right instep and heel blocks, or staggered tyre tread.
const SIZE := 32
const ANGLES := 48
const HALF := Vector2i(16,16)
var cache := {}
var ink := Image.create_empty(SIZE,SIZE,false,Image.FORMAT_RGH)


func turn(axis: Vector2, side: int) -> Image:
	var angle := posmod(roundi((axis.angle()+PI*.5)*ANGLES/TAU),ANGLES)
	var key := 3*angle+1+side
	if cache.has(key):
		return cache[key]
	var dir := Vector2.UP.rotated(angle*TAU/ANGLES)
	var right := Vector2(-dir.y,dir.x)
	var mask := Image.create_empty(SIZE,SIZE,false,Image.FORMAT_LA8)
	for y in SIZE:
		for x in SIZE:
			var local := Vector2(x-15.5,y-15.5)
			var d := Vector2(local.dot(right),local.dot(dir))
			if tread(d) if side==0 else sole(d,side):
				mask.set_pixel(x,y,Color.WHITE)
	cache[key] = mask
	return mask


static func sole(d: Vector2, side: int) -> bool:
	var along := d.y
	var across := d.x*side
	if along< -12.5 or along>13. or absf(across)>5.5:
		return false
	if along< -3.8:
		# Scalloped heel with a dovetail at the arch.
		var n := Vector2((across-.4)/4.6,(along+7.4)/5.1)
		return n.length_squared()<1. and absf(along+7.8)>.59
	if along< -.6:
		return across>1.4 and across<3.95
	var taper := maxf(.0,along-7.)/6.
	if absf(across+.37)>5.25*sqrt(maxf(.0,1.-taper*taper)):
		return false
	if across< -3.2 and along<1.8:
		return false
	return fposmod(along+.53*absf(across),3.34)>.88 and absf(across)>.47


static func tread(d: Vector2) -> bool:
	if absf(d.x)>10.5 or absf(d.y)>5.:
		return false
	var bar := fposmod(d.y+.36*absf(d.x)+1.8*signf(d.x),6.)
	var groove := absf(absf(d.x)-5.2)
	return absf(d.x)>.68 and groove>.74 and bar>1.31
