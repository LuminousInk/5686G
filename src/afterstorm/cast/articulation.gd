extends RefCounted

# Optional phone boundaries fitted to the original US English recordings.
# Exact line and level count must match before a take can control the lips.
const SOURCE := "res://afterstorm/cast/phones.json"
static var loaded := false
static var library := {}
var until := PackedInt32Array()
var shapes := PackedVector4Array()
var index := 0
var press := 0.


# Parse once with the character assets. The first audio buffer can start
# immediately without waiting for every other speaker's timing to load.
static func prepare() -> void:
	if loaded:
		return
	loaded = true
	if FileAccess.file_exists(SOURCE):
		var data = JSON.parse_string(FileAccess.get_file_as_string(SOURCE))
		if data is Dictionary:
			library = data


func bind(words: String, levels: int, hz: float) -> bool:
	if not is_equal_approx(hz,50.):
		return false
	prepare()
	var take = library.get(words,[])
	if not take is Array or take.size()!=2 or take[0]!=levels or not take[1] is Array:
		return false
	var last := 0
	for segment in take[1]:
		if not segment is Array or segment.size()!=2 or not segment[0] is float or not segment[1] is String:
			return false
		var finish := int(segment[0])
		if finish<=last or finish>levels*2+3:
			return false
		last = finish
		until.append(finish)
		shapes.append(_shape(segment[1]))
	return last>0 and absi(last-levels*2)<=6


# Jaw opening, lip spread, protrusion, and tongue lift. Negative tongue
# values mark labiodentals where the lower lip tucks behind the incisors.
func _shape(sound: String) -> Vector4:
	match sound:
		"P","B","M": return Vector4(0.,-.08,.12,0.)
		"F","V": return Vector4(.17,.37,0.,-.95)
		"DH","TH": return Vector4(.295,.20,.06,.95)
		"T","D","N": return Vector4(.21,.28,0.,.87)
		"L": return Vector4(.35,.29,0.,1.)
		"S","Z": return Vector4(.16,.54,0.,.67)
		"JH","SH","ZH","CH": return Vector4(.255,-.27,.46,.68)
		"Y": return Vector4(.28,.72,0.,.42)
		"K","G","NG": return Vector4(.42,.11,0.,.12)
		"W","UW": return Vector4(.25,-.95,1.,.08)
		"R","ER": return Vector4(.38,-.31,.50,.34)
		"IY","IH": return Vector4(.39,.96,.02,.22)
		"EH","EY": return Vector4(.62,.85,0.,.18)
		"AH","HH": return Vector4(.63,.23,0.,.07)
		"AE","AY": return Vector4(.84,.64,0.,.10)
		"AA","AW": return Vector4(.96,.25,.03,0.)
		"AO","OY": return Vector4(.74,-.44,.69,.03)
		"OW","UH": return Vector4(.55,-.65,.85,.07)
		_: return Vector4.ZERO


func pose(cursor: float, volume: float) -> Vector4:
	var at := cursor*100.
	press = 0.
	while index<until.size() and at>=until[index]:
		index += 1
	if index>=shapes.size():
		return Vector4.ZERO
	var mouth := shapes[index]
	# The neutral lip seam is slightly open. Bring the tissue together
	# for the centre of a voiced or unvoiced bilabial.
	if mouth.x==0. and mouth.z>0.:
		var start := until[index-1] if index>0 else 0
		press = smoothstep(0.,1.5,at-start)*smoothstep(.1,1.2,until[index]-at)
	if index+1<shapes.size():
		var next := shapes[index+1]
		var left := until[index]-at
		# The lips round before the jaw moves. Begin closing a little early
		# on a bilabial, but hold contact right up to the release.
		var spread := 1.-smoothstep(.45,5.7,left)
		var close := 4.6 if next.x==0. else .7 if mouth.x==0. else 3.35
		mouth.x = lerpf(mouth.x,next.x,1.-smoothstep(.12,close,left))
		mouth.y = lerpf(mouth.y,next.y,.85*spread)
		mouth.z = lerpf(mouth.z,next.z,spread)
		mouth.w = lerpf(mouth.w,next.w,1.-smoothstep(.12,3.7,left))
	return mouth*(.51*volume+.49*smoothstep(.014,.43,volume))
