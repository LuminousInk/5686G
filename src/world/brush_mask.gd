extends RefCounted

# Generate one shared coverage mask from forked stems. RGB stores branch lighting.
const SIZE := 256
var rng := RandomNumberGenerator.new()
var image := Image.create_empty(SIZE,SIZE,false,Image.FORMAT_RGBA8)


func generate() -> ImageTexture:
	rng.seed = 35062
	for i in 35:
		var tilt := rng.randf_range(-1.31,1.31)
		var base := Vector2(128+rng.randf_range(-26,26),-1)
		branch(base,tilt,rng.randf_range(48,73)*(1.0-absf(tilt)*.15),4)
	image.fix_alpha_edges()
	image.generate_mipmaps()
	return ImageTexture.create_from_image(image)


func branch(start: Vector2, angle: float, length: float, depth: int) -> void:
	var delta := Vector2.DOWN.rotated(angle)*length
	var finish := start+delta
	var brightness := rng.randf_range(.48,.98)
	for i in ceili(length):
		var point := start+delta*(i/length)
		var x := roundi(point.x)
		var y := roundi(point.y)
		if x<4 or y<0 or x>=SIZE-4 or y>=SIZE-4:
			continue
		var value := .31 if depth>1 else brightness
		image.set_pixel(x,y,Color(value,value,value))
		if depth>2:
			image.set_pixel(x+1,y,Color(.27,.27,.27))
		elif depth<2 and rng.randf()<.65:
			for j in 6:
				image.set_pixel(x+rng.randi_range(-3,3),y+rng.randi_range(0,3),Color(value,value,value))
	if depth>0:
		branch(finish,angle*.67+rng.randf_range(-.5,.5),length*.71,depth-1)
		branch(finish-delta*.31,angle+rng.randf_range(-1.1,1.1),length*.57,depth-1)
		branch(finish-delta*.46,angle+rng.randf_range(-1.2,1.2),length*.59,depth-1)
