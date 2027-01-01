class_name TownProbes
extends Node3D

# Local reflections for Temple's streets. Without them wet-looking glass, enamel
# signs and car roofs mirror a sky that the buildings hide. Desktop only, and not
# on the low setting: the phone renderer keeps its plain sky reflection.
const LONG := 38.0
const TALL := 11.0


static func wanted() -> bool:
	return not Picture.simple() and int(GameSettings.value("quality"))>0


static func spread(town: Town) -> void:
	if not wanted():
		return
	var probes := TownProbes.new()
	probes.name = "Probes"
	town.add_child(probes)
	probes.lay(town,town.game.get_parent().lighting.sun)


func lay(town: Town, sun: DirectionalLight3D) -> void:
	for street in town.plan.streets:
		if street.get("walk_only",false):
			continue
		var along := 1 if street.from[0]==street.to[0] else 0
		var low: float = minf(street.from[along],street.to[along])
		var long: float = absf(street.to[along]-street.from[along])
		var wide: float = (street.half+street.walk)*2
		var parts := ceili(long/LONG)
		for i in parts:
			var part := long/parts
			var at := low+(i+.5)*part
			var p := Vector2(street.from[0],at) if along==1 else Vector2(at,street.from[1])
			var ground := town.streets.height(p.x,p.y)
			var probe := preload("res://world/street_probe.gd").new()
			probe.sun = sun
			probe.position = Vector3(p.x,ground+TALL*.5-.6,p.y)
			# Drawn from head height, where it will be looked at from.
			probe.origin_offset = Vector3(0,2.4-TALL*.5,0)
			probe.size = Vector3(wide,TALL,part+4) if along==1 else Vector3(part+4,TALL,wide)
			probe.box_projection = true
			probe.blend_distance = 2.5
			probe.ambient_mode = ReflectionProbe.AMBIENT_DISABLED
			probe.update_mode = ReflectionProbe.UPDATE_ONCE
			# Only what stands still, so nobody is caught in the glass for good.
			probe.cull_mask = Visuals.BOUNCED
			probe.max_distance = 60
			add_child(probe)
