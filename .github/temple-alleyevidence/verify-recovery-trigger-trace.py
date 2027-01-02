#!/usr/bin/env python3
"""Strict actual recovery-trigger evidence on separate diagnostic overlay. Not production admission."""
import pathlib,json,hashlib,re,sys,math
assert not sys.flags.optimize
p=pathlib.Path(sys.argv[1]);assert (p/'parser.exit').read_text().strip()=='0' and (p/'native.exit').read_text().strip()=='0'
b=(p/'native.log').read_bytes();lines=b.decode().splitlines()
taa='WARNING: TAA is only available when using the Forward+ renderer.'
assert lines.count(taa)<=1
for i,x in enumerate(lines):
 if x==taa:
  assert i+1<len(lines) and lines[i+1].strip()=='at: viewport_set_use_taa (servers/rendering/renderer_viewport.cpp:1416)'
  continue
 assert not re.search(r'ERROR:|WARNING:|SCRIPT ERROR|Parse Error|INEZ FAIL|HOLD|Program crashed|ObjectDB|FATAL:|[Ff]ailed to (?:import|export|load|save)|[Aa]borted',x),x
# Original strict motion/sight verifier independently qualified the full native log/save before this mechanism-only supplement.
assert sum(x.startswith('TEMPLE_TRIAGE_ACTUAL_LIVE_CAPSULE_WALL_RESULT actors=4 town_lots=18 ') and x.endswith(' overlap_count=0') for x in lines)==1
assert sum(x.startswith('TEMPLE_TRIAGE_ORDINARY_NATIVE_RESULT outcome=clinic actors=4 accepted_shots=') and 'failures=0' in x for x in lines)==1
assert sum(x.startswith('TEMPLE_TRIAGE_EXTERIOR_SIGHT_ACTUAL ') and 'actual_senses_clear=true' in x for x in lines)==1
assert sum(x.startswith('TEMPLE_TRIAGE_INSIDE_ORIGIN_SIGHT_ACTUAL ') and 'strict_wall=true' in x and 'actual_senses_clear=false' in x for x in lines)==2
assert not any(x.startswith('TEMPLE_TRIAGE_ACTUAL_LIVE_CAPSULE_WALL_HOLD ') for x in lines)
prefix='TEMPLE_TRIAGE_GHOUL_PRIMARY_RECOVERY_TRIGGER_ACTUAL '
traces=[json.loads(x[len(prefix):]) for x in lines if x.startswith(prefix)]
assert traces, 'No actual primary overlap triggered standard recovery; mechanism HOLD'
for t in traces:
 h=t['primary'];assert h['hit'] is True and t['role'] in ['ghoul','ghoul_hardened'] and h['collider'].startswith('/root/')
 assert {'native_zero_motion_collision','actual_recovery_delta','unchanged_tangent_requested'}<=t.keys()
 def vector(v):
  assert isinstance(v,str) and v.startswith('(') and v.endswith(')')
  q=tuple(map(float,v[1:-1].split(',')));assert len(q)==3 and all(math.isfinite(x) for x in q),v
  return q
 delta=vector(t['actual_recovery_delta']);normal=vector(h['normal']);tangent=vector(t['unchanged_tangent_requested'])
 assert math.isclose(tangent[1],0.0,abs_tol=1e-9)
 # Actual trace prints human-readable vectors; use raw logged dot for strict positivity.
 assert sum(x*x for x in delta)>0 and sum(x*y for x,y in zip(delta,normal))>0
 recovery=t['native_zero_motion_collision'];assert isinstance(recovery.get('hit'),bool)
 if recovery['hit']:
  assert recovery['collider']==h['collider'] and recovery['rid']==h['rid'],'Different recovery collider, mechanism HOLD'

 assert '/Temple/lot_' in h['collider'] and h['rid'].startswith('RID(') and t['primary_shape_index']>=0
 assert math.isfinite(t['actual_recovery_outward_dot']) and t['actual_recovery_outward_dot']>0,'No measured native outward recovery'
 assert math.isfinite(t['existing_body_safe_margin']) and math.isclose(t['existing_body_safe_margin'],0.001,rel_tol=1e-6,abs_tol=0.0), 'Original body safe margin changed'
 before=t['before_recovery'];matches=[c for c in before['lot_contacts'] if (c['path'],c['rid'],c['shape_index'])==(h['collider'],h['rid'],t['primary_shape_index'])]
 assert matches,'No exact actual same-shape primary overlap before recovery'
 for k in ['before_recovery','after_recovery','after_tangent','after_lower']:
  r=t[k];assert r['stage']==k and 'status' not in r and 0<=r['shape_query_hits']<64 and r['shape_query_margin']==0.0
  assert r['body_safe_margin']==t['existing_body_safe_margin']
  if k!='before_recovery':assert not r['lot_contacts'],('Actual Town overlap persisted/introduced',k,t['actor'],t['physics_frame'])
 assert t['before_recovery']['center']!=t['after_recovery']['center']
 assert t['before_recovery']['capsule_transform']!=t['after_recovery']['capsule_transform']
print(json.dumps({'status':'ACTUAL_RECOVERY_TRIGGER_AND_STRICT_FIXTURE_PASS_DIAGNOSTIC_ONLY_NOT_PRODUCTION_ADMISSION','native_log_sha256':hashlib.sha256(b).hexdigest(),'actual_trigger_count':len(traces),'actual_each_same_primary_wall_overlap_cleared_before_tangent_and_lower':True,'actual_each_outward_recovery':True,'traces':traces},sort_keys=True,indent=2))
