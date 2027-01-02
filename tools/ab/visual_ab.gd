extends SceneTree
# Same camera, same moment, with a thing off and then on. Prints numbers only:
# share of the frame that changed, by how much, and what it cost to draw.
# AB_SPOT names a view; AB_WHAT names the switch.
const VIEWS := {
	"main_street":[Vector3(148.6,1.7,45),Vector3(146.5,.4,58)],
	"avenue":[Vector3(128,1.7,83),Vector3(150,1.,84.5)],
	"gutter":[Vector3(146.6,1.5,66),Vector3(145.2,0,70)],
	"alley":[Vector3(150,1.7,88-9.5+4),Vector3(144,.6,92)],
	"yard":[Vector3(-3,1.7,11),Vector3(8,1,-6)],
	"stall":[Vector3(0,1.7,-17),Vector3(1.5,1.2,-26)],
	"people":[Vector3(-4,1.7,-22),Vector3(-4,.2,-29)],
	"plot":[Vector3(6.9,1.7,-3),Vector3(14.9,1.4,-4.4)],
	"plot_close":[Vector3(9.6,1.6,-1.6),Vector3(13,1.0,-4.2)],
	"turntable":[Vector3(9,2.2,9),Vector3(0,.2,0)]
}
var zone
var camera := Camera3D.new()


func _initialize() -> void:
	run.call_deferred()


func settle(n := 14) -> void:
	for i in n:
		await process_frame
	await RenderingServer.frame_post_draw


func shot() -> Image:
	await settle()
	var image := root.get_texture().get_image()
	image.convert(Image.FORMAT_RGB8)
	return image


func cost() -> Array:
	return [RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME),
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED)/1048576]


static func compare(a: Image, b: Image) -> String:
	var x := a.get_data()
	var y := b.get_data()
	var changed := 0
	var strong := 0
	var sum := 0.0
	var lum_a := 0.0
	var lum_b := 0.0
	var n := x.size()/3
	for i in range(0,x.size(),3):
		var d: int = maxi(absi(x[i]-y[i]),maxi(absi(x[i+1]-y[i+1]),absi(x[i+2]-y[i+2])))
		changed += int(d>6)
		strong += int(d>24)
		sum += d
		lum_a += x[i]*.3+x[i+1]*.59+x[i+2]*.11
		lum_b += y[i]*.3+y[i+1]*.59+y[i+2]*.11
	return "changed=%.2f%% strongly=%.2f%% mean_change=%.2f/255 brightness %.1f -> %.1f" % [100.*changed/n,100.*strong/n,sum/n,lum_a/n,lum_b/n]


# Mean change in each sixteenth of the width and ninth of the height, as digits.
static func where(a: Image, b: Image) -> String:
	var wide := a.get_width()
	var x := a.get_data()
	var y := b.get_data()
	var sums := PackedFloat32Array()
	sums.resize(144)
	var hue_a := Vector3.ZERO
	var hue_b := Vector3.ZERO
	var hit := 0
	for i in range(0,x.size(),3):
		var n := i/3
		var d: int = maxi(absi(x[i]-y[i]),maxi(absi(x[i+1]-y[i+1]),absi(x[i+2]-y[i+2])))
		sums[(n/wide)*9/a.get_height()*16+(n%wide)*16/wide] += d
		if d>12:
			hit += 1
			hue_a += Vector3(x[i],x[i+1],x[i+2])
			hue_b += Vector3(y[i],y[i+1],y[i+2])
	var text := ""
	for row in 9:
		text += " "
		for col in 16:
			var mean := sums[row*16+col]*144/(x.size()/3)
			text += "." if mean<.3 else str(clampi(roundi(mean),1,9))
	return "where%s  colour there %s -> %s" % [text,(hue_a/maxi(hit,1)).round(),(hue_b/maxi(hit,1)).round()]


