extends "res://archive/forecourts/site.gd"

# Taylor is on a cross-slope. These are individual surveyed plinths, never
# a flatten operation on the railway, SH 130, or the D.A.V.E. encounter.
const CREAM := "eee2bf"
const JADE := "337977"
const STEEL := "334949"
const OXIDE := "935234"
const YELLOW := "f3ba47"
const DOCK := -10.96
const FACES := ["landmark.chip_fab","landmark.executive_dome","landmark.loading_bay",
	"prop.loading_bay","landmark.wattz_billboard","prop.wattz_billboard"]
var surface
var active := false


func schedule() -> void:
	# An owner-supplied factory model takes priority over this elevation.
	for entry in stream.building["wattz"]:
		if entry.asset_tag in FACES and not entry.resolved.is_empty():
			return
	active = true
	position.y = -get_parent().position.y
	stream.steps.append(shell)
	stream.steps.append(transfer)
	stream.steps.append(dispatch)
	stream.steps.append(bus_stop)
	stream.steps.append(recovery)
	stream.steps.append(road)
	stream.steps.append(yard)
	stream.steps.append(approaches)


func on_landmark(id: String, part: Node3D) -> void:
	if not active or id != "wattz" or not part.get_meta("placeholder_pending",false):
		return
	# Leave the four bay and factory colliders, IDs, save hooks and NPCs intact.
	if part.get_meta("asset_tag","") in FACES:
		part.get_node("VisualRoot").hide()
		for child in part.get_children():
			if child is Label3D:
				child.hide()


func shell() -> void:
	# The original fab base floats above the loading face by up to 5.6 m.
	# Continue the bearing wall down into the hill, leaving the rail cut west clear.
	slab(Vector3(126,-8.4,-52),Vector3(76,7.5,32),"867869")
	trim(Vector3(126,4.823,-52),Vector3(76,19,32),CREAM)
	trim(Vector3(126,13.9,-52),Vector3(76.7,1.05,32.7),JADE,"enamel")
	trim(Vector3(126,7.4,-52),Vector3(76.2,3.5,32.2),STEEL,"enamel")
	for i in 20:
		var x := 90.88+3.696*i
		item("screen",x,4.08,-35.715,0,false)
		trim(Vector3(x,6.48,-35.93),Vector3(3.53,1.99,.09),"20393c")
		trim(Vector3(x,11.34,-35.93),Vector3(.15,4.26,.16),"b8ac92")
		trim(Vector3(x,.12,-35.94),Vector3(.18,7.9,.15),"bca67c")
	for x in [95.,106.,144.,155.]:
		trim(Vector3(x,15.58,-47),Vector3(7,2.5,6),STEEL,"enamel")
		for j in 6:
			trim(Vector3(x,14.84+j*.32,-43.94),Vector3(6.6,.13,.16),"a09d87")
		for dx in [-2.,2.]:
			trim(Vector3(x+dx,17.24,-47),Vector3(2.65,1.15,2.65),"978d77","drum")
	trim(Vector3(125,11.48,-35.6),Vector3(29.6,4.16,.77),JADE)
	lettering("W A T T Z",Vector3(125,11.94,-35.16),2.16,CREAM)
	lettering("CONSUMER   ELECTRONICS     /     TAYLOR",Vector3(125,10.24,-35.16),.51,YELLOW)
	for side in [-1,1]:
		for j in 3:
			trim(Vector3(125+side*(11+j*.86),11.55,-35.17),Vector3(.43,2.35,.18),YELLOW)
	slab(Vector3(167,-16.25,-27),Vector3(17,8,17),"92836e")
	trim(Vector3(167,.158,-27),Vector3(17,25,17),"c1bba1")
	for level in 6:
		trim(Vector3(167,-9.8+level*3.95,-27),Vector3(17.22,1.54,17.22),STEEL,"enamel")
	trim(Vector3(167,12.1,-27),Vector3(17.7,1.27,17.7),JADE)
	trim(Vector3(167,12.69,-27),Vector3(15,10,15),"adc1b3","calotte")
	trim(Vector3(167,18.14,-27),Vector3(.28,8,.28),OXIDE,"drum")
	trim(Vector3(167,22.19,-27),Vector3(.56,.56,.56),"e94518","beacon")
	for i in 4:
		var x := 97.+15*i
		var y: float = [-8.958,-9.674,-10.552,-11.502][i]
		slab(Vector3(x,y-1.1,-31),Vector3(12,2.2,8),"6d6659")
		trim(Vector3(x,y+3.5,-31),Vector3(12,7,8),"bdac91")
		trim(Vector3(x,y+6.67,-31),Vector3(12.5,1,9),JADE,"enamel")
		trim(Vector3(x,y+2.7,-26.93),Vector3(6.8,5.4,.16),STEEL,"enamel")
		for j in 18:
			trim(Vector3(x,y+.18+.285*j,-26.8),Vector3(6.36,.244,.13),"766c5d")
		lettering("0"+str(i+1),Vector3(x-4.6,y+4.5,-26.94),1.3,STEEL)
		for side in [-1,1]:
			trim(Vector3(x+3.44*side,y+2.65,-26.82),Vector3(.24,5.3,.34),OXIDE,"enamel")


