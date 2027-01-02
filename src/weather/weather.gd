class_name Weather
extends Node3D

# A haboob: a wall of dust that is seen coming for two minutes, swallows the yard for a minute and a half and leaves it changed.
# Everything hangs off one clock, in seconds before (-) or after (+) the nose reaches the middle of the yard.
# While it is calm nothing here runs, and nothing it needs is in memory.
signal changed(phase: Phase)
signal struck(away: float)
enum Phase {CALM, FAR, NEAR, INSIDE, CLEARING, WASHED}
const PACE := 17.0
# Out of the south with a little east in it: in the afternoon sun, straight down the front gate road.
const HEADING := Vector2(-.158,-.987)
const LEAD := 150.0
const HOLD := 95.0
const CLEAR := 30.0
const WASH := 210.0
const MARK := "haboob_waybill"
const CREW := [{"enemy_id":"raider","count":4,"delay":0},{"enemy_id":"raider_veteran","count":1,"delay":5},{"enemy_id":"heavy","count":1,"delay":9}]
# Out in it, a scratch every few seconds, and never the thing that kills anybody.
const BITE := 180
const MERCY := 40
const RARE := 1500.0

# How far eyes carry, against a clear day. Hostiles, guards and turrets all ask reach().
static var sight := 1.0
static var isles := []
var game
var phase := Phase.CALM
var clock := 0.0
var raiders := false
# An optional standalone line test must not consume the authored Waybill storm.
var service_only := false
var came := false
var dug := false
var dust := 0.0
var from_dust := 0.0
var wind := 0.0
var gust := 0.0
var sheltered := false
var exposure := 0
var owed := -1.0
var quiet := 0.0
var parts: Array[Node] = []
var land: StormLand
var dice := RandomNumberGenerator.new()


func _init(session) -> void:
	game = session
	name = "Storm"
	process_priority = 60


func _ready() -> void:
	set_process(false)
	set_physics_process(false)
	var beat := Timer.new()
	beat.wait_time = 5
	beat.timeout.connect(roll.bind(5.0))
	add_child(beat)
	beat.start()
	game.story.moved.connect(story_moved)
	game.story.fired.connect(func(event): if event=="restored": restored())


func _exit_tree() -> void:
	settle()


# --- when it comes ---

# The authored one. Any beat may ask for it; it waits for a quiet moment in the yard.
func call_for(wait := 25.0) -> void:
	if not game.story.has(MARK) and phase==Phase.CALM:
		owed = wait


func story_moved(quest: String, stage: String) -> void:
	if quest!="act1_timetable":
		return
	if stage=="waybill" and game.director.acting:
		# Keep a genuinely authored front owed if the standalone service is
		# already blowing. The same Weather starts it when calm and free.
		if service_only and phase!=Phase.CALM and not game.story.has(MARK):
			owed = 25.0
		else:
			call_for()
	elif stage!="waybill":
		owed = -1


func free_moment() -> bool:
	return Thumbs.in_yard(game) and game.hp>0 and not game.yard.defense.active and not game.car.driving and not game.corridor.active and not game.news.reading()


# Every few seconds: the storm the story is waiting for, or, seldom, one nobody ordered.
func roll(seconds: float) -> void:
	if phase!=Phase.CALM or not game.director.acting or not free_moment():
		return
	if owed>=0:
		owed -= seconds
		if owed<0:
			begin(LEAD,true)
		return
	quiet += seconds
	if quiet>RARE and game.director.hours.now and game.director.hours.now[8]<.3 and dice.randf()<seconds/RARE:
		begin(LEAD,game.story.has("act1_complete") and dice.randf()<.5)


func begin(lead := LEAD, with_raiders := false) -> bool:
	return _start_front(lead,with_raiders,false)


# The original manual line test is independent of Waybill, but cannot
# replace an authored front that is already owed or consume its story mark.
func begin_service() -> bool:
	if phase!=Phase.CALM or owed>=0. or not free_moment():
		return false
	if game.story.at("act1_timetable","waybill") and not game.story.has(MARK):
		return false
	return _start_front(LEAD,false,true)


func _start_front(lead: float, with_raiders: bool, standalone: bool) -> bool:
	if phase!=Phase.CALM or game.corridor.active:
		return false
	# Give back Claude exterior light before StormSky measures its loan.
	if is_instance_valid(game.corridor.look):
		game.corridor.look.suspend_visual_ownership()
	service_only = standalone
	clock = -maxf(lead,1)
	raiders = with_raiders
	came = false
	dug = false
	quiet = 0
	owed = -1
	from_dust = dust
	exposure = 0
	# It measures the light it is about to change, so nothing may still be easing.
	game.director.hours.rest()
	parts = [StormSky.new(self),StormAir.new(self),StormSound.new(self),StormFolk.new(self)]
	for part in parts:
		add_child(part)
	set_process(true)
	set_physics_process(true)
	turn()
	return true


# Straight to a moment, for tests, pictures and the console.
func seek(to: float) -> void:
	if phase==Phase.CALM:
		begin(LEAD,false)
	clock = to
	for part in parts:
		part.jumped()
	turn()
	if phase!=Phase.CALM:
		feel_wind()


