extends SceneTree
# Direct real Sky3D exterior setup and the real active quality grade. Lightweight
# owner only supplies the corridor/daylight references demanded by GameSettings.
const Garden=preload("res://world/garden.gd")
class CorridorOwner extends Node:
	var daylight: Sky3D
class SettingsOwner extends Node:
	var corridor: CorridorOwner
	var front: Node
var failures:=0
var passes:=0

func _initialize()->void:
	run.call_deferred()

func check(ok:bool,text:String)->void:
	if ok:passes+=1
	else:failures+=1
	print("GARDEN_PASS " if ok else "GARDEN_FAIL ",text)

func approx(a:float,b:float)->bool:
	return absf(a-b)<=0.00001

func effects(sky:Sky3D)->Array:
	return GameSettings.EFFECTS.map(func(key): return bool(sky.environment.get(key)))

func run()->void:
	var actual:=RenderingServer.get_current_rendering_method()
	var expected:=OS.get_environment("LONESTAR_GARDEN_EXPECT_RENDERER")
	check(expected in ["gl_compatibility","mobile","forward_plus"] and actual==expected,"actual renderer matches requested "+actual)
	var advanced:=actual=="forward_plus"
	check(Picture.simple()==(not advanced),"actual Picture capability")
	var prior_book:=GameSettings.book.duplicate(true)
	var prior_full:=GameSettings.full.duplicate()
	GameSettings.full.clear()
	var owner:=SettingsOwner.new()
	var corridor:=CorridorOwner.new()
	owner.add_child(corridor);owner.corridor=corridor
	root.add_child(owner)
	for preset in [0,1]:
		var sky:=Sky3D.new()
		corridor.add_child(sky)
		corridor.daylight=sky
		check(is_instance_valid(sky.sun) and is_instance_valid(sky.tod) and sky.environment!=null,"actual Sky3D initialized "+str(preset))
		sky.tod.game_time_enabled=false
		sky.current_time=16.62
		sky.fog_enabled=false # exact corridor's screen-space pass is off
		# Preserve actual pre-existing ordinary environment lighting/fog values,
		# even before the corridor enables normal exterior fog after Garden.
		sky.environment.fog_enabled=true
		sky.environment.fog_density=.00036
		sky.environment.fog_sky_affect=.08
		sky.environment.ambient_light_energy=.83
		sky.sun_energy=2.85
		var direct_energy:=sky.sun.light_energy
		var common:Array=[sky.environment.volumetric_fog_anisotropy,sky.environment.volumetric_fog_ambient_inject,sky.environment.volumetric_fog_temporal_reprojection_amount,sky.sun.light_volumetric_fog_energy]
		Garden.exterior(sky,preset)
		var eye:=sky.camera_attributes as CameraAttributesPractical
		check(eye!=null and eye.auto_exposure_enabled==advanced,"exposure capability before grade "+str(preset))
		check(approx(eye.auto_exposure_min_sensitivity,132.) and approx(eye.auto_exposure_max_sensitivity,183.) and approx(eye.auto_exposure_speed,.85) and approx(eye.auto_exposure_scale,.33),"original exposure numeric preset retained "+str(preset))
		check(effects(sky)==[advanced,advanced,advanced,advanced],"all advanced effects capability before quality grade "+str(preset))
		check(approx(sky.environment.volumetric_fog_density,.00034) and approx(sky.environment.volumetric_fog_length,122.) and approx(sky.environment.ssil_intensity,.28),"original advanced numeric settings retained "+str(preset))
		check(sky.sun.shadow_enabled and sky.sun.directional_shadow_mode==DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS and approx(sky.sun.light_energy,direct_energy),"original direct sun and shadow setup retained")
		check(sky.environment.fog_enabled and approx(sky.environment.fog_density,.00036) and approx(sky.environment.fog_sky_affect,.08) and approx(sky.environment.ambient_light_energy,.83),"ordinary distance fog and ambient preserved")
		check(sky.has_meta("visual_preset_common") and sky.get_meta("visual_preset_common")==common,"captured exact authored baseline lens")
		var lens:Array=[sky.environment.volumetric_fog_anisotropy,sky.environment.volumetric_fog_ambient_inject,sky.environment.volumetric_fog_temporal_reprojection_amount,sky.sun.light_volumetric_fog_energy]
		var want:Array=[.48,.12,.82,1.65] if preset==0 else common
		check(approx(lens[0],want[0]) and approx(lens[1],want[1]) and approx(lens[2],want[2]) and approx(lens[3],want[3]),"exact selected visual preset lens")
		# Test actual quality transitions 2→1→0→2. The simple renderer may
		# never accidentally cache or re-enable unsupported features.
		for quality in [2,1,0,2]:
			GameSettings.book.quality=float(quality)
			GameSettings.grade_exterior(owner)
			var active:=[advanced and quality==2,advanced and quality==2,advanced and quality>=1,advanced and quality>=1]
			check(effects(sky)==active,"actual grade exterior "+str(preset)+"/"+str(quality))
			check(GameSettings.full.has(sky.environment) and GameSettings.full[sky.environment]==[advanced,advanced,advanced,advanced],"actual authored capability cache remains stable")
			check(eye.auto_exposure_enabled==advanced and sky.environment.fog_enabled and sky.sun.shadow_enabled,"quality does not corrupt exposure or direct fog/sun")
		Garden.visual_preset(sky,1-preset)
		var restored:Array=[sky.environment.volumetric_fog_anisotropy,sky.environment.volumetric_fog_ambient_inject,sky.environment.volumetric_fog_temporal_reprojection_amount,sky.sun.light_volumetric_fog_energy]
		var opposite:Array=common if preset==0 else [.48,.12,.82,1.65]
		check(approx(restored[0],opposite[0]) and approx(restored[1],opposite[1]) and approx(restored[2],opposite[2]) and approx(restored[3],opposite[3]),"live alternate lens toggle retained")
		GameSettings.full.erase(sky.environment)
		corridor.daylight=null
		corridor.remove_child(sky);sky.free()
		await process_frame
	GameSettings.book=prior_book;GameSettings.full=prior_full
	owner.free()
	print("GARDEN_RENDERER_RESULT renderer=",actual," passes=",passes," failures=",failures)
	quit(0 if failures==0 else 2)