func transfer() -> void:
	# Broken-down lot at 01. The larger road deck is kept open at 02.
	slab(Vector3(97,-11.52,-23),Vector3(11.9,3.84,8),"9e927c")
	ramp(98,-9.6,-19,6.2,14,4.5)
	item("shipping",93.15,-9.6,-23.2,180)
	item("fork",98.6,-9.6,-22.55,156)
	item("parts",98.5,-9.6,-25.75)
	item("cone",101.4,-9.6,-20.32)
	item("cone",101.6,-9.6,-21.66,33)
	slab(Vector3(112,-11.1,-25),Vector3(11.9,2.2,4),"92856e")
	ramp(112,-10,-23,8,10,2.97)
	slab(Vector3(146,-14.32,-21.5),Vector3(20,5.4,11),"84796a")
	ramp(141,-11.62,-16,8,16,5.19)
	item("arm",152.2,-11.62,-21.1,-90)
	item("parts",144.5,-11.62,-24.73)
	item("case",143.69,-9.668,-24.74,3)
	item("shipping",140.1,-11.62,-19.3,90)
	for x in [137.,145.]:
		item("jersey",x,-11.62,-16.6)


func dispatch() -> void:
	# Bay 03 is the returns counter. The desk faces the long walk from the bus.
	slab(Vector3(127,DOCK-2.4,-21),Vector3(12,4.8,12),"898273")
	ramp(127,DOCK,-15,5.4,12,4.44)
	slab(Vector3(127,DOCK+4.36,-21),Vector3(12.4,.32,11.98),STEEL,true,"enamel")
	for x in [121.42,132.58]:
		for z in [-25.7,-16.06]:
			slab(Vector3(x,DOCK+2.1,z),Vector3(.28,4.2,.28),OXIDE,true,"enamel")
			trim(Vector3(x,DOCK+.65,z),Vector3(.31,1.3,.31),YELLOW)
		trim(Vector3(x,DOCK+3.95,-21),Vector3(.26,.5,12),OXIDE,"enamel")
	trim(Vector3(127,DOCK+4.33,-14.96),Vector3(12.44,1.13,.17),JADE)
	lettering("03    /    WARRANTY  RETURNS",Vector3(127,DOCK+4.33,-14.86),.55,CREAM)
	trim(Vector3(126,DOCK+4.14,-20),Vector3(3,.13,.3),"fae6b9","lamp")
	item("table",125,DOCK,-19)
	item("seat",124.95,DOCK,-20.04,-8)
	item("type",125,DOCK+.771,-19,180,false)
	item("fan",124.44,DOCK+.771,-18.97,178,false)
	item("coffee",125.64,DOCK+.771,-19.15,40,false)
	item("papers",125.7,DOCK+.014,-20.93,26,false)
	item("file",122.14,DOCK,-21.25,90)
	item("file",122.14,DOCK,-22.12,90)
	item("box",122.25,DOCK,-20.1)
	item("case",130.4,DOCK,-19.6,-9)
	item("loose",131.6,DOCK,-20.46,4)
	item("parts",130.34,DOCK,-24.67)
	item("lamp",119.12,stream.location("wattz",[119.94,-.035,-13.2]).y,-13.2,90)
	for x in [122.91,131.09]:
		item("jersey",x,DOCK,-15.43)


