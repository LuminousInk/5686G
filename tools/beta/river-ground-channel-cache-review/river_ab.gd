extends SceneTree
const CELLS := [Vector2i(-1,2),Vector2i(0,2),Vector2i(-1,-2),Vector2i(-1,-1),Vector2i(0,-2),Vector2i(0,-1)]
func sha(bytes: PackedByteArray) -> String:
	var h := HashingContext.new()
	h.start(HashingContext.HASH_SHA256)
	h.update(bytes)
	return h.finish().hex_encode()
func fail(message: String) -> void:
	push_error(message)
	quit(2)
func _initialize() -> void:
	var plan_path := ProjectSettings.globalize_path("res://../content/zones/i35_corridor.json")
	var raw = JSON.parse_string(FileAccess.get_file_as_string(plan_path))
	if not raw is Dictionary:
		fail("exact corridor data missing")
		return
	var a = load("res://relief_A.gd").new(raw)
	var b = load("res://relief_B.gd").new(raw)
	if a.depot != Vector3(960,0,-7360) or b.depot != a.depot or a.crossings.size()!=2 or b.crossings!=a.crossings:
		fail("crossing/setup mismatch")
		return
	if a.crossings[0].x!=1050 or a.crossings[0].z!=-2370 or a.crossings[1].x!=904 or a.crossings[1].z!=-9300:
		fail("crossing geometry mismatch")
		return
	a.channel_calls=0
	b.channel_calls=0
	var exact := true
	var results := []
	for tile in CELLS:
		var pa := PackedFloat64Array()
		var pb := PackedFloat64Array()
		var fa := PackedFloat32Array()
		var fb := PackedFloat32Array()
		pa.resize(65536)
		pb.resize(65536)
		fa.resize(65536)
		fb.resize(65536)
		var before_a: int = a.channel_calls
		var before_b: int = b.channel_calls
		for y in 256:
			for x in 256:
				var u: int = tile.x*256+x
				var z: int = tile.y*256+y
				var ax: float = u*8+a.depot.x
				var az: float = z*8+a.depot.z
				var idx := y*256+x
				var ha: float = a.ground(ax,az)
				var hb: float = b.ground(ax,az)
				if not is_finite(ha) or not is_finite(hb):
					fail("nonfinite ground")
					return
				pa[idx]=ha
				pb[idx]=hb
				if abs(u*8)<116 and abs(z*8)<116:
					ha=-.27
					hb=-.27
				fa[idx]=ha
				fb[idx]=hb
		var ab := pa.to_byte_array()
		var bb := pb.to_byte_array()
		var af := fa.to_byte_array()
		var bf := fb.to_byte_array()
		var parity := ab==bb and af==bf
		exact=exact and parity
		results.append({"tile":[tile.x,tile.y],"ground64_sha256":sha(ab),"height32_sha256":sha(af),"parity":parity,"channel_A":a.channel_calls-before_a,"channel_B":b.channel_calls-before_b})
	if not exact or a.channel_calls!=24068 or b.channel_calls!=9636:
		fail("ground byte parity/call counts failed: "+str(results))
		return
	print(JSON.stringify({"status":"PASS","tiles":results,"samples":393216,"channel_A":a.channel_calls,"channel_B":b.channel_calls,"scope":"Godot native pure relief Float64 and Float32 projected terrain samples; not Terrain3D rendering or device FPS"}))
	quit(0)
