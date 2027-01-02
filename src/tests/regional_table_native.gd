extends SceneTree

const Relief = preload("res://world/relief.gd")
const Regional = preload("res://world/regional_relief.gd")
const Table = preload("res://world/regional_table.gd")
var failures := 0
var checks := 0


func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("TABLE_FAIL ",label)


func inputs(plan: Dictionary, stops: Array, rows: Array, table: PackedByteArray) -> void:
	var profile := Relief.new(plan.duplicate(true))
	var changed := rows.duplicate(true)
	changed[0][3] += 1
	check(Table.decode(profile,changed,stops,table).is_empty(),"survey seed")
	profile.depot.x += 8
	check(Table.decode(profile,rows,stops,table).is_empty(),"field origin")
	profile.depot.x -= 8
	profile.grid[0] ^= 1
	check(Table.decode(profile,rows,stops,table).is_empty(),"grid outside witness points")
	profile.grid[0] ^= 1
	profile.hills.fractal_octaves += 1 # Dormant while fractal_type is NONE.
	check(Table.decode(profile,rows,stops,table).is_empty(),"full noise settings")
	profile.hills.fractal_octaves -= 1
	var selected := profile.antone_generation
	profile.antone_generation = selected+"-changed"
	check(Table.decode(profile,rows,stops,table).is_empty(),"selected generation")
	profile.antone_generation = selected
	profile.foundations[Vector2i.ZERO] = 1.
	check(Table.decode(profile,rows,stops,table).is_empty(),"foundation")
	profile.foundations.clear()
	profile.terrain_offsets[Vector2i.ZERO] = -1.
	check(Table.decode(profile,rows,stops,table).is_empty(),"apron")
	profile.terrain_offsets.clear()
	for id in Regional.ROUTES:
		profile.routes[id][0][0] += .125
		check(Table.decode(profile,rows,stops,table).is_empty(),"route "+id)
		profile.routes[id][0][0] = plan[id][0][0]
	var sites := stops.duplicate(true)
	for i in sites.size():
		sites[i].x += .125
		check(Table.decode(profile,rows,sites,table).is_empty(),"stop "+str(i))
		sites[i].x = stops[i].x
	check(not Table.decode(profile,rows,sites,table).is_empty(),"restored stock inputs")


func damaged(profile, stops: Array, rows: Array, table: PackedByteArray, live: Dictionary) -> void:
	check(Table.decode(profile,rows,stops,table.slice(0,-12)).is_empty(),"truncated record")
	check(Table.decode(profile,rows,stops,table.slice(0,-1)).is_empty(),"partial record")
	var broken := table.duplicate()
	broken[0] ^= 1
	check(Table.decode(profile,rows,stops,broken).is_empty(),"source stamp")
	broken = table.duplicate()
	broken[Table.DIGEST+5] ^= 1
	check(Table.decode(profile,rows,stops,broken).is_empty(),"damaged payload")
	check(Regional.bake(profile,stops,[],broken)==live,"corrupt data refit")
	var p: Vector2i = live.keys()[0]
	for value in [NAN,INF,-1.,0.]:
		var invalid := Table.encode(profile,rows,stops,{p:value})
		check(Table.decode(profile,rows,stops,invalid).is_empty(),"invalid addition "+str(value))
	for point in [p+Vector2i.RIGHT,Vector2i.ZERO]:
		var invalid := Table.encode(profile,rows,stops,{point:1.})
		check(Table.decode(profile,rows,stops,invalid).is_empty(),"bad lattice key "+str(point))


func reroute(plan: Dictionary, stops: Array, rows: Array) -> void:
	var revised := plan.duplicate(true)
	var rail: Vector2 = rows[0][0]
	revised.rail_north = [[rail.x-8,rail.y],[rail.x+8,rail.y]]
	var sites := stops.duplicate(true)
	sites.append({"x":rows[1][0].x,"z":rows[1][0].y})
	var profile := Relief.new(revised)
	var active := []
	var actual := Regional.prepare(profile,sites,active)
	var expected := Regional.bake(profile,sites,[])
	check(not actual.is_empty() and actual==expected,"partial survey rebuilt")
	check(rows[0] not in active and rows[1] not in active and active.size()<rows.size(),"live withdrawals")
	print("REROUTE active=",active.size()," nodes=",actual.size())


func _initialize() -> void:
	var path := preload("res://content_path.gd").file("zones/i35_corridor.json")
	var plan: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
	var stops: Array = JSON.parse_string(FileAccess.get_file_as_string("res://world/waystops.json"))
	var profile := Relief.new(plan)
	var table := Table.read()
	var rows := []
	var live := Regional.bake(profile,stops,rows)
	var keys := live.keys()
	keys.sort()
	check(rows.size()==75 and keys.size()==48625,"current coverage")
	check(Table.encode(profile,rows,stops,live)==table,"reproducible bytes")
	if table.is_empty() or live.is_empty():
		quit(1)
		return
	var loaded := Table.decode(profile,rows,stops,table)
	check(loaded.keys()==keys and loaded==live,"strict order and binary64 values")
	profile.prepare_pads(stops)
	check(profile.regional.keys()==keys and profile.regional==live,"stock uses table")
	profile.route_nodes[Vector2i.ZERO] = -1.
	profile.regional.erase(keys[0])
	var second := Relief.new(plan)
	second.prepare_pads(stops)
	check(second.regional==live and second.route_nodes.is_empty(),"independent second profile")
	check(second.foundations==profile.foundations and second.terrain_offsets==profile.terrain_offsets,"live pads")
	var original := Relief.new(plan)
	inputs(plan,stops,rows,table)
	damaged(original,stops,rows,table,live)
	reroute(plan,stops,rows)
	print("REGIONAL_TABLE_CHECKS ",checks," failures=",failures)
	quit(int(failures>0))