func bus_stop() -> void:
	var y := -15.39
	slab(Vector3(90,y-.45,15),Vector3(12,.9,5),"a79c82")
	ramp(89.2,y,17.5,5,2,.46)
	item("shelter",89.3,y,15.38)
	item("soda",92.38,y,15.75,180)
	item("empty",92.91,y,15,0,false)
	item("phone",85.61,y,15.93,175)
	item("lamp",94.81,y,14.49)
	slab(Vector3(80.73,-15.60,12.1),Vector3(2.4,.75,3.36),"908471")
	item("bin",80.73,-15.225,12.1,88)
	item("debris",80.4,-15.33,9.55,-72,false)
	item("bar",101.65,-15.477,8.63,-90)
	item("jersey",98.25,-15.56,9.73)
	# Re-skin the original steel billboard over the exact existing body.
	slab(Vector3(89,-15.69,1),Vector3(16,2,1),"5f5141")
	trim(Vector3(89,-12.205,1),Vector3(16,5,1),JADE)
	for h in [-9.76,-14.66]:
		trim(Vector3(89,h,1),Vector3(16.08,.16,1.12),YELLOW)
	lettering("W A T T Z",Vector3(89,-11.43,1.52),1.61,CREAM)
	lettering("EMPLOYEE   ENTRY      →",Vector3(89,-13.39,1.52),.56,YELLOW)


func road() -> void:
	# Follow the dry side of the rail from the highway to the shift gate.
	surface = preload("res://archive/forecourts/pavement.gd").new(self,"wattz")
	surface.paint([[13,24],[43,16],[72,6],[85,5],[96,5],[106,2],
		[121,4],[116,14],[102,15],[100,12],[84,12],[75,14],[47,23],[14,31]],"797471")
	for i in range(8):
		var x := 25+7*i
		var z := 24.-i*2.18
		surface.paint([[x,z],[x+3,z-.94],[x+3,z-.75],[x,z+.19]],"ead192",.031)
	for i in 6:
		surface.rect(84+i*1.2,6,.65,5.65,"e1dac7")
	for x in [92.,93.]:
		surface.rect(x,5.2,.22,6.5,"cfb574")


func yard() -> void:
	surface.paint([[86,-26],[155,-26],[155,-6],[146,5],[128,7],[120,4],
		[106,2],[96,5],[86,4]],"8f8880")
	for x in [103.8,110.,116.,121.3,132.6,136.6,145.4]:
		surface.rect(x,-15,.145,9.6,"d7a550")
	for x in [97.,112.,127.,141.]:
		surface.rect(x-2.4,-2.4,4.8,.32,"e9c378")
	for x in [101.,107.,113.,119.]:
		surface.rect(x-1.,.23,2.,1.59,"4e4a44",.028)
	for i in 7:
		surface.rect(123.,-12+i*2,.26,.8,"eedfbf")
	# Loop behind the bus stop. Keep a clear two-way aisle at the counter.
	surface.paint([[61,18.29],[72,14.79],[80,21],[95,20],[102,15],[116,14],
		[111,23],[108,29],[104,30],[79,30],[74,28]],"796f65")
	for x in [80.,84.,88.,92.,96.,100.,104.]:
		surface.rect(x,26.2,.1,3.57,"dbbd76")
	surface.publish()


func approaches() -> void:
	# The entrance booth and cable guards sit on the old inspection island.
	slab(Vector3(98.4,-16.03,7.11),Vector3(3.12,1.12,4.19),"b5a88c")
	item("booth",98.43,-15.47,7.13,-1)
	item("lamp",95.33,stream.location("wattz",[96.15,-.025,5.88]).y,5.84,87)
	item("stop",96.41,-15.61,10.79)
	for i in 3:
		var x := 104.5+6.*i
		var y: float = stream.location("wattz",[x,0,4.6]).y
		item("jersey",x,y-.034,4.6)
		if i!=1:
			item("cone",x+.58,stream.location("wattz",[x+.58,-.012,5.33]).y,5.33)
	# Opposite the bus shelter, two signals mark the turn onto the platform.
	for x in [78.,111.9]:
		var y: float = stream.location("wattz",[x,0,16.12]).y
		item("lamp",x,y-.035,15.3)
	for at in [[75,5],[77,4],[84,2],[87,2],[92,1.85],[83,15],[85,18.25],
			[95.2,18.1],[96.4,16],[104,17],[110,17],[155,-4],[146,6],[156,-10]]:
		brush("wattz",at[0],at[1],.45+fmod(at[0],.58))
	# Commissioning and returns share the same utility spine.
	for i in 3:
		var x := 104.5+15.*i
		for j in 2:
			var pipe := Vector3(x-.4+j*.8,-3.4,-35.53)
			trim(pipe,Vector3(.38,16.3,.38),OXIDE,"drum")
			for h in [2.,-2.,-6.]:
				trim(Vector3(pipe.x,h,pipe.z),Vector3(.52,.39,.52),STEEL,"drum")
	for x in [107.6,116.4]:
		slab(Vector3(x,-9.48,-23.44),Vector3(.33,1.04,.33),YELLOW,true,"drum")
	lettering("DISTRICT   7",Vector3(167,11.98,-18.08),.77,CREAM)
	lettering("INTAKE   /   02",Vector3(112,-3,-26.42),.5,CREAM)

