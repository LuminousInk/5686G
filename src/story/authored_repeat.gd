extends RefCounted
# Periodic display only. Native key/sample time can be represented as float32.
# A half-open phase must never round onto the nonloop clip's final endpoint.
static func clock(t:float,length:float)->float:
 var phase:=fposmod(t,length)
 if length-phase<=length*0.00000012:
  var native:=PackedFloat32Array([phase,length])
  if native[0]>=native[1]:return 0.
 return phase

static func pose(ap:AnimationPlayer,clip:String,t:float)->void:
 if ap.current_animation!=clip or not ap.is_playing():ap.play(clip)
 ap.seek(t,true);ap.advance(0.)
