extends "res://archive/forecourts/site.gd"

# Austin branch, on the east side of I-35. Local +Z is the storefront.
# Do not alias Round Rock's two thin wall slots or its permanent Garden room.
const RED := "ae3929"
const HONEY := "e4b350"
const MILK := "e7d9b4"
const TILE := "49877d"
const IRON := "3f4746"
const FLOOR := -33.68
var surface


func schedule() -> void:
	position = Vector3(32,FLOOR-get_parent().position.y,44)
	rotation_degrees.y = -90
	stream.steps.append(store)
	stream.steps.append(arcade)
	stream.steps.append(checkout)
	stream.steps.append(aisles)
	stream.steps.append(verge)


func store() -> void:
	# One continuous physical floor, with two step-free front openings.
	slab(Vector3(0,-1.85,1.25),Vector3(24,3.7,20),"c2af93")
	ramp(6.5,0,11.25,5.25,6.6,.56)
	ramp(-4.1,0,11.25,4.2,3.4,.18)
	slab(Vector3(0,2.65,-8.51),Vector3(24,5.3,.48),"c49e82",true,"brick")
	for side in [-1.,1.]:
		slab(Vector3(side*11.76,2.65,0),Vector3(.48,5.3,16.6),"c29a77",true,"brick")
		trim(Vector3(side*11.49,.61,0),Vector3(.1,1.22,16.4),TILE)
		trim(Vector3(side*11.49,1.26,0),Vector3(.09,.08,16.4),RED)
		trim(Vector3(side*11.81,5.37,0),Vector3(.53,.2,16.9),MILK)
		for z in [-6.,0.,6.]:
			trim(Vector3(side*12,2.67,z),Vector3(.56,5.35,.65),"996345","brick")
	trim(Vector3(0,.62,-8.2),Vector3(23,1.24,.15),TILE)
	trim(Vector3(0,1.33,-8.2),Vector3(23,.12,.15),RED)
	# A torn-out central skylight. The two aisles on either side retain shade.
	for side in [-1.,1.]:
		slab(Vector3(7.48*side,5.04,-.25),Vector3(8.2,.29,16.34),"867461")
	slab(Vector3(0,5.04,-6.83),Vector3(6.77,.29,3.22),"7e705e")
	slab(Vector3(0,5.04,5.76),Vector3(6.77,.29,4.36),"827664")
	for z in [-6.7,-3.6,-.5,2.6,5.7]:
		trim(Vector3(0,4.78,z),Vector3(23.55,.34,.12),IRON)
		trim(Vector3(0,4.58,z),Vector3(23.55,.1,.4),"745645")
		for x in [-7.6,7.6]:
			trim(Vector3(x,4.45,z),Vector3(3.44,.2,.47),IRON)
			if z!=-3.6 or x<0:
				trim(Vector3(x,4.337,z),Vector3(3.27,.048,.36),"efeab9","lamp")
	for x in [-3.34,3.34]:
		trim(Vector3(x,5.2,-.76),Vector3(.25,.35,9.04),RED)
	# Grouted terrazzo bands guide a loop from produce to the registers.
	for x in [-10.,-6.24,-2.42,1.54,5.64,9.9]:
		trim(Vector3(x,.002,-1.3),Vector3(.082,.004,12.7),TILE)
	for z in [-6.72,2.36,7.14]:
		trim(Vector3(0,.003,z),Vector3(22.8,.005,.15),TILE)


func arcade() -> void:
	# Original sign including its feet and arrow. The arrow ends above entry.
	slab(Vector3(0,4.5,8.1),Vector3(24.3,2,.62),RED)
	trim(Vector3(0,5.53,8.11),Vector3(24.55,.19,.91),HONEY)
	slab(Vector3(0,3.65,9.64),Vector3(24.32,.28,3.64),MILK)
	trim(Vector3(0,3.79,11.47),Vector3(24.48,.44,.19),RED)
	trim(Vector3(0,3.84,11.59),Vector3(24.5,.082,.1),HONEY,"lamp")
	item("shop",0,5.51,8.04,0,false)
	for x in [-11.61,-6.31,-1.66,3.55,9.28,11.59]:
		slab(Vector3(x,1.85,8.16),Vector3(.36,3.7,.42),TILE)
		trim(Vector3(x,.44,8.16),Vector3(.48,.88,.51),MILK)
	for x in [-11.57,-1.63,11.54]:
		slab(Vector3(x,1.76,11),Vector3(.25,3.52,.25),RED,true,"drum")
		trim(Vector3(x,.28,11),Vector3(.43,.56,.43),IRON,"drum")
	for x in [-8.95,.94,10.46]:
		var width := 1.99 if x>9 else 4.97
		slab(Vector3(x,.53,8.13),Vector3(width,1.06,.31),TILE)
		trim(Vector3(x,1.07,8.13),Vector3(width,.075,.46),MILK)
		slab(Vector3(x,2.27,8.14),Vector3(.076,2.42,.11),IRON)
		trim(Vector3(x,2.95,8.14),Vector3(width,.11,.12),IRON)
	lettering("IN",Vector3(6.4,4.68,8.43),.66,MILK)
	lettering("OUT",Vector3(-4,4.68,8.43),.66,MILK)
	lettering("A U S T I N     •     3 5",Vector3(.94,.58,8.305),.25,MILK)
	for x in [-8.,-4.,3.,7.]:
		trim(Vector3(x,3.485,9.9),Vector3(1.8,.07,.32),"fbdda0","lamp")
	item("cart",2,0,9.46,84)
	item("caution",8.48,0,8.92,-18)
	item("debris",-8.8,.012,8.99,1,false)
	item("phone",-10.89,0,10.12,90)
	item("soda",10.36,0,8.98)


