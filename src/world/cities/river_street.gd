extends "res://world/towns/edges.gd"

# The canal is lower than the surrounding blocks. Place each tire,
# pole and tree on its own terrain sample, including below the tower.
func deploy(site) -> void:
	details = site
	var xz: Array = site.world.sectors.catalog[site.site].xz
	center = Vector2(xz[0],xz[1])
	rng.seed = site.site.hash()
	k = preload("res://world/civic.gd").new()
	var garden := preload("res://world/cities/frontage.gd").new()
	garden.k = k
	garden.rng.seed = 611
	for edge in [Vector2(-948.,7324.),Vector2(-948.,7366.),Vector2(-947.,7396.),
			Vector2(-959.,7313.),Vector2(-993.,7382.),Vector2(-994.,7352.),Vector2(-987.,7411.)]:
		var p := point(edge.x,edge.y)
		garden.orchard(p,rng.randf_range(4.71,7.39))
		garden.litter(p,14)
		bed(edge.x,edge.y,22,1.11)
	street(-948.,7310.,-.19,23.,5)
	street(-992.,7318.,-.26,21.,5)
	var top := post(-987.,7314.,-.52)
	var right := post(-965.,7312.,.37)
	for i in 3:
		var dx := Vector3(1.17*i-1.17,0,0)
		wire(top+dx,right+dx,1.35+.21*i,.041)
	wire(right,point(-948.,7310.)+Vector3.UP*7.1,1.6,.048)
	wire(top,point(-992.,7318.)+Vector3.UP*7.,1.13)
	for i in 6:
		var z := 7325.+14.*i
		var east := point(-951.23,z+.91)
		garden.litter(east,13)
		garden.litter(point(-993.1,z+3.63),17)
		if i in [1,3,5]:
			garden.lantern(east)
		bed(-950.3,z,14,1.17)
		if i!=3:
			bed(-991.8,z+5.21,11,1.02)
	wreck(-963.7,7314.61,.48,6)
	wreck(-948.2,7338.,-.32,3)
	wreck(-942.1,7373.,.14,7)
	wreck(-949.6,7387.,.79,0)
	wreck(-993.43,7345.,-.19,5)
	wreck(-990.71,7410.6,.38,2)
	wreck(-1006.8,7405.,.46,6)
	barrier(-968.,7318.01,.38)
	barrier(-974.22,7318.57,-.05)
	barrier(-998.9,7399.,.03)
	for p in [Vector2(-974.,7318.),Vector2(-966.,7317.),Vector2(-986.,7317.),
			Vector2(-999.,7399.),Vector2(-993.5,7391.),Vector2(-994.5,7402.)]:
		bed(p.x,p.y,26,1.4,.93)
		garden.litter(point(p.x,p.y),14)
	Stock.park(site.root,39,point(-987.6,7310.2),-.64)
	Stock.park(site.root,45,point(-950.2,7356.),.48)
	Stock.park(site.root,46,point(-995.3,7369.),.14)
	Stock.place(site.root,58,point(-950.4,7327.1),PI*.5,1.07)
	Stock.place(site.root,58,point(-993.22,7339.2),-PI*.5,1.07)
	Stock.place(site.root,79,point(-988.,7316.14),-.27,.88)
	for id in clumps:
		clumps[id].publish(site.root,"Saltbush",Flora.material(),148.)
	var body := StaticBody3D.new()
	body.name = "Paseo"
	site.root.add_child(body)
	var visual := Node3D.new()
	body.add_child(visual)
	k.publish(visual,"wayfinding",Vector3.ONE)
	details = null
