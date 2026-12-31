extends SceneTree

# Forward+ from the actual game. Camera and HUD only. All positions are
# depot-local. A ground shot starts above the lane and uses a Jolt floor hit.
const VIEWS := {
	"BreakCar":[Vector3(-1125,4.92,7329.13),Vector3(-1134.69,-6.41,7332.15),47],
	"BreakBus":[Vector3(-1115,2.45,7375),Vector3(-1132,-10,7366.34),54],
	"VelaBar":[Vector3(-1131.51,-4.73,7604.88),Vector3(-1136.42,-4.91,7602.58),58,true],
	"ColdSide":[Vector3(-971.78,-5.14,7611.78),Vector3(-969.01,-4.09,7627.97),59,true],
	"LetterDrop":[Vector3(-978.11,-5.24,7608.24),Vector3(-979.44,-5.28,7599.14),58,true],
	"MotorCourt":[Vector3(-1023.84,25.0,7562.74),Vector3(-989.63,-3.05,7598.26),48],
	"Printer":[Vector3(-992.53,-5.18,7600.58),Vector3(-990.35,-4.23,7616.52),59,true],
	"StationCorner":[Vector3(-1003.04,-5.21,7600.07),Vector3(-992.45,-3.51,7596.2),60,true],
	"UnderCanopy":[Vector3(-993.42,-5.21,7598.23),Vector3(-991.34,-3.72,7583.71),62,true],
	"CourierLane":[Vector3(-996.68,-5.24,7585.33),Vector3(-977.47,-4.68,7596.21),59,true],
	"Poseidon":[Vector3(-1007.6,-5.14,7572.65),Vector3(-996.9,-4.11,7590.3),58,true],
	"LeonaRoad":[Vector3(-1162.83,-5.5,7652.44),Vector3(-1049.3,-3.34,7662.47),49,true],
	"PorchRow":[Vector3(-925.35,-5.14,7613.17),Vector3(-947.75,-3.5,7614.86),56,true],
	"DepotAlley":[Vector3(-1002.35,-5.19,7583.64),Vector3(-983.59,-3.6,7628.33),54,true],
	"Navarro":[Vector3(-949.61,-5.22,7648.14),Vector3(-953.63,-3.51,7571.47),50,true],
	"PeachStreet":[Vector3(-952.46,-5.73,7655.07),Vector3(-1017.41,-4.68,7661.72),55,true],
	"LavacaGrid":[Vector3(-1003.6,111,7828.5),Vector3(-986.5,-3,7581.4),39],
	"WardEntry":[Vector3(-911.02,-5.34,7638.46),Vector3(-905.74,-5.78,7635.65),62,true],
	"WardDesk":[Vector3(-912.57,-5.31,7636.94),Vector3(-906.54,-5.75,7634.47),53,true],
	"PorchCheck":[Vector3(-919.83,-5.67,7654.58),Vector3(-910.64,-5.31,7639.29),52,true],
	"AtHome":[Vector3(-971.93,-5.97,7676.30),Vector3(-969.55,-6.08,7668.91),62,true],
	"Stove":[Vector3(-968.34,-5.96,7676.25),Vector3(-971.33,-6.08,7669.25),62,true],
	"KitchenDoor":[Vector3(-967.66,-5.92,7671.14),Vector3(-971.77,-6.15,7676.79),62,true],
	"RanchYard":[Vector3(-961.98,-5.92,7671.37),Vector3(-967.93,-6.11,7671.83),62,true],
	"BackWindow":[Vector3(-912.51,-5.56,7632.80),Vector3(-913.04,-5.79,7638.92),62,true],
	"ClubHouse":[Vector3(-904.86,-5.59,7635.99),Vector3(-913.64,-5.77,7635.81),62,true],
	"FrontRoom":[Vector3(-911.29,-5.61,7638.14),Vector3(-904.88,-5.76,7635.87),62,true],
	"Scullery":[Vector3(-911.23,-5.60,7638.01),Vector3(-915.48,-5.73,7632.19),62,true],
	"MarketHousing":[Vector3(-919.24,-5.72,7656.15),Vector3(-910.76,-3.01,7640.82),51,true],
	"DepotStreet":[Vector3(-957.40,-5.74,7658.91),Vector3(-949.64,-1.60,7592.16),55,true],
	"Crown":[Vector3(-964.93,-5.65,7649.02),Vector3(-972.92,-4.22,7667.86),54,true],
	"PeachPorches":[Vector3(-1007.15,-5.69,7653.35),Vector3(-977.41,-4.44,7666.30),52,true],
	"LavacaFromBridge":[Vector3(-881.58,-5.58,7652.43),Vector3(-994.42,-3.08,7653.96),53,true],
	"LavacaFromWest":[Vector3(-1066.94,-5.74,7658.08),Vector3(-972.06,-0.78,7652.49),54,true],
	"RadioWindow":[Vector3(-1131.19,-4.71,7604.89),Vector3(-1128.53,-4.95,7603.11),61,true],
	"Vela":[Vector3(-1130.11,-4.69,7604.03),Vector3(-1133.99,-4.92,7600.30),63,true],
	"TheCaller":[Vector3(-1134.40,-4.71,7604.84),Vector3(-1136.95,-4.96,7603.31),58,true],
	"FightNight":[Vector3(-1133.90,-4.74,7607.08),Vector3(-1132.62,-4.94,7601.62),62,true],
	"FireExit":[Vector3(-1136.54,-4.67,7601.74),Vector3(-1133.95,-5.01,7607.40),64,true],
	"Closet":[Vector3(-1136.14,-4.76,7608.05),Vector3(-1138.69,-4.96,7602.96),61,true],
	"LoadingDoor":[Vector3(-1132.36,-4.71,7604.45),Vector3(-1128.86,-4.97,7605.58),67,true],
	"Showroom":[Vector3(-1129.20,-4.69,7604.50),Vector3(-1135.98,-4.96,7602.96),68,true],
	"InTheShop":[Vector3(-1132.05,-4.64,7599.15),Vector3(-1130.87,-4.98,7605.93),66,true],
	"NorthStock":[Vector3(-1133.76,-4.74,7607.66),Vector3(-1133.63,-4.93,7600.61),67,true],
	"TicketDoor":[Vector3(-1131.20,-4.79,7612.73),Vector3(-1133.48,-5.00,7606.85),62,true],
	"ArcadeDoor":[Vector3(-1156.51,-5.06,7623.29),Vector3(-1131.41,-4.13,7611.18),53,true],
	"ColaSteps":[Vector3(-1138.65,-5.09,7629.69),Vector3(-1127.61,-4.37,7621.65),55,true],
	"StockYard":[Vector3(-1119.56,-4.82,7607.35),Vector3(-1176.21,-1.78,7643.46),51,true],
	"Stripped":[Vector3(-1172.94,-5.20,7638.49),Vector3(-1164.77,-4.90,7630.41),52,true],
	"TradeReturns":[Vector3(-1128.11,-4.85,7613.63),Vector3(-1134.59,-4.20,7629.22),48,true],
	"BottleReturn":[Vector3(-1145.12,-5.08,7625.44),Vector3(-1132.31,-3.90,7628.45),54,true],
	"FloresPorch":[Vector3(-1092.35,-4.94,7583.20),Vector3(-1079.83,-2.52,7595.06),58,true],
	"Kitchen":[Vector3(-1077.79,-4.94,7592.85),Vector3(-1078.79,-5.54,7600.05),68,true],
	"TopLanding":[Vector3(-1077.66,-1.53,7603.18),Vector3(-1078.67,-2.14,7597.78),68,true],
	"TheHall":[Vector3(-1076.54,-1.53,7595.49),Vector3(-1079.63,-2.14,7599.25),64,true],
	"AltaBalcony":[Vector3(-1079.38,-1.53,7589.28),Vector3(-1086.29,-2.48,7592.17),61,true],
	"Flores":[Vector3(-1200.3,33.,7701),Vector3(-1106,-3.,7581),49],
	"CattleRoad":[Vector3(-1206.5,-5.5,7656.28),Vector3(-1158,-3.1,7633),54,true],
	"Bucks":[Vector3(-1186.34,-5.6,7652.49),Vector3(-1195.61,-3.81,7638.42),55,true],
	"Grill":[Vector3(-1201.26,-5.6,7645.81),Vector3(-1204.03,-5.64,7639.01),59,true],
	"LunchOrder":[Vector3(-1206.32,-5.46,7638.84),Vector3(-1203.58,-5.54,7637.93),67,true],
	"FloresBend":[Vector3(-1171.74,-5.2,7638),Vector3(-1125.08,-3.6,7610),53,true],
	"ColdRoom":[Vector3(-1124.64,-4.6,7614.64),Vector3(-1088.82,-3.55,7586),52,true],
	"SanSaba":[Vector3(-1183.79,-5.01,7622.35),Vector3(-1183.17,-3.08,7577.44),54,true],
	"Stock":[Vector3(-1147.91,-6.4,7655),Vector3(-1086.,-4.9,7651),53,true],
	"ServiceLot":[Vector3(-1061,22,7677),Vector3(-1053,-5.4,7600.4),52],
	"MotorRow":[Vector3(-1060.13,-7.9,7652.71),Vector3(-1027.65,-4.1,7609),52,true],
	"PartsSign":[Vector3(-1038.08,-6.63,7622.09),Vector3(-1041.83,-5.18,7614.31),54,true],
	"PartsDoor":[Vector3(-1025.18,-5.53,7605.19),Vector3(-1034.13,-5.83,7599.53),54,true],
	"LastGarage":[Vector3(-1032.75,-5.72,7599.58),Vector3(-1036.86,-5.96,7598.19),64,true],
	"PartsCounter":[Vector3(-1034.22,-5.9,7597.78),Vector3(-1037.56,-5.99,7597.96),65,true],
	"BrokenAxle":[Vector3(-1046.79,-5.36,7602.23),Vector3(-1053.32,-5.59,7595.77),57,true],
	"NightClass":[Vector3(-714.68,8.63,7097.62),Vector3(-717.62,7.67,7095.94),60,true],
	"SchoolCot":[Vector3(-715.28,8.66,7096.78),Vector3(-711.71,7.48,7097.59),59,true],
	"SchoolDoor":[Vector3(-715.14,8.88,7088.85),Vector3(-713.6,8.21,7095.1),57,true],
	"SchoolOffice":[Vector3(-712.82,8.97,7096.5),Vector3(-718.29,7.88,7097.93),66,true],
	"RollCall":[Vector3(-718.88,8.98,7097.12),Vector3(-719.82,7.73,7101.76),61,true],
	"Gantry":[Vector3(-810.7,7.52,7135.13),Vector3(-818.1,6.64,7115.8),53,true],
	"Taps":[Vector3(-819.41,7.98,7126.59),Vector3(-804.2,7.41,7122.91),51,true],
	"WaterHill":[Vector3(-770,36,7146),Vector3(-810.41,7.98,7119.59),48],
	"Playground":[Vector3(-758.61,9.2,7075.81),Vector3(-731.72,9.27,7079.47),57,true],
	"RidgeSouth":[Vector3(-1045.5,105,7747),Vector3(-989,4.,7522),47],
	"RidgePass":[Vector3(-1153.24,-3.4,7622.32),Vector3(-987.4,-1.1,7532),48,true],
	"FrontDoors":[Vector3(-790.3,9.1,7020.37),Vector3(-780.84,8.51,7031),61,true],
	"BoardingStair":[Vector3(-781.49,9.1,7024.45),Vector3(-781.36,8.6,7031.4),58,true],
	"Shelter":[Vector3(-733.92,9.43,7090.2),Vector3(-715.26,9.05,7096.9),58,true],
	"TankWater":[Vector3(-819,6.3,7134.3),Vector3(-811.96,7.66,7119.2),58,true],
	"MarketSide":[Vector3(-798.45,9.33,7063.03),Vector3(-762,8.48,7056.56),54,true],
	"BusLunch":[Vector3(-1122.41,-3.54,7510.65),Vector3(-1153.89,-2.59,7503),53],
	"DriverView":[Vector3(-1008,9.02,7048.13),Vector3(-975.22,9.64,7067.01),56,true],
	"Porches":[Vector3(-798.32,9.5,7070.19),Vector3(-813.74,8.41,7075.84),58,true],
	"TheSchool":[Vector3(-726.82,9.4,7062.38),Vector3(-733.74,9.17,7040.32),55,true],
	"BlueHouse":[Vector3(-746,9.47,7065.19),Vector3(-730.53,8.63,7079.7),52,true],
	"WestYard":[Vector3(-796.36,9.21,7074.69),Vector3(-772.17,8.63,7080.46),55,true],
	"Alley":[Vector3(-793.22,9.1,7019.26),Vector3(-789.74,9.1,7031.18),59,true],
	"TheCrane":[Vector3(-1007,9.31,7062.1),Vector3(-986.7,8.5,7070.23),56,true],
	"Goods":[Vector3(-1071,9.27,7051.57),Vector3(-1078,8.6,7029),53,true],
	"TerraceOverview":[Vector3(-728.62,73,7142),Vector3(-786.58,4.8,7042.84),46],
	"Terrace":[Vector3(-1043,67,7122),Vector3(-971,4,7027),49],
	"Scout":[Vector3(-1100,112,6926),Vector3(-921,2,7228),50],
	"Hatters":[Vector3(-1005,9.2,7063),Vector3(-961,9.75,7058),57,true],
	"DeadEnd":[Vector3(-942,9.2,7034),Vector3(-942,9.8,7072),56,true],
	"Wholesalers":[Vector3(-1071,9.2,7073),Vector3(-1075,10.4,7033),54,true],
	"Upper":[Vector3(-1058,2.9,7156),Vector3(-1095,3.22,7166),56,true],
	"School":[Vector3(-754,9.2,7066),Vector3(-792,9.5,7058),54,true],
	"Pioneer":[Vector3(-1177.65,-2.1,7510),Vector3(-1154,-1.,7501.5),55],
	"PioneerEast":[Vector3(-1144.7,-2.3,7508.3),Vector3(-1164.55,-2.05,7502.6),53],
	"FrontStreet":[Vector3(-1181,16,7530),Vector3(-1141,-1.,7491),51],
	"Ticket":[Vector3(-1057.7,-4.1,7510),Vector3(-1041,-2.,7501),53],
	"CafeCrossing":[Vector3(-1131,-2.,7510),Vector3(-1161,0.,7504),54],
	"BackStreet":[Vector3(-1168,-2,7509.5),Vector3(-1114,-1.3,7507),52],
	"Cleaners":[Vector3(-999,-4.,7379.05),Vector3(-993.7,-2.8,7364),58],
	"Garza":[Vector3(-990.6,-4.2,7419),Vector3(-970.3,-2.5,7396),54],
	"BreadLine":[Vector3(-947.6,-4.2,7409.05),Vector3(-951.28,-2.65,7386),59],
	"RailHotel":[Vector3(-921.2,-4.,7332.6),Vector3(-949,-1.7,7326),58],
	"Calle":[Vector3(-964,15,7440),Vector3(-976,1.5,7372),48],
	"Landing":[Vector3(-976,-4.9,7395.7),Vector3(-972.4,-3.1,7362),54],
	"TinRoofs":[Vector3(-1008,35,7421),Vector3(-995,-1,7329),57],
	"Downtown":[Vector3(-899,61,7486),Vector3(-955,6,7307),48],
	"Crossings":[Vector3(-1054,158,7728),Vector3(-916,12,7373),49],
	"South-skyline":[Vector3(-813,92,7658),Vector3(-902,5,7367),38],
	"River-Walk-north":[Vector3(-963,11,7410),Vector3(-974,-2,7360),46],
	"River-Walk-overlook":[Vector3(-951,24,7424),Vector3(-975,1,7354),51],
	"Mission-courtyard":[Vector3(-757,22,7577),Vector3(-771,0,7527),46],
	"Intake":[Vector3(-773,18,7600),Vector3(-771,-2,7536),53],
	"Gate":[Vector3(-771,-1.9,7573.5),Vector3(-771,-.2,7527),50],
	"Reception":[Vector3(-768.4,-2,7566.8),Vector3(-766.9,-3,7563),54],
	"Orchard":[Vector3(-706,16,7573),Vector3(-747,-4,7537),47],
	"Garden":[Vector3(-738.6,-1.9,7557),Vector3(-739,-3,7536),53],
	"Refuge":[Vector3(-791,-1.9,7579),Vector3(-779,-3,7560),56],
	"Porter":[Vector3(-1029.5,-4.5,7253.9),Vector3(-1029,-5.7,7245),56],
	"Receiving":[Vector3(-1110,-4.,7276.8),Vector3(-1111,-5.5,7270.4),57],
	"Market":[Vector3(-1071,-4.4,7298),Vector3(-1112,-3.2,7270),53],
	"Food":[Vector3(-1002,-4.5,7377),Vector3(-1003.75,-5.69,7371),58],
	"Diner":[Vector3(-1144,-2.3,7434),Vector3(-1155,-2.7,7414),56],
	"RiverRoad":[Vector3(-920,-4.4,7419),Vector3(-922,-4.7,7366),60],
	"Siding":[Vector3(-1003,32,7319),Vector3(-1034,0,7241),47],
	"Railhead":[Vector3(-1031.7,-4.3,7287),Vector3(-1027,-4.9,7253),56],
	"Loop":[Vector3(-1165,37,7364),Vector3(-1066,13,7496),52],
	"Crater":[Vector3(-939,67,7254),Vector3(-922,3,7130),45],
	"Drop":[Vector3(-870,23,7167),Vector3(-911,4,7240),45],
	"Theater":[Vector3(-766,-4,7302),Vector3(-768,-1,7278),57],
	"Names":[Vector3(-769,-4.3,7291),Vector3(-771.2,-5.38,7284.86),52],
	"Travis":[Vector3(-765,-4.2,7364),Vector3(-766,-5,7336),60],
	"Stack":[Vector3(-823,96,7643),Vector3(-894,18,7367),55],
	"Interchange":[Vector3(-1090,81,7551),Vector3(-885,10,7407),47],
	"Approach":[Vector3(-1221,27,7473),Vector3(-958,12,7426),39],
	"Band":[Vector3(-1192,66,7539),Vector3(-920,4,7339),44],
	"East":[Vector3(-515,103,7510),Vector3(-816,12,7337),46],
	"Wreck":[Vector3(-691,21,7291),Vector3(-663,0,7231),55],
	"Rescue":[Vector3(-657,-3.4,7270),Vector3(-666,-2,7250),61],
	"Medic":[Vector3(-680,-3.2,7286.5),Vector3(-683,-4.4,7291),55],
	"GasBay":[Vector3(-704,-2,7519.8),Vector3(-711,-3.1,7520),59],
	"Court":[Vector3(-1181,-2,7509),Vector3(-1079,1,7510),55],
	"Pocket":[Vector3(-1017,36,7586),Vector3(-1065,6,7522),51],
	"Causeway":[Vector3(-978,9.95,7449),Vector3(-867,11,7448),52],
	"Underpass":[Vector3(-979,-4.5,7447),Vector3(-944,-5.9,7447),55],
	"NightStop":[Vector3(-965.5,-4.5,7445.7),Vector3(-961,-5.87,7452),58],
	"Waybill":[Vector3(-973.5,-4.5,7445.3),Vector3(-971.25,-5.55,7439.9),51],
	"Boarding":[Vector3(-940,-4,7467),Vector3(-958,-5.75,7468),58],
	"Post":[Vector3(-1082,-4.6,7509),Vector3(-1048,-4,7506),56],
	"FromNorth":[Vector3(-910,80,6984),Vector3(-919,6,7284),46],
	"AboveWalk":[Vector3(-1066,96,7554),Vector3(-929,6,7372),43],
	"ThreeCuts":[Vector3(-872,124,7499),Vector3(-943,20,7154),46]
}
var world
var game
var camera: Camera3D
var loader
var folder: String
var results := {}


