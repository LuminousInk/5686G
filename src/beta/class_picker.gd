extends Control
# Choose a player identity before the opening. The quest ledger persists the selected ID.
signal chosen(id: String)
signal backed
const IDS := ["class_white_assaultron","class_armored_vault_dweller"]
const LABELS := ["White Assaultron","Armored Vault Dweller"]
const STARTER := preload("res://beta/class_starter.gd")
const INK := Color("10191b")
const GOLD := Color("ffca72")
const HEADER_RESERVE := 52.0
const MILK := Color("f8efd8")
const FACE := preload("res://addons/phantom_camera/fonts/Nunito-Black.ttf")
var selected := -1
var pointer_owner := -1
var pressed := -1
var last_touch := -1000
var previews := {}

func setup() -> void:
 name = "ClassPicker"
 mouse_filter = Control.MOUSE_FILTER_IGNORE
 process_mode = Node.PROCESS_MODE_ALWAYS
 set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
 hide()

func open() -> void:
 selected = -1
 pointer_owner = -1
 pressed = -1
 show()
 queue_redraw()

# Optional exact approved source portrait, supplied by the owner-only loader.
# Never invent a preview or resolve arbitrary external assets.
func set_preview(id: String, image: Texture2D) -> void:
 if id in IDS and is_instance_valid(image):
  previews[id] = image
  queue_redraw()

func rects() -> Array:
 var margin := maxf(12,minf(size.x,size.y)*.04)
 var top := HEADER_RESERVE+maxf(78,size.y*.14)
 var bottom := maxf(54,size.y*.13)
 var height := maxf(50,size.y-top-bottom-margin*2)
 var area := Rect2(Vector2(margin,top),Vector2(size.x-margin*2,height))
 var cards := []
 if size.x<size.y:
  var h := (area.size.y-margin)*.5
  cards = [Rect2(area.position,Vector2(area.size.x,h)),Rect2(area.position+Vector2(0,h+margin),Vector2(area.size.x,h))]
 else:
  var w := (area.size.x-margin)*.5
  cards = [Rect2(area.position,Vector2(w,area.size.y)),Rect2(area.position+Vector2(w+margin,0),Vector2(w,area.size.y))]
 var footer := size.y-bottom+margin*.35
 var width := (size.x-margin*3)*.5
 var button := maxf(44,bottom-margin*.7)
 cards.append(Rect2(Vector2(margin,footer),Vector2(width,button)))
 cards.append(Rect2(Vector2(margin*2+width,footer),Vector2(width,button)))
 return cards

func line(text: String,r: Rect2,points: int,ink: Color) -> void:
 draw_string(FACE,r.position+Vector2(0,r.size.y*.5+points*.35),text,HORIZONTAL_ALIGNMENT_CENTER,r.size.x,points,ink)

func _draw() -> void:
 draw_rect(Rect2(Vector2.ZERO,size),INK)
 var cards := rects()
 var points := clampi(int(minf(size.x,size.y)*.046),14,26)
 line("CHOOSE YOUR CLASS",Rect2(Vector2(0,HEADER_RESERVE+5),Vector2(size.x,40)),points+4,GOLD)
 line("Select a class, then continue.",Rect2(Vector2(0,HEADER_RESERVE+43),Vector2(size.x,27)),points,MILK)
 for i in 2:
  var r: Rect2 = cards[i]
  draw_rect(r,Color("293839") if selected==i else Color("1b292a"))
  draw_rect(r,GOLD if selected==i else Color("536364"),false,3 if selected==i else 1)
  var title := Rect2(r.position+Vector2(4,3),Vector2(r.size.x-8,38))
  line(LABELS[i],title,points,GOLD if selected==i else MILK)
  var inner := Rect2(r.position+Vector2(10,44),r.size-Vector2(20,77))
  if previews.has(IDS[i]):
   var portrait: Texture2D = previews[IDS[i]]
   var extent := portrait.get_size()
   var scale_factor := minf(inner.size.x/extent.x,inner.size.y/extent.y)
   var fitted := extent*scale_factor
   draw_texture_rect(portrait,Rect2(inner.get_center()-fitted*.5,fitted),false)
  else:
   line("Preview not installed",inner,maxi(12,points-2),MILK)
  line(STARTER.PROFILES[IDS[i]].summary,Rect2(Vector2(r.position.x,r.end.y-31),Vector2(r.size.x,27)),maxi(12,points-2),GOLD if selected==i else MILK)
 for i in range(2,4):
  var r: Rect2 = cards[i]
  draw_rect(r,GOLD if i==2 or selected>=0 else Color("536364"))
  line("BACK" if i==2 else "CONTINUE",r,points,INK)

func at(point: Vector2) -> int:
 var cards := rects()
 for i in cards.size():
  if cards[i].has_point(point):
   return i
 return -1

func act(index: int) -> void:
 match index:
  0,1:
   selected=index
   queue_redraw()
  2:
   hide()
   backed.emit()
  3:
   if selected>=0:
    hide()
    chosen.emit(IDS[selected])

func suppress_mouse(event: InputEvent) -> bool:
 return event is InputEventMouseButton and Time.get_ticks_msec()-last_touch<300

# One pointer owns a press until actual release. Ignore the mouse copy of a touch.
func handle(event: InputEvent) -> bool:
 if not visible:
  return suppress_mouse(event)
 if event is InputEventScreenTouch:
  last_touch=Time.get_ticks_msec()
  var point: Vector2 = get_global_transform_with_canvas().affine_inverse()*event.position
  if event.pressed and not event.canceled and pointer_owner<0:
   pointer_owner=event.index
   pressed=at(point)
  elif event.index==pointer_owner and (not event.pressed or event.canceled):
   var choice:=pressed
   pointer_owner=-1
   pressed=-1
   if not event.canceled and choice==at(point):
    act(choice)
 elif event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT and not suppress_mouse(event):
  if event.pressed:
   pressed=at(get_global_transform_with_canvas().affine_inverse()*event.position)
  else:
   var choice:=pressed
   pressed=-1
   if choice==at(get_global_transform_with_canvas().affine_inverse()*event.position):
    act(choice)
 elif event is InputEventKey and event.pressed and not event.echo:
  match event.physical_keycode:
   KEY_ESCAPE: act(2)
   KEY_LEFT,KEY_UP: act(0)
   KEY_RIGHT,KEY_DOWN: act(1)
   KEY_ENTER,KEY_KP_ENTER: act(3)
 return true
