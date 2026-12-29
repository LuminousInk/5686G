extends RefCounted

const Resident = preload("res://world/south/antone/regular.gd")
const Kit = preload("res://world/south/stock.gd")
const PACK := "LoneStarPeople.pck"
const DIGEST := "5a858d5432396a8aeede5e36418591047cc34ecc841dc82768a7f9f3bb2e725d"
const ROOT := "res://texas_people/"
static var checked := false
static var records := {}

# Name, model, start, yaw, local trade, line, optional return route and load.
# The voices on the landing and at intake retain the names of the southern
# population pass. Trades are quoted first and use the player's normal bag.
const POSTS := {
	"ColdStorage":[
		["Lucio Vera","porter-ironmongers-1",-1029.4,7242.2,178,"relay",
			"Cold car rolled in with six tons of peaches. We got two jars left. I can still get a good relay out of the ice plant.",
			[-1029.4,7261.2],"case"],
		["Alma Garza","baggers-1",-1035.7,7258.6,42,"",
			"That red tank feeds the mission. You see anything running out of the ditch, you leave it there."]
	],
	"ProduceExchange":[
		["Paz Doyle","porter-baggers-1",-1111.4,7270.4,4,"parts",
			"The signal lamps on both banks went dark together. Lucio pulls relays from the blue engine, over the tracks.",
			[],"cell"]
	],
	"WestDiner":[
		["Lalo Peña","porter-bayou-1",-1159,7426.2,-83,"rubber",
			"There's a family living in that coach. I'll have their tires patched by morning.",[-1161.9,7425.6],"case"]
	],
	"CanalHead":[
		["Ceci Rios","porter-pecos-2",-1004.94,7371.3,88,"lunch",
			"Save the husks. Ramón wraps his hooks in them so the kids can help carry the lines.",[],"case"],
		["Ramón Sosa","porter-houston-1",-1008.2,7361.96,0,"planks",
			"Follow the old balconies to the first bridge. I put fresh boards on that one myself.",[],"case"]
	],
	"RiverWalkEast":[
		["Rosa Leal","lon_star-1",-933.2,7385.4,95,"",
			"We lost the north road. Take Commerce east, then follow the parked buses south to the sisters.",
			[-933.2,7395.2]]
	],
	"Intake":[
		["Sister Mina","porter-los-1",-766.9,7563,1,"water",
			"Clean water comes off the freight siding. Bring the sick through the arch. Mother Superia keeps one bed open.",
			[],"case"],
		["Sister Paloma","rose-1",-776.6,7560,48,"",
			"Stay on this side of the bell after dark. We hear people calling from the green pits. They never answer back.",
			[-784.1,7560]],
		["Teo Sáenz","porter-eden-2",-741.7,7551,179,"",
			"They carried my brother in on a door. He's the one who planted all that corn.",[-741.7,7542],"case"]
	],
	"SouthFuel":[
		["Nina Flores","porter-carbon-2",-710.1,7520,88,"rubber",
			"The highway above us ends in thin air. Stay on the surface road or take the lower crossing.",[],"case"]
	]
}


static func ready() -> bool:
	if checked:
		return not records.is_empty()
	checked = true
	var folder := OS.get_environment("LONESTAR_MODELS")
	if folder.is_empty():
		if OS.has_feature("editor"):
			return false
		folder = OS.get_executable_path().get_base_dir()
	var pack := folder.path_join(PACK)
	if not FileAccess.file_exists(pack):
		return false
	if FileAccess.get_sha256(pack)!=DIGEST or not ProjectSettings.load_resource_pack(pack,false):
		push_warning("Skipped an unrecognized San Antonio cast")
		return false
	var index = JSON.parse_string(FileAccess.get_file_as_string(ROOT+"index.json"))
	if not index is Dictionary or index.get("version")!=1:
		return false
	for token: String in index.textures:
		var id := ResourceUID.text_to_id(token)
		var file: String = ROOT+index.textures[token]
		if id!=ResourceUID.INVALID_ID and not ResourceUID.has_id(id) and ResourceLoader.exists(file):
			ResourceUID.add_id(id,file)
	records = index.models
	return true


static func schedule(city,steps: Array) -> void:
	if not ready():
		return
	for block: String in POSTS:
		for row in POSTS[block]:
			steps.append(hire.bind(city,block,row))


static func hire(city,block: String,row: Array) -> void:
	var id: String = row[1]
	if not records.has(id) or records[id].kind!="person":
		push_error("Missing resident "+id)
		return
	var scene := load(ROOT+"models/"+id+".glb") as PackedScene
	if not scene:
		return
	var actor := Resident.new()
	actor.who = row[0]
	actor.offer = row[5]
	actor.speech = row[6]
	actor.set_meta("block",block)
	actor.set_meta("cast_model",id)
	actor.set_meta("cast_archive",records[id].source)
	var at := Vector3(row[2],city.grade(row[2],row[3]),row[3])
	var end := at
	if row.size()>7 and not row[7].is_empty():
		end = Vector3(row[7][0],city.grade(row[7][0],row[7][1]),row[7][1])
	var skin := scene.instantiate() as Node3D
	var size := .95+.01*posmod(actor.who.hash(),9)
	skin.scale *= size
	skin.position.y -= records[id].min[1]*size
	if row.size()>8:
		carry(skin,row[8])
	actor.start(at,end,row[4],(records[id].max[1]-records[id].min[1])*size,skin)
	city.area.add_child(actor)


static func carry(skin: Node3D,key: String) -> void:
	var rigs := skin.find_children("*","Skeleton3D",true,false)
	if rigs.is_empty() or rigs[0].find_bone("Weapon")<0 or not Kit.mount():
		return
	var parcel := Kit.new()
	var span := .23 if key=="cell" else .32
	var raw: Dictionary = Kit.read(key)
	if raw.is_empty():
		return
	var h: float = raw.size.y*span/raw.size[raw.size.max_axis_index()]
	parcel.place(key,"parcel",Vector3.DOWN*h*.5,span,0.,39.)
	var bone := BoneAttachment3D.new()
	bone.bone_name = "Weapon"
	rigs[0].add_child(bone)
	var grip := Node3D.new()
	grip.position = Vector3(.125,.003,.073)
	grip.rotation.z = .16
	bone.add_child(grip)
	parcel.publish(grip)
