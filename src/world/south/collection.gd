extends RefCounted

# Owner Drive intake, keyed by original UID and the zero-based gallery slot.
# Only imported mesh resources and their textures are used. Keep them private.
const PIECES := {
	"lab":["lone_kit/49/model","c5b0d9196de34c2881c8c225cfb14a92"],
	"stim":["lone_kit/76/model","97eff543ac9f41569ab280a6ebb8ee11"],
	"saloon":["lone_kit/41/model","bcfc05da3d1e40b7a2aae366d960a2f1"],
	"bus":["lone_kit/38/model","77980b9e18b743afa74566ae442ed9d8"],
	"wreck":["lone_kit/46/model","2d9974c64d74454e9b3d8107fc715ea9"],
	"highwayman":["lone_kit/44/model","1ce01ad4b09d4c59babc4a411e3c0065"],
	"bike":["lone_kit/45/model","b93e669f04bc45679d32a905205dc11c"],
	"service":["lone_kit/50/model","42a0d82b9e544470b9dc290bb17410ad"],
	"diner":["lone_kit/53/model","8856e6db09164918aaa106508c14a1ae"],
	"rig":["lone_kit/56/model","3d284b90dbb84ef1a570450590e82ced"],
	"bench":["lone_kit/58/model","4f506ef3fb814dd9b980837e29f8602b"],
	"cell":["lone_kit/63/model","3555a019e10f4670968ab7d606a6ec30"],
	"terminal":["lone_kit/66/model","7c04ad7d1b2649b5a4b24fc20b7c714b"],
	"grape":["lone_kit/70/model","291218def83545138031c5378863cec3"],
	"case":["lone_kit/71/model","63eff560f5fb43f097dc4e7184759f41"],
	"soda":["lone_kit/72/model","17cd007c38824321b184c763b1eec4e2"],
	"corvega":["lone_kit/39/model","dd17bbb7de294380900f11c2408d164a",["Object001_Material #70_0","Object002_Material #69_0"]],
	"coupe":["lone_kit/42/model","fa600041decf4d47ab5c8e4c36e82284",["default2_Material #226_0","default002_Material #225_0","default_Material #227_0","default003_Material #227_0"]],
	"board":["lone_kit/48/model","6d013ddc5438491daa43e46b5bde7a8d",["Object_4","Object_5","Object_7","Object_9"]],
	"sign":["lone_kit/48/model","6d013ddc5438491daa43e46b5bde7a8d",["Object_11","Object_12","Object_14","Object_16"]],
	"stand":["lone_kit/51/model","dbb1a40053034a8a9057f0fd3952578a",["Object_22"]],
	"cup":["lone_kit/51/model","dbb1a40053034a8a9057f0fd3952578a",["Object_28"]],
	"chair":["lone_kit/51/model","dbb1a40053034a8a9057f0fd3952578a",["Object_30"]],
	"radio":["lone_kit/51/model","dbb1a40053034a8a9057f0fd3952578a",["Object_32"]],
	"foot":["lone_kit/51/model","dbb1a40053034a8a9057f0fd3952578a",["Object_34"]],
	"blue":["lone_kit/54/model","6c396728f9bf47b481d1beaf943e7e08",["BlueBarrel_LOD2_AssetMap_MAT_0"]],
	"red":["lone_kit/54/model","6c396728f9bf47b481d1beaf943e7e08",["RedBarrel_LOD2_AssetMap_MAT_0"]],
	"wire":["lone_kit/54/model","6c396728f9bf47b481d1beaf943e7e08",["BarbedFence_LOD2_AssetMap_MAT_0"]],
	"panel":["lone_kit/54/model","6c396728f9bf47b481d1beaf943e7e08",["Corregated_Fence1_AssetMap_MAT_0"]],
	"shed":["lone_kit/54/model","6c396728f9bf47b481d1beaf943e7e08",["Shed1_AssetMap_MAT_0"]],
	"tyre":["lone_kit/54/model","6c396728f9bf47b481d1beaf943e7e08",["Tyre_LOD2_AssetMap_MAT_0"]]
}