func run() -> void:
	zone = load("res://main.tscn").instantiate()
	root.add_child(zone)
	for i in 3:
		await process_frame
	var game = zone.get_node("Game")
	zone.get_node("Player").process_mode = Node.PROCESS_MODE_DISABLED
	zone.get_node("Player/Eyes/WeaponView").visible = false
	if game.hud:
		game.hud.visible = false
	for layer in root.find_children("*","CanvasLayer",true,false):
		layer.visible = false
	camera.fov = 70
	root.add_child(camera)
	camera.make_current()
	var exposure = zone.lighting.exposure
	exposure.auto_exposure_enabled = false
	paused = true
	# Frame blending and upscaling would bury a small change in shimmer.
	root.use_taa = false
	root.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR
	root.scaling_3d_scale = 1
	zone.lighting.env.volumetric_fog_enabled = false
	# Wind in the shaders would otherwise move between one picture and the next.
	Engine.time_scale = 0
	var script: Script = load(OS.get_environment("AB_WHAT"))
	var what = script.new()
	print("AB renderer=%s quality=%s simple=%s" % [RenderingServer.get_current_rendering_method(),GameSettings.value("quality"),Picture.simple()])
	for id in OS.get_environment("AB_VIEWS").split(","):
		if what.has_method("look") and what.look(self,zone,id):
			pass
		elif VIEWS.has(id):
			var row: Array = VIEWS[id]
			game.player.global_position = row[0]-Vector3.UP*1.6
			camera.position = row[0]+Vector3.UP*(game.town.streets.height(row[0].x,row[0].z) if row[0].x>85 else 0.)
			camera.look_at(row[1]+Vector3.UP*(game.town.streets.height(row[1].x,row[1].z) if row[1].x>85 else 0.))
		elif not await out_there(game,id):
			print("AB %s did not settle" % id)
			continue
		await what.set_on(self,zone,false)
		await shot()
		var still := await shot()
		var off := await shot()
		var before := cost()
		await what.set_on(self,zone,true)
		await shot()
		var on := await shot()
		var after := cost()
		var out := OS.get_environment("AB_OUT")
		if out!="":
			var side := "%s_%s" % [id,"phone" if Picture.simple() else "desktop"]
			off.save_png(out.path_join(side+"_before.png"))
			on.save_png(out.path_join(side+"_after.png"))
		print("AB %s noise: %s" % [id,compare(still,off)])
		print("AB %s effect: %s" % [id,compare(off,on)])
		print("AB %s %s" % [id,where(off,on)])
		print("AB %s draws %d -> %d  primitives %d -> %d  memory %d -> %d MB" % [id,before[0],after[0],before[1],after[1],before[2],after[2]])
	quit(0)


# The corridor views that tools/capture_bookmarks.gd takes, settled the same way.
func out_there(game, id: String) -> bool:
	var world = game.corridor
	world.set_physics_process(false)
	var road = world.roads[0]
	var waco: Vector3 = world.relief.crossings[1]
	var x := waco.x-69.0
	var grass := Vector3(x-31,0,world.relief.channel(x-31,waco)+24)
	grass.y = world.relief.grade(grass.x,grass.z)+1.15
	# Low sun straight ahead through the nearest plants.
	var sun: Vector3 = zone.lighting.sun.global_basis.z
	var ahead := Vector3(sun.x,0,sun.z).normalized()
	var verge: Vector3 = road.at_north(3510)+Vector3(11,0,0)
	var a: Vector3 = world.sectors.location("capitol",[-55,0,-87])-world.position
	var c: Vector3 = world.sectors.location("mission",[53,0,-42])-world.position
	var views := {
		"grass_sun":[grass,grass+ahead*7-Vector3.UP,63],
		"verge_sun":[verge+Vector3.UP*1.5,verge+ahead*9+Vector3.UP*.9,63],
		"entry":[a+Vector3(1.,1.65,22.),a+Vector3(0,4.1,7),62],
		"chapel":[c+Vector3(-3.2,1.65,14.),c+Vector3(0,4.4,4),60],
		"highway_hero":[road.at_north(3510)+Vector3(2,3,0),road.at_north(3600)+Vector3.UP*5,59],
		"ground_detail":[grass,grass+Vector3(-7,-1,-4),63],
		"verge":[road.at_north(3510)+Vector3(9,1.7,0),road.at_north(3530)+Vector3(14,1.2,0),63]
	}
	for shot in [["capitol",[-55,0,-87],Vector3(5,3.2,67),Vector3.UP*15,42],["mission",[53,0,-42],Vector3(-3,3.2,36),Vector3(3,9,0),49],
			["stockyards",[-5,8.8,35],Vector3(3,-6,25),Vector3(0,-2,0),45]]:
		var base: Vector3 = world.sectors.location(shot[0],shot[1])-world.position
		views[shot[0]] = [base+shot[2],base+shot[3],shot[4]]
	var view: Array = views[id]
	camera.fov = view[2]
	camera.position = world.position+view[0]
	camera.look_at(world.position+view[1])
	game.player.position = camera.position
	world.refresh(camera.position)
	world.director.update(camera.position,5)
	RenderingServer.render_loop_enabled = false
	var settled: bool = load(get_script().resource_path.get_base_dir().path_join("../capture_load.gd").simplify_path()).settle(world)
	RenderingServer.render_loop_enabled = true
	return settled and not world.sectors.failed
