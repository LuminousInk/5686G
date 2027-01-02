extends RefCounted

# Only sparse additions to land() live here. Read once at preparation,
# before foundations, apron cuts, the Eden grade or any route node cache.
const PATH := "res://world/regional.bin"
const Grade = preload("res://world/regional_grade.gd")
const Aprons = preload("res://world/terrain_aprons.gd")
const SOURCES := ["relief.gd","regional_survey.gd","regional_relief.gd",
	"regional_grade.gd","regional_table.gd","terrain_aprons.gd"]
const FIT_VERSION := 1
const DIGEST := 32
const RECORD := 12 # signed x,z metres (16 bits each), binary64 offset
const LIMIT := 2*DIGEST+60000*RECORD


static func read() -> PackedByteArray:
	var file := FileAccess.open(PATH,FileAccess.READ)
	if not file or file.get_length()>LIMIT:
		return PackedByteArray()
	return file.get_buffer(file.get_length())


# Check loose source edits in a checkout. Exports compile these scripts,
# so also version the algorithm and check its actual inputs in both modes.
static func source_stamp() -> PackedByteArray:
	var ctx := HashingContext.new()
	ctx.start(HashingContext.HASH_SHA256)
	for name in SOURCES:
		var source := FileAccess.get_file_as_string("res://world/"+name)
		if source.is_empty():
			return PackedByteArray()
		ctx.update(source.replace("\r\n","\n").to_utf8_buffer())
	return ctx.finish()


static func signature(profile, rows: Array, stops: Array, payload: PackedByteArray) -> PackedByteArray:
	var noise := {}
	for prop in profile.hills.get_property_list():
		if prop.usage & PROPERTY_USAGE_STORAGE and prop.name!="script" and not prop.name.begins_with("resource_"):
			noise[prop.name] = profile.hills.get(prop.name)
	var samples := PackedFloat64Array()
	for row in rows:
		samples.append(profile.land(row[0].x,row[0].y))
	var digest := HashingContext.new()
	digest.start(HashingContext.HASH_SHA256)
	digest.update(var_to_bytes([FIT_VERSION,Engine.get_version_info().hash,Engine.get_architecture_name(),
		profile.depot,profile.STEP,profile.SCALE,profile.DATUM,profile.RELIEF,noise,samples,
		Grade.FIELD,Grade.BLOCK,Grade.STEP,Grade.SPAN,rows,profile.routes,stops,
		profile.austin,profile.crossing,profile.antone,profile.antone_generation,
		profile.PADS,profile.LEVELS,Aprons.EAST_FILL_CM,Aprons.SADDLE_CUT_CM,
		profile.foundations,profile.pullouts,profile.terrain_offsets]))
	digest.update(profile.grid)
	digest.update(payload)
	return digest.finish()


static func encode(profile, rows: Array, stops: Array, offsets: Dictionary) -> PackedByteArray:
	var data := source_stamp()
	if data.size()!=DIGEST or offsets.is_empty() or offsets.size()>60000:
		return PackedByteArray()
	var keys := offsets.keys()
	keys.sort()
	data.resize(DIGEST+keys.size()*RECORD)
	var i := DIGEST
	for p: Vector2i in keys:
		data.encode_s16(i,p.x)
		data.encode_s16(i+2,p.y)
		data.encode_double(i+4,offsets[p])
		i += RECORD
	data.append_array(signature(profile,rows,stops,data))
	return data


# Strictly increasing X then Z. Check support against the active spans
# in each column. Never expose a partially decoded dictionary.
static func decode(profile, rows: Array, stops: Array, data: PackedByteArray) -> Dictionary:
	var end := data.size()-DIGEST
	if end<=DIGEST or data.size()>LIMIT or (end-DIGEST)%RECORD!=0:
		return {}
	if OS.has_feature("editor") and data.slice(0,DIGEST)!=source_stamp():
		return {}
	if data.slice(end)!=signature(profile,rows,stops,data.slice(0,end)):
		return {}
	var offsets := {}
	var spans: Array[Vector2i] = []
	var last := Vector2i(-32769,0)
	var step: int = profile.STEP
	for i in range(DIGEST,end,RECORD):
		var p := Vector2i(data.decode_s16(i),data.decode_s16(i+2))
		var h := data.decode_double(i+4)
		if p<=last or p.x%step or p.y%step or not is_finite(h) or h<=0.:
			return {}
		if p.x!=last.x:
			spans.clear()
			for row in rows:
				if absf(p.x-row[0].x)<row[1].x:
					spans.append(Vector2i(row[0].y-row[1].y,row[0].y+row[1].y))
		var inside := false
		for span in spans:
			if p.y>span.x and p.y<span.y:
				inside = true
				break
		if not inside:
			return {}
		offsets[p] = h
		last = p
	return offsets