func _initialize() -> void:
	run.call_deferred()


func run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.is_empty() or not args[0].is_absolute_path() or DisplayServer.get_name()=="headless":
		printerr("Use a renderer and specify an absolute output directory followed by shot names")
		quit(1)
		return
	folder = args[0]
	if DirAccess.make_dir_recursive_absolute(folder)!=OK:
		quit(1)
		return
	var base := ProjectSettings.globalize_path("res://")
	loader = load(base.path_join("../tools/capture_load.gd").simplify_path())
	RenderingServer.render_loop_enabled = false
	var zone = load("res://main.tscn").instantiate()
	root.add_child(zone)
	zone.garden.apply_quality(false)
	game = zone.get_node("Game")
	world = game.corridor
	game.hud.hide()
	game.news.hide()
	game.player.process_mode = Node.PROCESS_MODE_DISABLED
	game.player.get_node("Eyes/WeaponView").hide()
	world.set_physics_process(false)
	camera = Camera3D.new()
	root.add_child(camera)
	camera.make_current()
	var names := Array(args).slice(1) if args.size()>1 else VIEWS.keys()
	for id: String in names:
		if not VIEWS.has(id) or not await photograph(id,VIEWS[id]):
			printerr("Capture failed ",id)
			quit(1)
			return
	var file := FileAccess.open(folder.path_join("metrics.json"),FileAccess.WRITE)
	file.store_string(JSON.stringify(results,"  "))
	file.close()
	RenderingServer.render_loop_enabled = false
	zone.queue_free()
	await process_frame
	camera.queue_free()
	preload("res://world/south/stock.gd").stock.clear()
	preload("res://world/south/temple.gd").shapes.clear()
	await process_frame
	print("Saved ",names.size()," San Antonio views")
	quit()


