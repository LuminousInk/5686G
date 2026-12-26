#!/usr/bin/env python3
"""Metric placement checks for exact foundation-format zone JSON, offline only."""
import argparse
import json
import re
import sys
from copy import deepcopy
from decimal import Decimal as D, getcontext
from pathlib import Path

getcontext().prec = 50
SNAP, STEP = D(".02"), D(".35")
RADIUS, HEIGHT = D(".32"), D("1.8")  # exact existing controller collider
BREACH_R, BREACH_HEIGHT = D(".22"), D("1.8")  # circumscribes existing 0.3m square
POLICIES = {
    "roundhouse_greybox": ("DepotYard", ("Step",)),
    "i20_corridor": ("CorridorGround", ("I20Asphalt", "InspectionPadStep")),
    "palo_pinto_ranch": ("RanchGround", ("RanchPorchStep",)),
}
# Original structure contacts: passive roofs/rim/lintel touch grounded wall sides.
LEGACY_ATTACH = {
    "NorthRoof": ("NorthWall",), "SouthRoof": ("SouthWall",),
    "WestRim": ("WestWall",), "EastRim": ("EastNorth", "EastSouth"),
    "GateLintel": ("EastNorth", "EastSouth"),
}
ROOT_KEYS = {"player","boxes","ticket","breach","sun","amber"}
COLOR = re.compile(r"#[0-9a-fA-F]{6}\Z")
NAME = re.compile(r"[A-Z][A-Za-z0-9]*\Z")

class InvalidLayout(ValueError):
    pass

def check(ok, msg):
    if not ok:
        raise InvalidLayout(msg)

def unique(pairs):
    out={}
    for k,v in pairs:
        check(k not in out,f"duplicate JSON key {k}");out[k]=v
    return out

def bad_constant(token):
    raise InvalidLayout(f"nonfinite JSON literal {token}")

def decode(txt):
    check(len(txt)<=1000000,"oversized JSON")
    try:
        return json.loads(txt,parse_float=D,object_pairs_hook=unique,parse_constant=bad_constant)
    except (ValueError,RecursionError,ArithmeticError) as e:
        raise InvalidLayout(str(e)) from e

def read(path):
    with path.open(encoding="utf-8") as f:
        return decode(f.read(1000001))

def number(x,label):
    check(type(x) in (int,D),f"{label}: numeric required (not bool/string)")
    x=D(x)
    check(x.is_finite() and x.copy_abs()<=D("1000000"),f"{label}: nonfinite or unbounded")
    check(x.as_tuple().exponent>=-9 and len(x.as_tuple().digits)<=16,f"{label}: precision bound")
    return x

def vec(v,label):
    check(type(v) is list and len(v)==3,f"{label}: vec3 required")
    return tuple(number(x,label) for x in v)

def fields(x,names,label):
    check(type(x) is dict and set(x)==set(names.split()),f"{label}: unexpected fields")

def color(x,label):
    check(type(x) is str and bool(COLOR.fullmatch(x)),f"{label}: RGB color required")

def bounds(spec,label):
    fields(spec,"position size color",label);color(spec["color"],label)
    p=vec(spec["position"],label);size=vec(spec["size"],label)
    check(all(x>0 for x in size),f"{label}: positive dimensions required")
    return tuple(p[i]-size[i]/2 for i in range(3)),tuple(p[i]+size[i]/2 for i in range(3))

def overlap(a,b,axis):
    return min(a[1][axis],b[1][axis])-max(a[0][axis],b[0][axis])

def contains_xz(outer,inner):
    return all(outer[0][i]<=inner[0][i] and outer[1][i]>=inner[1][i] for i in (0,2))

def top_contacts(a,b):
    return abs(a[0][1]-b[1][1])<=SNAP and all(overlap(a,b,i)>0 for i in (0,2))

def side_contacts(a,b):
    return overlap(a,b,1)>0 and any(
        min(abs(a[0][i]-b[1][i]),abs(a[1][i]-b[0][i]))<=SNAP
        and overlap(a,b,2-i)>0 for i in (0,2)
    )

def center_in_support_span(a,supports):
    for i in (0,2):
        mid=(a[0][i]+a[1][i])/2
        if not min(s[0][i] for s in supports)<=mid<=max(s[1][i] for s in supports):
            return False
    return True

def footbox(x,y,z,r,h):
    return (x-r,y,z-r),(x+r,y+h,z+r)

def body_clear(box,boxes,exclude):
    # Conservative swept AABB around actual cylinder, ignoring mere floor contact.
    return not any(n not in exclude and all(overlap(box,b,i)>0 for i in (0,1,2))
                   for n,b in boxes.items())

def floor_at(box,boxes):
    candidates=[(b[1][1],n) for n,b in boxes.items()
                if contains_xz(b,box) and b[1][1]<=box[0][1]+SNAP]
    check(candidates,"no full footprint supporting surface")
    return max(candidates)

