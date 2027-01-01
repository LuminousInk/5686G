extends RefCounted
# Exactly the preexisting canonical default yard geometry (main 78d634ec).
# New Claude layout and catalog remain unchanged when the full source closure is installed.
const LEGACY := "canonical_legacy"
const DRESSED := "claude_long"
# Where people stood, and the tanker with its valve, before Shed 9 turned and the plots came in to the turntable.
const MARKS := {"deacon":{"raid":[5.2,17]},"jo":{"spots":[[-6.2,21],[-8,13.8],[-2.5,16]],"raid":[-6.5,15]},
	"vance":{"spots":[[-9.5,-5.5],[-6.5,-7],[-12,-3]]},"nettie":{"spots":[[7,-9],[10,-6],[3,-11.5]]},
	"survivor":{"spots":[[-12.5,13.5],[-5.5,11]]},"ruth":{"spots":[[6,12.5],[2.5,15.5]]},
	"envoy_chrome":{"spots":[[12,-1],[9.6,2.5]]},"rider3":{"spots":[[-13,1]],"raid":[-13,1]},"hand3":{"spots":[[10.5,16]],"raid":[10.5,16]},
	"cousin":{"spots":[[-1.4,20.5]],"raid":[-1.4,20.5]}}
const TANKER := {"at":[-31,-0.1,-28.2],"yaw":90}
# This layout keeps the container at (-8.2, 20), so the mast goes against its near side, not inside it.
const MAST := {"at":[-6.5,0,18.5]}
const TAP := Vector3(-33.6,0,-26)
const FIELDS := ["position","yaw","units","stair"]
const OLD_GEOMETRY := """{"plots":[{"name":"Plot 1, north-east","size":"large","position":[22.4,-8.6],"yaw":-57},{"name":"Plot 2, south-east","size":"large","position":[13.8,9.0],"yaw":-123},{"name":"Plot 3, south-west","size":"large","position":[-11.5,8.5],"yaw":115},{"name":"Plot 4, north-west","size":"large","position":[-17.2,-8.7],"yaw":59},{"name":"Powerhouse","size":"power","position":[-13,20.6],"yaw":90},{"name":"Container row, north","size":"wall","position":[33.57,-15.13],"yaw":-76.0,"units":[[41.7,-9.2,0.0],[36.17,-10.29,-33.2],[33.57,-15.13,-76.0],[32.1,-21.0,-76.0]]},{"name":"Container row, south","size":"wall","position":[38.6,11.4],"yaw":-85,"units":[[39.1,5.4,-90],[38.6,11.4,-85]]},{"name":"South train, east","size":"wall","position":[31.25,28.0],"yaw":-180.0,"units":[[53.0,28.0,-180.0],[45.75,28.0,-180.0],[38.5,28.0,-180.0],[31.25,28.0,-180.0],[24.0,28.0,-180.0],[16.76,28.22,-175.9],[9.55,28.95,-172.8]],"stair":[3,1]},{"name":"South train, west","size":"wall","position":[-23.45,25.53],"yaw":149.1,"units":[[-37.46,24.45,-171.8],[-30.25,24.04,179.8],[-23.45,25.53,149.1],[-17.17,28.82,161.2],[-10.09,29.97,178.1]],"stair":[1,-1]},{"name":"Siding cars, east","size":"wall","position":[38.5,20.0],"yaw":-180.0,"units":[[53.0,20.0,-180.0],[45.75,20.0,-180.0],[38.5,20.0,-180.0],[31.25,20.0,-180.0]]},{"name":"West train","size":"wall","position":[-48.17,11.78],"yaw":69.4,"units":[[-37.19,4.21,3.5],[-43.91,6.3,33.4],[-48.17,11.78,69.4],[-49.58,18.82,86.1],[-50.08,26.05,84.7]],"stair":[3,1]},{"name":"Container row, west","size":"wall","position":[-38.8,-8.4],"yaw":90,"units":[[-35.7,-4.4,180],[-38.8,-8.4,90]],"stair":[1,-1]},{"name":"Train shed, left bays","size":"major","position":[-10.58,-23.75],"yaw":24},{"name":"Train shed, right bays","size":"major","position":[13.39,-22.29],"yaw":-31}],"yard":{"stacks_moved":[[-36.6,-3,-27.6,-11.2],[-36.6,3,22.2,12.7],[-43,4,-25.8,19.0],[-43,-6,27.1,10.4],[-39,-10,28.2,-16.0],[-35,-11,-20.1,18.8],[46,3,-28.9,-16.9],[46.6,-3,-32.6,18.9]],"cars_moved":[[-26.12,3.98,-27.6,4,180],[27.19,3.84,27.6,3.9,1],[53.5,20.03,84.5,28,0],[46.85,20.0,77.3,28,0],[34.9,-3.91,34.6,-4,180],[36.64,16.01,36.64,16.01,0.3],[33.84,3.98,33.8,4,0],[-27.22,-3.55,-28,-3.6,0]],"cars_gone":[[21.63,-3.1],[-10.55,29.96],[21.36,-8.1],[28.25,-3.64],[-19.49,3.65],[22.81,9.25],[-20.58,-3.25],[-17.02,28.77],[27.76,-9.91],[20.56,3.41],[40.2,20.0],[33.55,20.0],[29.43,9.81],[29.99,16.0]],"stacks_gone":[[53.1,-3],[43,-10],[36,-15],[36,-18],[32,13],[39,13],[54,11],[57,11],[-3.6,18.6],[3.6,18.6],[-8.2,20],[8.2,20],[-3.5,36],[3,33],[3,39.6],[26,37]],"filler":[["freight/boxcar_teal",-43.6,16.5,-52],["freight/tankcar_bone",-48.4,32,56],["freight/container_oxide",-24.5,-38,-28],["freight/boxcar_oxide",-33.5,40.5,24,90],["temple/covered_car",-21.6,5.7,73],["temple/covered_car",-41.9,21.5,69],["temple/covered_car",30.8,15.0,205],["temple/covered_car",-33.1,-11.5,158],["temple/covered_car",32.8,9.1,354],["temple/covered_car",-31.3,-7.1,257],["temple/power_pole",-6.3,21.7,344],["temple/power_pole",-18.7,4.1,285],["temple/power_pole",-22.5,15.3,200],["temple/power_pole",15.9,16.8,12],["temple/power_pole",29.8,7.9,143],["temple/power_pole",9.7,26.3,262],["build/generator",29.2,17.5,90],["build/generator",30.3,-7.8,357],["temple/barrier",-37.9,7.6,280],["temple/barrier",25.8,22.5,142],["temple/barrier",-22.8,-12.8,76],["temple/barrier",-33.8,10.6,244],["temple/barrier",-7.5,26.1,173],["temple/barrier",-16.0,15.5,168],["temple/utility_box",19.3,15.5,268],["temple/utility_box",-44.9,12.5,23],["temple/utility_box",-33.3,-16.7,107],["temple/utility_box",-28.0,-5.7,307],["yard/gas_tank",-19.3,-16.1,224],["yard/hand_truck",-20.1,-17.2,172],["yard/hand_truck",21.9,9.1,267],["prop/salvage_crate",19.5,10.5,76],["yard/hand_truck",20.5,9.5,257],["prop/salvage_crate",-10.2,27.1,136],["yard/tyre",-10.2,25.7,235],["yard/tyre",-18.6,25.1,355],["yard/tyre",-26.1,-8.5,162],["build/crate_box",31.4,-14.3,212],["prop/salvage_crate",30.9,-16.6,198],["yard/gas_tank",26.5,18.2,77],["yard/generator",27.3,16.0,30],["yard/barrel",26.0,16.4,7],["yard/tyre",-37.9,19.8,279],["yard/tyre",-38.9,22.5,69],["yard/barrel",-39.2,20.5,71],["yard/tyre",-18.2,14.1,313],["yard/generator",-32.0,12.3,228],["yard/barrel",21.6,6.1,345],["yard/gas_tank",22.1,4.6,182],["yard/barrel",22.4,7.2,221]],"shifts":[[18,-9,27,16,11.5,0],[-31.6,12,-24,19,9,23],[-39,8,-31.6,16.5,-3.5,0],[-19.5,6,-12.5,13.5,25.2,8.6],[41,-17,52,-9,1.5,-4.5],[26,33.5,34,41,-1,0]],"shed":[-28.8,-24.2,-21.3],"halls":[["machine_shop",-36,-24.2,90]],"hung":[["yard/crane_hoist",34,0.75,3.5,90]],"through":[57.9,24,87],"tracks":[[[24,28],[21.0,28.0],[19.98,28.01],[18.96,28.04],[17.94,28.09],[16.92,28.16],[15.9,28.24],[14.88,28.33],[13.85,28.43],[12.83,28.54],[11.81,28.66],[10.79,28.79],[9.77,28.92],[8.75,29.05],[7.73,29.18],[6.71,29.31],[5.69,29.44],[4.67,29.56],[3.65,29.67],[2.62,29.77],[1.6,29.86],[0.58,29.94],[-0.44,30.01],[-1.46,30.06],[-2.48,30.09],[-3.5,30.1]],[[-56.4,45.5],[-55.69,44.19],[-55.03,42.88],[-54.4,41.58],[-53.82,40.28],[-53.27,38.99],[-52.77,37.7],[-52.3,36.41],[-51.88,35.12],[-51.49,33.85],[-51.14,32.57],[-50.84,31.3],[-50.57,30.03],[-50.34,28.77],[-50.15,27.51],[-50.01,26.25],[-49.9,25.0],[-49.7,20],[-49.6,18.5],[-49.48,16.81],[-49.28,15.23],[-48.99,13.76],[-48.62,12.39],[-48.16,11.12],[-47.62,9.96],[-46.99,8.9],[-46.27,7.95],[-45.48,7.1],[-44.59,6.36],[-43.62,5.72],[-42.57,5.19],[-41.43,4.76],[-40.2,4.43],[-38.89,4.21],[-37.5,4.1],[-32,4]]],"entries":[{"name":"East gate","path":[[53,0]]},{"name":"West gate","path":[[-53,0]]},{"name":"Front gate","path":[[0,53]]}]},"posts":[[8.8,2.6],[-8.8,2.6],[2.8,9.4],[8.8,-2.6],[-8.8,-2.6],[4.6,9.8],[6.6,6.6],[-7.6,7.2],[6.4,-6.6]]}"""

