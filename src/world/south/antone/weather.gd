extends RefCounted

# Use the existing Texas atmosphere and both of Sky3D's moving cloud layers.
# The heaviest front hangs over the northern impact, away from the cloister.
static func weight(at: Vector3) -> float:
	return 1.-smoothstep(355.,765.,Vector2(at.x+893.,at.z-7310.).length())


static func front(light: Sky3D, blend: float, at: Vector3) -> void:
	var bank := (1.-smoothstep(130.,500.,Vector2(at.x+942.,at.z-7136.).length()))*blend
	var sky := light.sky
	var env := light.environment
	sky.atm_day_tint = Color("d0d6d3").lerp(Color("ddd4c0"),blend).lerp(Color("aeb39a"),bank)
	sky.cirrus_coverage = lerpf(.28,.47,blend)
	sky.cumulus_coverage = .55+.115*blend+.065*bank
	sky.cumulus_thickness = .0243+.009*blend+.012*bank
	sky.cumulus_absorption = 2.+.41*blend+.46*bank
	light.cloud_intensity = lerpf(.19,.37,blend)
	light.skydome_energy = lerpf(1.16,1.03,blend)
	light.sun.directional_shadow_max_distance = lerpf(235.,312.,blend)
	light.sun_energy = lerpf(2.85,3.64,blend)-.5*bank
	light.ambient_energy = lerpf(.83,.53,blend)
	env.adjustment_contrast = lerpf(1.11,1.22,blend)
	env.adjustment_saturation = lerpf(.87,.81,blend)

	env.volumetric_fog_length = lerpf(122.,464.,blend)


# Wind drives dust off the north lip and west across the rail cut. Keep the
# green particulate below the rim. Haze uses the same lighting as the terrain.
static func fallout(root: Node3D,relief) -> void:
	for hit in preload("res://world/south/antone/grade.gd").IMPACTS:
		var floor_y: float = relief.grade(hit[0]+relief.depot.x,hit[1]+relief.depot.z)
		var base := Vector3(hit[0],floor_y,hit[1])
		var r: float = hit[2]
		for row in [[.0,.13,.0,1.38,.42,1.24,.068],[-.12,.29,-.02,.7,.5,.63,.042],
				[-.28,.48,-.075,.52,.37,.48,.023],[-.56,.6,-.14,.74,.26,.35,.014],
				[-.91,.66,-.19,1.1,.25,.48,.007]]:
			var volume := FogVolume.new()
			var dust := FogMaterial.new()
			dust.density = row[6]
			dust.albedo = Color("584e3e")
			dust.edge_fade = 1.45
			if row[1]<.3:
				dust.albedo = Color("7c9427")
				dust.emission = Color(.15,.47,.012)
			volume.material = dust
			volume.shape = RenderingServer.FOG_VOLUME_SHAPE_ELLIPSOID
			volume.position = base+Vector3(row[0],row[1],row[2])*r
			volume.size = Vector3(row[3],row[4],row[5])*r
			root.add_child(volume)