def step_clear(name,supports,boxes):
    b=boxes[name]; tops=[boxes[s][1][1] for s in supports]
    base=max(tops); rise=b[1][1]-base
    check(D(0)<rise<=STEP,f"{name}: designated step rise {rise} exceeds 0.35m")
    x,z=[(b[0][i]+b[1][i])/2 for i in (0,2)]
    top=b[1][1]
    clear=False
    # Continuous conservative body corridor across either pair of opposite edges.
    for i,mid,other in [(0,x,z),(2,z,x)]:
        gap=RADIUS+D(".05")
        points=[b[0][i]-gap,b[1][i]+gap]
        ends=[(p,base,other) if i==0 else (other,base,p) for p in points]
        try:
            for xx,yy,zz in ends:
                f=footbox(xx,yy,zz,RADIUS,HEIGHT)
                floor,_=floor_at(f,boxes)
                check(abs(floor-base)<=SNAP,"approach not level")
                check(body_clear(f,boxes,{name}),"approach blocked")
            step_point=footbox(x,top,z,RADIUS,HEIGHT)
            check(contains_xz(b,step_point),"step top too narrow")
            check(body_clear(step_point,boxes,{name}),"step top blocked")
            f1,f2=(footbox(*p,RADIUS,HEIGHT) for p in ends)
            sweep=(tuple(min(f1[0][j],f2[0][j]) for j in range(3)),
                   tuple(max(f1[1][j],f2[1][j],top+HEIGHT if j==1 else f1[1][j])
                         for j in range(3)))
            check(body_clear(sweep,boxes,{name}),"swept step traversal blocked")
            clear=True;break
        except InvalidLayout:
            continue
    check(clear,f"{name}: no clear opposite-side step corridor")
    return str(rise)

def validate(zone,key):
    check(key in POLICIES,f"{key}: explicit zone metric policy missing")
    fields(zone,"player boxes ticket breach sun amber",key)
    grade,steps=POLICIES[key]
    check(type(zone["boxes"]) is dict and 0<len(zone["boxes"])<=512,f"{key}: invalid boxes")
    boxes={}
    for name,spec in zone["boxes"].items():
        check(type(name) is str and bool(NAME.fullmatch(name)),f"{key}: invalid box name")
        boxes[name]=bounds(spec,name)
    check(grade in boxes and all(n in boxes for n in steps),f"{key}: missing grade or step")
    ground=boxes[grade]
    check(ground[0][1]<0 and ground[1][1]==0,f"{grade}: ground datum must top at 0m")
    for name,b in boxes.items():
        check(contains_xz(ground,b),f"{name}: outside grade bounds")
    # Every solid must be in a grounded support chain; unsupported cycles fail.
    anchored={grade:()}
    unresolved=set(boxes)-set(anchored)
    while unresolved:
        added=[]
        for name in sorted(unresolved):
            b=boxes[name]
            supports=[n for n in sorted(anchored) if top_contacts(b,boxes[n])]
            if supports and center_in_support_span(b,[boxes[n] for n in supports]):
                anchored[name]=tuple(supports);added.append(name);continue
            # Only the original Roundhouse is allowed these named side contacts.
            if key=="roundhouse_greybox" and name in LEGACY_ATTACH:
                contacts=LEGACY_ATTACH[name]
                if all(n in anchored and side_contacts(b,boxes[n]) for n in contacts):
                    anchored[name]=contacts;added.append(name)
        check(added,f"{key}: unsupported solids / snap > 0.02m: {sorted(unresolved)}")
        unresolved.difference_update(added)
    fields(zone["ticket"],"position height radius color","ticket")
    t=zone["ticket"];color(t["color"],"ticket")
    tx,ty,tz=vec(t["position"],"ticket")
    tr,th=number(t["radius"],"ticket.radius"),number(t["height"],"ticket.height")
    check(tr>0 and th>=2*tr,"ticket: invalid capsule dimensions")
    px,py,pz=vec(zone["player"],"player");bx,by,bz=vec(zone["breach"],"breach")
    positions=(("player",px,py,pz,RADIUS,HEIGHT),("ticket",tx,ty-th/2,tz,tr,th),
               ("breach",bx,by,bz,BREACH_R,BREACH_HEIGHT))
    legacy_ticket=False
    for name,x,y,z,r,h in positions:
        footprint=footbox(x,y,z,r,h)
        floor,support=floor_at(footprint,boxes)
        # Original immutable authored ticket is a floating collectible, not a new spawn.
        legacy=(key=="roundhouse_greybox" and name=="ticket" and
                (tx,ty,tz,tr,th)==(D(3),D("1.05"),D(4),D(".45"),D("1.5"))
                and floor==D(0) and support==grade)
        check(abs(y-floor)<=SNAP or legacy,f"{name}: ground snap exceeds 0.02m")
        legacy_ticket|=legacy
        check(body_clear(footprint,boxes,{support}),f"{name}: placed body intersects solid")
    for i,(name,x,y,z,r,h) in enumerate(positions):
        for other,xx,yy,zz,rr,hh in positions[i+1:]:
            check((x-xx)**2+(z-zz)**2>(r+rr)**2,f"{name}/{other}: spawn footprints overlap")
    fields(zone["sun"],"rotation energy color","sun");vec(zone["sun"]["rotation"],"sun")
    fields(zone["amber"],"position energy range color","amber")
    lx,ly,lz=vec(zone["amber"]["position"],"amber")
    check(contains_xz(ground,footbox(lx,ly,lz,D(0),D(0))) and ly>=0,"amber: emitter outside zone")
    for light in ("sun","amber"):
        check(number(zone[light]["energy"],light)>0,f"{light}: nonpositive energy")
        color(zone[light]["color"],light)
    check(number(zone["amber"]["range"],"amber")>0,"amber: nonpositive range")
    rises={name:step_clear(name,anchored[name],boxes) for name in steps}
    return {"zone":key,"grounded_boxes":len(anchored),"placement_markers":len(positions),
            "light_emitters_checked":2,"designated_step_rise_m":rises,
            "legacy_roundhouse_floating_ticket_preserved":legacy_ticket}