func checkout() -> void:
	item("checkout",-7.04,0,4.8)
	item("checkout",-1.18,0,4.8)
	item("lane1",-7.92,.955,5.98,0,false)
	item("lane2",-2.06,.955,5.98,0,false)
	item("basket",-1.99,.967,4.5,87,false)
	# Two tins held at lane 1. The bottles are being returned at lane 2.
	item("beans",-7.94,.961,4.26,-7,false)
	item("beans",-7.83,.961,4.45,46,false)
	item("empty",-2.06,.961,5.15,7,false)
	item("empty",-2.2,.961,5.05,41,false)
	item("cart",1.49,0,4.56,-23)
	item("papers",-5.1,.018,5.83,-41,false)
	item("endcap",-9.89,0,6.64,-153)
	item("endcap",1.11,0,7.53,180)
	# The service counter has become a handwritten ration station.
	item("table",8.28,0,3.8)
	item("seat",8.55,0,2.86,17)
	item("type",8.42,.771,3.8,180,false)
	item("coffee",8.93,.771,3.72,-12,false)
	item("box",7.77,.771,3.8,4,false)
	item("bottle",8.08,.771,3.5,45,false)
	item("file",10.78,0,2.11,90)
	item("case",10.39,0,4.1)
	item("beer",10.39,.791,4.04,-9)
	signboard("LIMIT   2   PER   FAMILY",8.24,3.02,3.79,3.85)


func signboard(text: String, x: float, y: float, z: float, width: float) -> void:
	for side in [-1,1]:
		trim(Vector3(x+width*.37*side,(y+4.86)*.5,z),Vector3(.03,4.86-y,.03),IRON)
	trim(Vector3(x,y,z),Vector3(width,.66,.11),RED)
	trim(Vector3(x,y-.36,z),Vector3(width+.03,.07,.13),MILK)
	lettering(text,Vector3(x,y,z+.067),.224,MILK)
	lettering(text,Vector3(x,y,z-.067),.224,MILK,180)


func aisles() -> void:
	# Each break is a cross aisle. Avoid placing goods on empty shelf brackets.
	item("isl2",-8.1,0,-3.68)
	item("isl1",-8.1,0,-.08,180)
	item("isl2",-4.21,0,-3.68,180)
	item("isl2",-4.21,0,-.08)
	item("isl1",-.42,0,-3.68)
	item("isl2",3.7,0,-.08)
	item("isl2",3.7,0,-3.68,180)
	# One remaining row above the broken-out lower shelf.
	for z in [-.49,-.24,.01,.26]:
		item("kit",-4.01,1.274,z,90,false)
	item("beans",-4.01,.838,-1.36,66,false)
	item("beans",-4.01,.838,-1.16,94,false)
	item("rail",8.6,0,-2.74)
	item("endcap",-4.21,0,1.95)
	item("beer",-.53,0,-1.45,6)
	item("basket",-.73,0,-.53,7)
	item("loose",-10.72,0,-7.14,2)
	item("debris",2.29,.012,-7.49,180,false)
	signboard("01    /    DRY  GOODS",-7.72,3.23,-.5,3.5)
	signboard("02    /    HOUSEHOLD",-3.61,3.23,-.5,3.54)
	signboard("03    /    PRODUCE",5.27,3.23,-.5,3.24)
	lettering("F A R M    F R E S H",Vector3(7.8,3.16,-8.24),.52,RED)
	lettering("THANK   YOU   FOR   SHOPPING",Vector3(-3,4.11,7.765),.37,MILK,180)


func verge() -> void:
	surface = preload("res://archive/forecourts/pavement.gd").new(self,"capitol")
	surface.paint([[11,20],[34,20],[34,31],[22,31],[22,56],[30,56],
		[30,65],[11,65],[11,52],[15,48],[15,35],[11,31]],"86817a")
	for z in [22.,25.6,29.2,58.,61.6]:
		surface.rect(22,z,6,.11,"f4d999")
	surface.publish()
	# A single wreck holds the empty parking row. Keep the right shoulder free.
	slab(Vector3(-16.64,-1.4,7.54),Vector3(7.64,2.73,7.13),"978a78")
	item("patty",-16.46,-.035,7.51,-73)
	item("lamp",-19.05,-.035,6,175)
	item("shunt",-14.34,-.035,10.51)
	item("shunt",-15.99,-.035,10.51)
	item("jersey",-17.67,-.035,10.51)
	slab(Vector3(15.65,-1.86,3.65),Vector3(6.9,2.33,6.39),"8f7e66")
	for at in [[22,22],[24,21],[34,26],[39,30],[23,62],[29,63],[38,57]]:
		brush("capitol",at[0],at[1],.53)
	item("bin",14.55,-.695,3.6,90)
	item("debris",15.51,-.675,4.12,90,false)
