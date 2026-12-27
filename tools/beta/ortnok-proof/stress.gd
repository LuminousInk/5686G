extends SceneTree
const ASSET="res://Ortnok-Medium-Source-StandWalk.glb"
const PERIOD=16.0/22.0
const DT=1.0/24.0
var packed: PackedScene
var stage: Node3D
var shared={}
var results=[]
func _initialize():
	call_deferred("run")
func fail(message):
	print("STRESS_FAIL ",message)
	quit(1)
func weights_ok(actor, expected_phase):
	var p=actor.ap.get_current_animation_position()
	if abs(p-expected_phase)>0.0002:
		return false
	var f=p*22.0
	var k=int(floor(f))%16
	var a=f-floor(f)
	for mesh in actor.meshes:
		for i in 17:
			var want=0.0
			if i==1+k:
				want+=1.0-a
			if i==1+((k+1)%16):
				want+=a
			if abs(mesh.get_blend_shape_value(i)-want)>0.0003:
				return false
	return true
func run():
	if DisplayServer.get_name()=="headless" or RenderingServer.get_current_rendering_method()!="mobile":
		fail("not graphical Mobile")
		return
	Engine.max_fps=0
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	root.size=Vector2i(640,360)
	packed=load(ASSET) as PackedScene
	if packed==null:
		fail("missing imported PackedScene")
		return
	var scene=Node3D.new()
	root.add_child(scene)
	var world=WorldEnvironment.new()
	world.environment=Environment.new()
	world.environment.background_mode=Environment.BG_COLOR
	world.environment.background_color=Color(0.16,0.16,0.16)
	world.environment.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	world.environment.ambient_light_color=Color.WHITE
	world.environment.ambient_light_energy=0.8
	scene.add_child(world)
	var light=DirectionalLight3D.new()
	light.rotation_degrees=Vector3(-50,30,0)
	light.shadow_enabled=false
	scene.add_child(light)
	var cam=Camera3D.new()
	scene.add_child(cam)
	cam.projection=Camera3D.PROJECTION_ORTHOGONAL
	cam.size=10.0
	cam.position=Vector3(0,8.0,11.0)
	cam.look_at(Vector3(0,1,0),Vector3.UP)
	cam.current=true
	for cfg in [[1,false],[1,true],[8,false],[8,true],[8,true],[8,false],[1,true],[1,false]]:
		var count=int(cfg[0])
		var moving=bool(cfg[1])
		stage=Node3D.new()
		scene.add_child(stage)
		var actors=[]
		for i in count:
			var node=packed.instantiate() as Node3D
			if node==null:
				fail("not Node3D")
				return
			stage.add_child(node)
			node.position=Vector3((i%4-1.5)*2.0,0,(floor(i/4.0)-0.5)*3.0) if count==8 else Vector3.ZERO
			var meshes=node.find_children("*","MeshInstance3D",true,false)
			var players=node.find_children("*","AnimationPlayer",true,false)
			if meshes.size()!=2 or players.size()!=1:
				fail("scene inventory")
				return
			for mi in meshes:
				var key=str(mi.name).to_lower()
				var expected={"body":[807,1028],"head":[172,194]}
				if not expected.has(key) or mi.mesh.get_surface_count()!=1 or mi.mesh.get_blend_shape_count()!=17:
					fail("source mesh inventory")
					return
				var arr=mi.mesh.surface_get_arrays(0)
				if arr[Mesh.ARRAY_VERTEX].size()!=expected[key][0] or arr[Mesh.ARRAY_INDEX].size()!=3*expected[key][1]:
					fail("source vertex/index inventory")
					return
				var material=mi.get_active_material(0) as StandardMaterial3D
				if material==null or material.albedo_texture==null or material.albedo_texture.get_width()!=512 or material.albedo_texture.get_height()!=512:
					fail("texture/material inventory")
					return
				var ids=[mi.mesh.get_instance_id(),material.get_instance_id(),material.albedo_texture.get_instance_id()]
				if shared.has(key) and shared[key]!=ids:
					fail("mesh/material/texture not shared")
					return
				shared[key]=ids
			var ap=players[0] as AnimationPlayer
			if not ap.has_animation("stand0") or not ap.has_animation("walk0") or ap.get_animation_list().size()!=2:
				fail("clip count")
				return
			var anim=ap.get_animation("walk0")
			if abs(anim.length-PERIOD)>0.00001:
				fail("walk duration")
				return
			# Isolated runtime loop metadata only, same R001 source-loop policy.
			anim.loop_mode=Animation.LOOP_LINEAR
			ap.callback_mode_process=AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
			ap.play("walk0")
			var phase=float(i)/22.0
			ap.seek(phase,true)
			ap.advance(0.0)
			var actor={"ap":ap,"meshes":meshes,"phase":phase}
			if not weights_ok(actor,phase):
				fail("initial independent phase/weights")
				return
			actors.append(actor)
		var rows=[]
		for f in 36:
			var t=Time.get_ticks_usec()
			if moving:
				for actor in actors:
					actor.ap.advance(DT)
					actor.phase=fposmod(actor.phase+DT,PERIOD)
			var advanced=Time.get_ticks_usec()-t
			await process_frame
			await RenderingServer.frame_post_draw
			var wall=Time.get_ticks_usec()-t
			var v=Viewport.RENDER_INFO_TYPE_VISIBLE
			var s=Viewport.RENDER_INFO_TYPE_SHADOW
			var p=Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME
			var d=Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME
			var o=Viewport.RENDER_INFO_OBJECTS_IN_FRAME
			var row={"frame":f,"wall_us":wall,"advance_call_us":advanced,"visible_primitives":root.get_render_info(v,p),"visible_draws":root.get_render_info(v,d),"visible_objects":root.get_render_info(v,o),"shadow_primitives":root.get_render_info(s,p),"shadow_draws":root.get_render_info(s,d),"render_buffer_bytes":RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_BUFFER_MEM_USED),"render_texture_bytes":RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TEXTURE_MEM_USED)}
			for actor in actors:
				if not weights_ok(actor,actor.phase):
					fail("phase/weights changed or disagreed with source linear sample")
					return
			if f>=12:
				if row.visible_primitives<1222*count or row.visible_draws<=0 or row.shadow_primitives!=0:
					fail("render counters invalid, invisible mesh or unexpected shadow pass")
					return
				rows.append(row)
		results.append({"count":count,"animated":moving,"warmup_frames":12,"sample_frames":rows.size(),"samples":rows})
		print("STRESS_STAGE ",count," ",moving," rows=",rows.size())
		stage.free()
		await process_frame
		await RenderingServer.frame_post_draw
	print("STRESS_PASS ",JSON.stringify({"status":"NATIVE_MOBILE_SOURCE_ONLY_STRESS_PASS","adapter":RenderingServer.get_video_adapter_name(),"renderer":RenderingServer.get_current_rendering_method(),"actual_window":str(root.size),"vsync_mode":DisplayServer.window_get_vsync_mode(),"shared_mesh_material_texture_count":shared.size(),"source_asset_sha256":"dafacd1dcd74b87633fb5afe9a11e162a9236be919a51d6ab81a3758c0e41176","original_source_loop":true,"source_linear_weights_verified_every_frame":true,"rows":results,"device_fps_or_whole_gameplay_claim":false}))
	quit(0)