static func marks(row: Dictionary) -> void:
	var was: Dictionary = MARKS.get(row.id,{})
	for i in was.get("spots",[]).size():
		row.spots[i].at = was.spots[i].duplicate()
	if was.has("raid"):
		row.raid.at = was.raid.duplicate()


static func select(plan: Dictionary, complete_freight: bool) -> Dictionary:
	var chosen := plan.duplicate(true)
	var mode: String = DRESSED if complete_freight else LEGACY
	chosen["yard_layout"] = mode
	if not complete_freight:
		var original: Dictionary = JSON.parse_string(OLD_GEOMETRY)
		if chosen.plots.size()!=original.plots.size():
			push_error("Legacy yard plot count mismatch")
			return {}
		for i in chosen.plots.size():
			var row: Dictionary = chosen.plots[i]
			var old: Dictionary = original.plots[i]
			if row.name!=old.name or row.size!=old.size:
				push_error("Legacy yard plot identity mismatch")
				return {}
			for key in FIELDS:
				if old.has(key):row[key] = old[key]
				elif row.has(key):row.erase(key)
		chosen.yard = original.yard
		chosen.posts = original.posts
	for row: Dictionary in chosen.plots:
		row["yard_layout"] = mode
	for spec: Dictionary in chosen.buildings:
		spec["yard_layout"] = mode
	return chosen

static func legacy_matches(plan: Dictionary) -> bool:
	if plan.get("yard_layout")!=LEGACY:return false
	var original:Dictionary=JSON.parse_string(OLD_GEOMETRY)
	if plan.plots.size()!=original.plots.size() or plan.yard!=original.yard or plan.posts!=original.posts:return false
	for i in plan.plots.size():
		var row:Dictionary=plan.plots[i]
		var old:Dictionary=original.plots[i]
		if row.name!=old.name or row.size!=old.size or row.get("yard_layout")!=LEGACY:return false
		for key in FIELDS:
			if row.has(key)!=old.has(key) or (row.has(key) and row[key]!=old[key]):return false
	return true
