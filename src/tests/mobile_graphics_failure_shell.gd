extends "res://runtime_loader.gd"
# Explicit fixture-only injected failed shell. Actual Lighting construction is
# preserved; on the qualified Compatibility union, mark its native gate false.
# Never use this failure fixture in an export.
func _ready() -> void:
	lighting = preload("res://rendering/lighting.gd").new()
	if lighting.hybrid!=null:
		for property in lighting.hybrid.get_property_list():
			if property.name=="compat_ready":
				lighting.hybrid.set("compat_ready",false)
	# No Game is created, exactly as a failed pre-Game graphics admission.
