extends "res://archive/forecourts/site.gd"

# Park along the west shoulder for pie on the way to Pike's board.
# Local +Z faces I-35, +X points north.
const Y := -6.94
const TILE := "588780"
const RED := "b34736"
const CREAM := "f4dcac"


func schedule() -> void:
	position = Vector3(-22.8,Y-get_parent().position.y,-64)
	rotation_degrees.y = 90
	stream.steps.append(diner)
	stream.steps.append(patio)
	stream.steps.append(parking)


func diner() -> void:
	dust(Vector3(.35,2.35,1.32),Vector3(6.3,3.6,8.5),.014)
	slab(Vector3(0,-.16,0),Vector3(17.8,.32,12.05),"b7a287")
	# Both rounded corner meshes carry their own feet. Support the elevated
	# tiled spans and the projecting kitchen between them, below the floor mesh.
	slab(Vector3(.79,.326,0),Vector3(6.51,.675,11.15),"886650",true,"brick")
	slab(Vector3(-3.21,.326,-2.32),Vector3(1.5,.675,3.14),"886650",true,"brick")
	for side in [-1.,1.]:
		trim(Vector3(.79,.539,5.59*side),Vector3(6.61,.116,.11),TILE)
	item("eats",0,0,0)
	# Keep the original booths, kitchen, stools and wraparound glass.
	# The doorway is 1.17 m clear. Land the ramp on the existing sill.
	slab(Vector3(0,.397,6.14),Vector3(3.4,.794,1.12),TILE)
	ramp(0,.794,6.7,3.36,3.45,.92)
	item("hood",0,3.02,5.827,0,false)
	item("neon",6.89,0,5.47,-7)
	# Original cup, coffee pot and toaster offsets relative to the shop.
	item("pie",2.58,1.559,4.38,43,false)
	item("mug",3.11,1.559,4.29,-36,false)
	item("pot",3.426,1.73,-2.736,-83,false)
	item("toaster",-.075,1.742,-.521,179,false)
	item("mug",-1.335,1.742,-.246,-47,false)
	trim(Vector3(.64,3.48,-.21),Vector3(1.73,.44,.092),TILE)
	trim(Vector3(2.46,3.46,3.45),Vector3(1.73,.46,.092),TILE)
	fixture(Vector3(.64,3.22,-.21),"ffd597")
	fixture(Vector3(2.46,3.19,3.45),"ffe1b1")


func patio() -> void:
	item("patio",-6.3,0,3.88,12)
	item("deckseat",-7.57,0,3.49,-101)
	item("deckseat",-5.04,0,4.46,65)
	item("trike",-7.52,0,5.33,4)
	item("flamingo",-8.28,0,5.36,-55)
	item("dessert",-6.78,0,.68,153)
	item("bin",-6.88,0,-4.16,-4)
	item("debris",-5.52,.012,-2.68,-8,false)
	item("moto",6.95,0,2.45,79)
	item("bike",5.05,0,.12,-89)
	item("phone",6.91,0,-3.36,91)
	item("lamp",8.13,0,-.65,173)
	for x in [-8.59,8.59]:
		for z in [-4.84,-1.35,2.31,5.68]:
			slab(Vector3(x,.42,z),Vector3(.2,.84,.2),RED,true,"drum")
			trim(Vector3(x,.61,z),Vector3(.215,.11,.215),CREAM,"drum")


func parking() -> void:
	var lane = preload("res://archive/forecourts/pavement.gd").new(self,"capitol")
	lane.paint([[-5.8,-81],[-5.8,-46],[-12,-51],[-16.78,-55.1],
		[-16.78,-72.9],[-12,-76]],"827971")
	for z in [-74.,-67.9,-59.9,-53.8]:
		lane.rect(-12.08,z,4.8,.104,"ead9b1")
	for x in [-13.,-12.2,-11.4,-10.6,-9.8,-9.]:
		lane.rect(x,-65.45,.35,2.9,"d8b079")
	lane.publish()
	for at in [[-15,-73],[-19,-73.4],[-24,-73.23],[-29.6,-59],[-27,-54.4],[-16,-54.3]]:
		brush("capitol",at[0],at[1],.52)