func load_street(eye: Vector3) -> bool:
	camera.position = game.town.to_global(eye)
	game.player.position = camera.position
	world.refresh(camera.position)
	if not loader.settle(world):
		return false
	world.terrain.collision_target = camera
	var street: Node3D = world.sectors.loaded.get("river_walk")
	return street!=null and street.has_node("SanAntonio") and world.relief.antone


func photograph(id: String,pose: Array) -> bool:
	RenderingServer.render_loop_enabled = false
	camera.fov = pose[2]
	if not load_street(pose[0]):
		return false
	world.director.update(camera.position,5.)
	await physics_frame
	await physics_frame
	if pose[0].y<2. or pose.size()>3 and pose[3]:
		var floor_hit: Dictionary = game.ray(camera.position,camera.position-Vector3.UP*6,
			[game.player.get_rid()])
		if not floor_hit:
			return false
		camera.position = floor_hit.position+Vector3.UP*1.65
		print(id," eye ",camera.position," over ",floor_hit.collider.name)
	camera.look_at(game.town.to_global(pose[1]))
	game.player.position = camera.position
	RenderingServer.render_loop_enabled = true
	for i in 6:
		await process_frame
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	var cost := counters()
	results[id] = cost
	print(id," ",cost)
	return img.save_png(folder.path_join(id+".png"))==OK


func counters() -> Dictionary:
	return {"eye":[camera.position.x,camera.position.y,camera.position.z],
		"draws":RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
		"primitives":RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME),
		"geometry":root.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE,Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME),
		"shadow":root.get_render_info(Viewport.RENDER_INFO_TYPE_SHADOW,Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME),
		"video_bytes":RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED)}