func recovery() -> void:
	# District seizure desk. The licensed repair line faces the public queue.
	const H := -15.64
	slab(Vector3(87.5,H-.27,33),Vector3(17,.54,6),"aa9a82")
	slab(Vector3(87.5,H+1.76,35.76),Vector3(16.94,3.52,.33),STEEL,true,"enamel")
	for x in [79.34,84.57,90.43,95.66]:
		slab(Vector3(x,H+1.88,30.45),Vector3(.21,3.76,.21),STEEL,true,"enamel")
		trim(Vector3(x,H+.52,30.45),Vector3(.28,1.04,.28),YELLOW)
		for y in [.29,.65]:
			trim(Vector3(x,H+y,30.45),Vector3(.29,.13,.29),STEEL,"enamel")
		trim(Vector3(x,H+3.49,32.98),Vector3(.19,.27,5.45),OXIDE,"enamel")
	slab(Vector3(87.5,H+3.82,33),Vector3(17.84,.31,6.73),JADE,true,"enamel")
	trim(Vector3(87.5,H+3.64,29.62),Vector3(17.88,.13,.15),YELLOW)
	trim(Vector3(87.5,H+4.64,30.16),Vector3(14.43,1.52,.31),CREAM)
	lettering("W A T T Z     /     ASSET   RECOVERY",Vector3(87.5,H+4.65,29.984),.59,STEEL,180)
	for sign in [[81.95,"03    DISPOSAL"],[87.45,"02    TEST"],[93.02,"01    INTAKE"]]:
		var x: float = sign[0]
		trim(Vector3(x,H+2.95,35.54),Vector3(4.18,.92,.08),JADE)
		lettering(sign[1],Vector3(x,H+2.95,35.478),.38,CREAM,180)
		trim(Vector3(x,H+.01,30.32),Vector3(3.92,.017,.1),YELLOW)
	# Twin receiver whips, bonded to the bench through the rear wall.
	for x in [85.34,89.79]:
		trim(Vector3(x,H+4.77,35.39),Vector3(.121,9.54,.121),OXIDE,"drum")
		for j in 4:
			trim(Vector3(x,H+8.93-j*.61,35.39),Vector3(1.04+.31*j,.063,.069),STEEL,"enamel")
	trim(Vector3(87.56,H+6.19,35.39),Vector3(4.47,.11,.14),STEEL,"enamel")
	trim(Vector3(87.68,H+1.75,35.485),Vector3(11.32,.18,.23),OXIDE,"enamel")
	for x in [87.52,92.59]:
		fixture(Vector3(x,H+3.611,33.21),"ffdeb2")
	item("fan",85.56,H+.873,35.12,153,false)
	item("coffee",93.94,H+.872,31.18,-19,false)
	item("loose",84.85,H,33.62,-12)
	item("locker",94.65,H,35.05,180)
	item("station",92.9,H,31.07,180)
	item("terminal",92.23,H+.872,31.08,175,false)
	item("papers",93.33,H+.874,30.98,18,false)
	item("seat",92.25,H,32.19,-12)
	item("file",94.72,H,32.03,180)
	item("box",91.59,H,34.95,14)
	item("bench",88.93,H,34.81,180)
	item("station",86.55,H,35.04,180)
	item("radio",87.04,H+.872,35.01,90,false)
	item("radio",86.41,H+.872,35.1,76,false)
	item("bike",88.9,H,30.94,5)
	item("parts",81.04,H,34.37,180)
	item("loose",83.53,H,34.61,-16)
	item("case",80.44,H,31.82,84)
	for i in 2:
		item("chain",79.12,H,31.55+i*2.9,90)
	# A retired company shuttle provides parts for the live shift route.
	const M := -15.35
	slab(Vector3(103.5,M-.31,33),Vector3(11,.62,6),"8c8176")
	item("coach",103.47,M-.04,34.05,0)
	item("moto",105.57,M,31.14,-15)
	item("fuel",104.32,M,31.76,33)
	item("no_parking",98.35,M,30.32,177)
	for x in [99.24,101.53]:
		item("cone",x,M,30.89)
	for at in [[78,32],[77.4,34],[86,36.5],[96.4,35.6],[103,36.5],[109.7,32]]:
		brush("wattz",at[0],at[1],.73)