def self_test(zones):
    original,i20,ranch=[zones[k] for k in POLICIES]
    tests=[]
    def bad(label,key,base,fn,expected):
        q=deepcopy(base);fn(q);tests.append((label,key,q,expected))
    bad("float box","i20_corridor",i20,lambda q:q["boxes"]["RoadsideSalvageCrate"]["position"].__setitem__(1,D(".48")),"unsupported")
    bad("float above cutoff","i20_corridor",i20,lambda q:q["boxes"]["RoadsideSalvageCrate"]["position"].__setitem__(1,D(".4700001")),"unsupported")
    bad("unsupported deck","i20_corridor",i20,lambda q:q["boxes"]["OverpassDeck"]["position"].__setitem__(1,D("4.5")),"unsupported")
    bad("excess step","i20_corridor",i20,lambda q:q["boxes"]["InspectionPadStep"].update(position=[9,D(".18"),20],size=[5,D(".36"),4]),"step rise")
    bad("floating player","palo_pinto_ranch",ranch,lambda q:q["player"].__setitem__(1,D(".0200001")),"ground snap")
    bad("float new ticket","palo_pinto_ranch",ranch,lambda q:q["ticket"]["position"].__setitem__(1,D(".80")),"ground snap")
    bad("overlap ticket","i20_corridor",i20,lambda q:q["ticket"].update(position=[-48,D(".75"),15]),"overlap")
    bad("spawn inside wreck","i20_corridor",i20,lambda q:q.update(player=[-33,D(".02"),12]),"intersects solid")
    bad("wrong radius","i20_corridor",i20,lambda q:q["ticket"].update(radius=D(".8")),"capsule")
    bad("legacy ticket changed","roundhouse_greybox",original,lambda q:q["ticket"]["position"].__setitem__(1,D("1.051")),"ground snap")
    bad("detached legacy roof","roundhouse_greybox",original,lambda q:q["boxes"]["NorthRoof"]["position"].__setitem__(2,D("-7.9")),"unsupported")
    bad("nonfinite","i20_corridor",i20,lambda q:q["player"].__setitem__(0,D("NaN")),"nonfinite")
    bad("boolean","i20_corridor",i20,lambda q:q["player"].__setitem__(0,True),"numeric")
    bad("unknown field","i20_corridor",i20,lambda q:q.update(extra=1),"unexpected fields")
    bad("inverted box","i20_corridor",i20,lambda q:q["boxes"]["OverpassDeck"]["size"].__setitem__(0,-1),"positive dimensions")
    bad("blocked step","i20_corridor",i20,lambda q:q["boxes"].update(BlockStep={"position":[9,D(".85"),20],"size":[5,1,4],"color":"#ffffff"}),"step corridor")
    for label,key,q,expected in tests:
        try:validate(q,key)
        except InvalidLayout as e:check(expected in str(e),f"{label}: wrong failure {e}")
        else:raise InvalidLayout(f"{label}: false PASS")
    for txt in ('{"x":NaN}','{"x":Infinity}','{"x":1,"x":2}','{'):
        try:decode(txt)
        except InvalidLayout:pass
        else:raise InvalidLayout("invalid JSON accepted")
    q=deepcopy(i20);q["boxes"]["RoadsideSalvageCrate"]["position"][1]=D(".47");validate(q,"i20_corridor")
    return {"negative_cases_passed":len(tests)+4,"exact_snap_boundary_case_passed":1}

def main():
    cli=argparse.ArgumentParser(description=__doc__)
    cli.add_argument("--root",type=Path,default=Path(__file__).resolve().parents[1])
    cli.add_argument("--self-test",action="store_true");args=cli.parse_args()
    try:
        paths=sorted((args.root/"content/zones").glob("*.json"))
        check({p.stem for p in paths}==set(POLICIES),"unexpected/missing zone files")
        zones={p.stem:read(p) for p in paths}
        result={k:validate(zones[k],k) for k in POLICIES}
        if args.self_test:result["self_test"]=self_test(zones)
    except (InvalidLayout,OSError,UnicodeError,ArithmeticError) as e:
        print(f"FAIL zone layout: {e}",file=sys.stderr);return 1
    print(json.dumps(result,sort_keys=True,indent=2));return 0

if __name__=="__main__":
    raise SystemExit(main())
