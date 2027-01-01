extends SceneTree

# Native shader uniforms and production StormSky.bounce; no campaign or render.
# godot --headless --rendering-method gl_compatibility --path src -s res://tests/storm_bounce.gd
class FixtureHours extends RefCounted:
	var filled := 1.

class FixtureDirector extends RefCounted:
	var hours := FixtureHours.new()

class FixtureGame extends RefCounted:
	var director := FixtureDirector.new()

class FixtureStorm extends RefCounted:
	var game := FixtureGame.new()

class FixtureHybrid extends RefCounted:
	var cache := {}

class FixtureRig extends RefCounted:
	var hybrid := FixtureHybrid.new()

var passed := 0
var failed := 0


func _initialize() -> void:
	run.call_deferred()


func check(ok: bool, label: String) -> void:
	print("STORM_BOUNCE ", "PASS " if ok else "FAIL ", label)
	if ok:
		passed += 1
	else:
		failed += 1


func material(shader: Shader) -> ShaderMaterial:
	var skin := ShaderMaterial.new()
	skin.shader = shader
	return skin


func gain(skin: ShaderMaterial, expected: float) -> bool:
	return is_equal_approx(float(skin.get_shader_parameter("bounce_gain")),expected)


# The exact external Hours.fill shader write, without advancing its clock.
func hour_write(owner: FixtureStorm, rig: FixtureRig, base: float) -> void:
	owner.game.director.hours.filled = base
	for skin in rig.hybrid.cache.values():
		if skin is ShaderMaterial:
			skin.set_shader_parameter("bounce_gain",Hours.BOUNCE*base)


func run() -> void:
	var owner := FixtureStorm.new()
	var rig := FixtureRig.new()
	var sky := StormSky.new(owner)
	# Detached StormSky avoids any _ready, weather process or game state.
	# Own its two constructed detached meshes so freeing the fixture frees all.
	sky.add_child(sky.wall)
	sky.add_child(sky.veil)
	sky.light = rig
	var freight := material(preload("res://rendering/shaders/roundhouse_hybrid_gi.gdshader"))
	rig.hybrid.cache["freight"] = freight
	hour_write(owner,rig,1.)
	sky.bounce(.24)
	check(gain(freight,Hours.BOUNCE*.24),"native freight shader receives authored storm dimming")
	sky.bounce(.241)
	check(gain(freight,Hours.BOUNCE*.24),"unchanged hour/cache retains existing depth write threshold")
	hour_write(owner,rig,.55)
	check(gain(freight,Hours.BOUNCE*.55),"external Hours fill actually wrote its new base")
	sky.bounce(.24)
	check(gain(freight,Hours.BOUNCE*.55*.24),"same storm depth reapplies dimming to new hour base")
	var sand := material(preload("res://world/yard_soil.gdshader"))
	sand.set_shader_parameter("bounce_gain",Hours.BOUNCE)
	rig.hybrid.cache["sand"] = sand
	sky.bounce(.24)
	check(gain(freight,Hours.BOUNCE*.55*.24) and gain(sand,Hours.BOUNCE*.55*.24),"new native soil cache material receives same-depth storm dimming")
	var replacement := material(preload("res://world/yard_soil.gdshader"))
	replacement.set_shader_parameter("bounce_gain",Hours.BOUNCE)
	rig.hybrid.cache["sand"] = replacement
	sand.set_shader_parameter("bounce_gain",.9)
	sky.bounce(.24)
	check(rig.hybrid.cache.size()==2 and gain(replacement,Hours.BOUNCE*.55*.24) and gain(sand,.9),"same-size cache identity replacement updates only live materials")
	sky.finish()
	check(gain(freight,Hours.BOUNCE*.55) and gain(replacement,Hours.BOUNCE*.55) and gain(sand,.9) and is_equal_approx(owner.game.director.hours.filled,.55),"actual storm finish returns current hour base without altering hour")
	sky.free()
	print("STORM_BOUNCE_RESULT passed=%d failed=%d" % [passed,failed])
	quit(1 if failed else 0)
