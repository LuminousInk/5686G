extends RefCounted
# Exact originally owner-approved exported static Scarlet. No raw reconstruction.
# Only eight original imported members, never the historical entire game pack.
const RAW: String = "res://assets/archive/LS-C7D93B1BA2.glb"
const PACK: String = "res://owner_preview/scarlet/ScarletR024-exact.pck"
const PACK_SHA: String = "e1f1c15737867f43ad31de8c76134d7add9c8b762f1185eb9ed76a5efae81b36"
const MEMBER_SHA := {
 "res://.godot/imported/LS-C7D93B1BA2.glb-44daafcf4d89fc1fe377f69db1e8bf94.scn":"4855ab0f720aeb296a183ad2793e265d893b86be75355f8c813ac9eeb25c541a",
 "res://.godot/imported/LS-C7D93B1BA2_0.png-930439df1ab144b94f357f4edda75cfb.ctex":"978d2c150f48e83113d20349dd7051e4339ba76406b47fdaaea084023f96ce7e",
 "res://.godot/imported/LS-C7D93B1BA2_1.png-3ad5649914d39ef516fb8edc0065dfcb.ctex":"0d0fd41a0b6d815fdebddbd5d38ed53533dee44aa1cdd5f1e0b9f5c684697032",
 "res://.godot/imported/LS-C7D93B1BA2_2.png-521ab7f94f6da7f853052bcc48ce3bc2.ctex":"20bad3e9e8c2f348951d137eff2b3f317f3ba556a88d7bfbc5fa8f39ce40ccd5",
 "res://assets/archive/LS-C7D93B1BA2.glb.import":"b44e4ee66d70895f0f21d6d417756f83f6b334e8d8211773b68d42df38e24966",
 "res://assets/archive/LS-C7D93B1BA2_0.png.import":"4b2fc0941e9e91634a66acd2b0d1f3b9cf9a9d05bdfed8710f69cd46b7814d26",
 "res://assets/archive/LS-C7D93B1BA2_1.png.import":"2a5d6fa8e3bacd89e2a00ca4e392a633d17e4be1b6928c406dfc62c98171c02e",
 "res://assets/archive/LS-C7D93B1BA2_2.png.import":"5def52ff7a2caa126505d8f6eb7ef4d61294a2d2d0123bc8e980a81470114593",
}
const TEXTURES := {
 "uid://dgrch5mv1l6lv":"res://assets/archive/LS-C7D93B1BA2_0.png",
 "uid://c1w3t0sqawo4d":"res://assets/archive/LS-C7D93B1BA2_1.png",
 "uid://cdtcwtrmc4pdk":"res://assets/archive/LS-C7D93B1BA2_2.png",
}
static var checked:=false
static var loaded:=false
static var textures:Array[Texture2D]=[]

static func requested()->bool:
 # The private source checkout may be graphical or headless. In both cases
 # require the same explicit opt-in used by the other exact owner packs.
 return (OS.has_feature("owner_preview") and OS.has_feature("owner_scarlet_r024")) or (OS.has_feature("editor") and OS.get_environment("LONESTAR_PRIVATE_SCARLET_R024")=="1")

static func prepare()->bool:
 if checked:return loaded
 checked=true
 # Current prepared raw-source resolver gate remains authoritative. A wrong
 # visible raw cannot be bypassed by the historical imported source.
 if FileAccess.file_exists(RAW):return false
 var exported:bool=OS.has_feature("owner_preview") and OS.has_feature("owner_scarlet_r024")
 if not requested():return false
 var resident:=true
 for member:String in MEMBER_SHA:
  if not FileAccess.file_exists(member):resident=false
  elif FileAccess.get_sha256(member)!=MEMBER_SHA[member]:return false
 # Every existing UID must either be absent or already resolve to this exact
 # original texture path. Never overwrite a different owner's UID.
 for key:String in TEXTURES:
  var id:=ResourceUID.text_to_id(key)
  if id==ResourceUID.INVALID_ID or (ResourceUID.has_id(id) and ResourceUID.get_id_path(id)!=TEXTURES[key]):return false
 if not resident:
  var path:String=PACK if exported else OS.get_environment("LONESTAR_PRIVATE_SCARLET_R024_PACK")
  if path.is_empty():path=PACK
  if path.is_empty() or not FileAccess.file_exists(path) or FileAccess.get_sha256(path)!=PACK_SHA or not ProjectSettings.load_resource_pack(path,false):return false
 for member:String in MEMBER_SHA:
  if not FileAccess.file_exists(member) or FileAccess.get_sha256(member)!=MEMBER_SHA[member]:return false
 for key:String in TEXTURES:
  var id:=ResourceUID.text_to_id(key)
  var path:String=TEXTURES[key]
  if ResourceUID.has_id(id) and ResourceUID.get_id_path(id)!=path:return false
  if not ResourceUID.has_id(id):ResourceUID.add_id(id,path)
  var tex:=ResourceLoader.load(path) as Texture2D
  if not tex or tex.get_width()!=1024 or tex.get_height()!=1024:return false
  textures.append(tex)
 loaded=not FileAccess.file_exists(RAW) and ResourceLoader.exists(RAW,"PackedScene")
 print("PRIVATE_SCARLET_R024_SOURCE ", "PASS" if loaded else "HOLD")
 return loaded
