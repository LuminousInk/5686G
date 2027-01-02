extends RefCounted

const Regional = preload("res://world/regional_relief.gd")
const Landscape = preload("res://private_preview/owner_landscape_resources.gd")


# Independent stream: never reseed an existing stand or move the next
# cell's trees. Publish through the current woodland and rubble batches.
static func scatter(woods, parent: Node3D, cell: int, span: float) -> void:
	var terrain = woods.relief
	var pears := []
	var shrubs := []
	var trees := []
	var dice := RandomNumberGenerator.new()
	for row in Regional.WINDOWS:
		var center: Vector2 = row[0]
		if floori(-center.y/span)!=cell or not terrain.regional.has(Vector2i(center)):
			continue
		dice.seed = row[3]+300
		woods.rng.seed = row[3]+400
		var prairie: bool = row[2]<=6
		for i in 36:
			var group := center+Vector2(dice.randf_range(-76,76),dice.randf_range(-92,92))
			for j in 4:
				var q := group+Vector2(dice.randf_range(-8,8),dice.randf_range(-8,8))
				var p := Vector3(q.x,0,q.y)
				if not woods.clear_site(p,6):
					continue
				var slope := gradient(terrain,q).length()
				if slope>.47:
					continue
				p.y = woods.ground_range(p).x-.06
				if j<2 or prairie:
					woods.bunchgrass(p,60,dice)
				elif slope>.13:
					woods.plant(p,dice.randf_range(2.2,4.6),dice.randf()<.27)
				elif i%5==0:
					if dice.randf()<.45:
						pears.append(Transform3D(Basis(Vector3.UP,dice.randf()*TAU),p))
				elif i%3==0:
					trees.append([p,dice.randf_range(3.2,5.8),6+dice.randi()%2,dice.randf()])
				else:
					shrubs.append(Transform3D(Basis(Vector3.UP,dice.randf()*TAU),p))
	if pears.is_empty() and shrubs.is_empty() and trees.is_empty():
		return
	var wild := YardWilds.new()
	wild.root = parent
	if pears:
		wild.strew("PricklyPear",YardPear.clump(dice),pears,65)
	if shrubs and Landscape.has_scene("res://archive/canyon/shrub_02.gltf"):
		var pieces := YardWilds.parts("res://archive/canyon/shrub_02.gltf","shrub_02_a")
		wild.strew("Creosote",pieces,shrubs,55,Color(1.15,1.12,.84),false)
	if trees and Landscape.has_texture(YardPlants.ROOT+"scrub_cards.webp"):
		parent.add_child(YardFar.stand(trees,dice))


static func gradient(profile, p: Vector2) -> Vector2:
	var dx: float = profile.grade(p.x+4,p.y)-profile.grade(p.x-4,p.y)
	var dz: float = profile.grade(p.x,p.y+4)-profile.grade(p.x,p.y-4)
	return Vector2(dx,dz)/8.


static func talus(rocks, cell: int, span: float) -> void:
	var profile = rocks.landscape.zone.relief
	for row in Regional.WINDOWS:
		var center: Vector2 = row[0]
		if row[2]<=6 or floori(-center.y/span)!=cell or not profile.regional.has(Vector2i(center)):
			continue
		rocks.rng.seed = row[3]+500
		for i in 110:
			var p := center+Vector2(rocks.rng.randf_range(-82,82),rocks.rng.randf_range(-90,90))
			var up := gradient(profile,p)
			if up.length()<.32:
				continue
			p -= up.normalized()*rocks.rng.randf_range(1.5,11.)
			var radius := .16+.83*pow(rocks.rng.randf(),3)
			rocks.stone(Vector3(p.x,0,p.y),radius,radius*.58,false)