# Over at once, with everything borrowed handed back. The dust stays unless told otherwise.
func settle(keep_dust := true) -> void:
	var was := phase
	phase = Phase.CALM
	service_only = false
	for part in parts:
		if is_instance_valid(part):
			part.set_process(false)
			part.finish()
			part.queue_free()
	parts.clear()
	sight = 1.0
	isles = []
	wind = 0
	gust = 0
	set_process(false)
	set_physics_process(false)
	if not keep_dust:
		dust = 0
		# The shader state is not the whole deposit: clear the existing
		# decals, banks and landed litter before restoring a save's dust.
		if is_instance_valid(land) and not land.is_queued_for_deletion():
			land.show_dust(0.,true)
	share()
	if was!=Phase.CALM:
		changed.emit(phase)


# A loaded save has no storm in it, but a yard that had one still shows it.
func restored() -> void:
	settle(false)
	owed = -1
	if game.story.has(MARK):
		dust = .7
		lay_dust()
		share()
	elif game.story.at("act1_timetable","waybill") and game.director.acting:
		call_for(40)


# --- the clock ---

func phase_at(time: float) -> Phase:
	if time<-45: return Phase.FAR
	if time<0: return Phase.NEAR
	if time<HOLD: return Phase.INSIDE
	if time<HOLD+CLEAR: return Phase.CLEARING
	return Phase.WASHED if time<HOLD+CLEAR+WASH else Phase.CALM


func turn() -> void:
	var now := phase_at(clock)
	if now==phase:
		return
	if now==Phase.CALM:
		settle()
		return
	phase = now
	if phase==Phase.INSIDE:
		if not service_only:
			game.story.mark(MARK)
		lay_dust()
	changed.emit(phase)


func _process(delta: float) -> void:
	clock += delta
	turn()
	if phase==Phase.CALM:
		return
	# Out on the road the yard's weather is somebody else's.
	if game.corridor.active:
		settle()
		return
	feel_wind()
	if land and phase>=Phase.INSIDE:
		dust = maxf(dust,lerpf(from_dust,.9,smoothstep(8,HOLD+12,clock)))
		land.show_dust(dust,phase!=Phase.WASHED)
	share()
	# What the wind digs up is there when the air clears.
	if not dug and clock>30:
		dug = true
		game.fixtures.refresh()


# Dead calm, then the cold outflow, then the thing itself. Gusts never keep time with each other.
func feel_wind() -> void:
	var t := clock
	gust = clampf(.5+.32*sin(t*.61)+.24*sin(t*1.43+1.3)+.16*sin(t*3.1+.4),0,1)
	if t<-60:
		wind = .10
	elif t<-26:
		wind = lerpf(.10,.02,smoothstep(-60,-50,t))
	elif t<0:
		wind = lerpf(.02,.72,smoothstep(-26,-4,t))*(.75+.25*gust)
	else:
		wind = (.62+.38*gust)*fade()
	sight = lerpf(1,lerpf(.46,.24,gust),core())


# 1 while the storm is at full strength, falling away as it passes.
func fade() -> float:
	return 1-smoothstep(HOLD-4,HOLD+CLEAR,clock)


func core() -> float:
	return smoothstep(-2,7,clock)*fade()


# How deep in the dust a point is, 0 to 1. The nose crosses the yard in about seven seconds.
func depth_at(point: Vector3) -> float:
	if phase==Phase.CALM:
		return 0
	return smoothstep(0,45,clock*PACE-Vector2(point.x,point.z).dot(HEADING))*fade()


func share() -> void:
	if DisplayServer.get_name()!="headless":
		RenderingServer.global_shader_parameter_set("storm",Vector4(dust,wind,HEADING.x,HEADING.y))


func lay_dust() -> void:
	if not land:
		land = StormLand.new(self)
		add_child(land)
	land.show_dust(dust,true)


# --- what it does to a fight ---

# A range in clear air, cut to what can be made out now. Anyone standing in lamplight is an outline from further off.
static func reach(clear: float, at := Vector3.INF) -> float:
	if sight>=.999:
		return clear
	for isle in isles:
		if at.distance_squared_to(isle[0])<isle[1]*isle[1]:
			return clear*lerpf(sight,1,.6)
	return clear*sight


func roofed(at: Vector3) -> bool:
	return not game.ray(at+Vector3.UP*1.7,at+Vector3.UP*16,[game.player.get_rid()]).is_empty()


func _physics_process(_delta: float) -> void:
	var tick := Engine.get_physics_frames()
	if tick%20==0:
		sheltered = game.car.driving or roofed(game.player.global_position)
	if tick%30==0:
		parts[0].find_lamps()
	if clock>=14 and clock<HOLD-25 and raiders and not came and not game.yard.defense.active and game.hp>0:
		came = game.yard.defense.start_custom(CREW,["Front gate"],"storm")
		if came:
			game.notify("They came in with it")
	if core()<.5 or sheltered or game.hp<=MERCY or game.modal:
		return
	exposure += 1
	if exposure%BITE==0:
		game.damage(1)
		if exposure==BITE:
			game.notify("Grit   ·   Get under a roof")
