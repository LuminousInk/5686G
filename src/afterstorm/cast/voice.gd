extends RefCounted

# The service supplies normalized levels in equal time windows. Integrating
# active windows retimes the written vowels and lip closures to the recorded
# duration without advancing through silence.
var frames := PackedVector2Array()
var rate := 50.
var age := 0.
var amplitude := 0.
var accent := 0.
var finished := false
var source: AudioStreamPlayer3D
var cursor := 0.
var spaces := PackedVector2Array()
var phrases := PackedVector2Array()
var pauses := PackedVector2Array()
var pace := 1.
var pause_index := 0


func _init(samples: PackedFloat32Array, hz: float, player: AudioStreamPlayer3D = null) -> void:
	source = player
	rate = maxf(1.,hz)
	var progress := 0.
	for value in samples:
		var level := clampf(value,0.,1.) if is_finite(value) else 0.
		frames.append(Vector2(progress,level))
		progress += smoothstep(.015,.10,level)*(.68+sqrt(level)*.32)
	frames.append(Vector2(progress,0.))
	if progress>0:
		for i in frames.size():
			frames[i].x /= progress


# Audio advances on its own thread. When the renderer misses a frame, read
# the voice position again instead of accumulating the lost time as lip lag.
static func playhead(player: AudioStreamPlayer3D) -> float:
	var mixed := player.get_playback_position()
	if mixed<=0.:
		return 0.
	var since := minf(.05,AudioServer.get_time_since_last_mix())
	return maxf(0.,mixed+since-AudioServer.get_output_latency())


# Map punctuation to actual breaths. Word breaks are weaker candidates,
# useful when the actor pauses in the middle of a written sentence.
func boundary(count: int, letter: String) -> void:
	if count<=0:
		return
	var cost := 0. if letter in ".!?" else .12 if letter==" " else .018
	if not spaces.is_empty() and spaces[-1].x==count:
		spaces[-1].y = minf(spaces[-1].y,cost)
	else:
		spaces.append(Vector2(count,cost))


func align(count: int) -> void:
	if count<=1 or spaces.is_empty():
		return
	phrases.append(Vector2.ZERO)
	var silence := 0
	var quiet := 0.
	for i in frames.size():
		var point := frames[i]
		if point.y<.02:
			silence += 1
			continue
		if silence>=roundi(.30*rate):
			pauses.append(Vector2(i-silence,i)/rate)
			quiet += silence/rate
		if silence>=roundi(.18*rate) and point.x>phrases[-1].x+.012 and point.x<.984:
			var best := .15
			var anchor := 0.
			for stop in spaces:
				var progress := stop.x/count
				var error := absf(progress-point.x)+stop.y
				if progress>phrases[-1].y+.008 and progress<1. and error<best:
					best = error
					anchor = progress
			if anchor>0.:
				phrases.append(Vector2(point.x,anchor))
		silence = 0
	phrases.append(Vector2.ONE)
	# Leave room for the natural rests in the ten-second gesture clips.
	pace = clampf(9.95/maxf(.1,(frames.size()-1)/rate-.77*quiet),.80,1.)
	var index := 1
	for i in frames.size():
		var at := frames[i].x
		while index<phrases.size()-1 and at>phrases[index].x:
			index += 1
		var a := phrases[index-1]
		var b := phrases[index]
		frames[i].x = remap(at,a.x,b.x,a.y,b.y)
	spaces.clear()


func gesture_rate() -> float:
	while pause_index<pauses.size() and cursor>=pauses[pause_index].y:
		pause_index += 1
	if pause_index==pauses.size():
		return pace
	var gap := pauses[pause_index]
	var still := smoothstep(gap.x-.18,gap.x+.10,cursor)*(1.-smoothstep(gap.y-.21,gap.y,cursor))
	return pace*(1.-.78*still)


func tick(delta: float) -> float:
	cursor = maxf(cursor,playhead(source)) if is_instance_valid(source) else age
	var index := cursor*rate
	var frame := int(index)
	age = cursor+delta
	if frame>=frames.size()-1:
		amplitude = 0.
		accent = 0.
		finished = true
		return 1.
	var sample := frames[frame].lerp(frames[frame+1],index-frame)
	var volume := sqrt(sample.y)*smoothstep(.008,.075,sample.y)
	accent = maxf(maxf(0.,volume-amplitude),accent*exp(-delta*8.))
	amplitude = volume
	return sample.x
