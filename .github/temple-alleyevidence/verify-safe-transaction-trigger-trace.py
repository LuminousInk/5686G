#!/usr/bin/env python3
"""Additional exact transaction proof. Original full strict positive runs independently first."""
import pathlib,json,hashlib,re,sys,math
assert not sys.flags.optimize
p=pathlib.Path(sys.argv[1])
assert (p/'parser.exit').read_text().strip()=='0' and (p/'native.exit').read_text().strip()=='0'
b=(p/'native.log').read_bytes();lines=b.decode().splitlines()
taa='WARNING: TAA is only available when using the Forward+ renderer.'
assert lines.count(taa)<=1
for i,x in enumerate(lines):
 if x==taa:
  assert i+1<len(lines) and lines[i+1].strip()=='at: viewport_set_use_taa (servers/rendering/renderer_viewport.cpp:1416)'
  continue
 assert not re.search(r'ERROR:|WARNING:|SCRIPT ERROR|Parse Error|INEZ FAIL|HOLD|Program crashed|ObjectDB|FATAL:|[Ff]ailed to (?:import|export|load|save)|[Aa]borted',x),x
assert sum(x.startswith('TEMPLE_TRIAGE_ACTUAL_LIVE_CAPSULE_WALL_RESULT actors=4 town_lots=18 ') and x.endswith(' overlap_count=0') for x in lines)==1
assert sum(x.startswith('TEMPLE_TRIAGE_ORDINARY_NATIVE_RESULT outcome=clinic actors=4 accepted_shots=') and 'failures=0' in x for x in lines)==1
assert sum(x.startswith('TEMPLE_TRIAGE_EXTERIOR_SIGHT_ACTUAL ') and 'actual_senses_clear=true' in x for x in lines)==1
assert sum(x.startswith('TEMPLE_TRIAGE_INSIDE_ORIGIN_SIGHT_ACTUAL ') and 'strict_wall=true' in x and 'actual_senses_clear=false' in x for x in lines)==2
prefix='TEMPLE_TRIAGE_SAFE_MOTION_TRANSACTION_TRIGGER_ACTUAL '
traces=[json.loads(x[len(prefix):]) for x in lines if x.startswith(prefix)]
assert traces,'No actual safe transaction triggered; mechanism HOLD'

def finite_vector(v):
 assert isinstance(v,str) and v.startswith('(') and v.endswith(')')
 q=tuple(map(float,v[1:-1].split(',')))
 assert len(q)==3 and all(math.isfinite(x) for x in q),v
 return q

def full_clear(q,mask,selfrid,pose):
 assert q['clear'] is True and q['query_hits']==0 and q['hits']==[]
 assert q['mask']==mask and q['self_rid']==selfrid and q['exclude_rids']==[selfrid],q
 assert selfrid.startswith('RID(')
 assert q['query_margin']==0.0 and math.isclose(q['body_safe_margin'],0.001,rel_tol=1e-6,abs_tol=0.0)
 assert q['requested_body_transform']==pose
 assert isinstance(q['actual_capsule_query_transform'],str) and q['actual_capsule_query_transform'].startswith('[X:')

def town(snapshot,label,mask,contacts_expected):
 assert snapshot['stage']==label and 'status' not in snapshot and 0<=snapshot['query_hits']<64
 assert snapshot['mask']==mask and snapshot['query_margin']==0.0
 assert math.isclose(snapshot['body_safe_margin'],0.001,rel_tol=1e-6,abs_tol=0.0)
 assert snapshot['capsule_radius']==0.5 and snapshot['capsule_height']==2.0
 assert isinstance(snapshot['body_transform'],str) and snapshot['body_transform'].startswith('[X:')
 assert isinstance(snapshot['capsule_transform'],str) and snapshot['capsule_transform'].startswith('[X:')
 got=[(x['path'],x['rid'],x['shape_index']) for x in snapshot['town_contacts']]
 if contacts_expected is None:assert got==[]
 else:assert got==[contacts_expected],got

def restored(r,prior,mask,selfrid):
 assert r['previously_proven_clear'] is True and r['restored'] is True and r['exact_pose'] is True
 pose=prior['requested_body_transform'];assert r['requested_pose']==r['actual_restored_pose']==pose
 full_clear(r['revalidation'],mask,selfrid,pose)
 full_clear(r['postclear'],mask,selfrid,pose)
 assert prior['actual_capsule_query_transform']==r['revalidation']['actual_capsule_query_transform']==r['postclear']['actual_capsule_query_transform']
 return pose

for t in traces:
 assert t['role'] in ['ghoul','ghoul_hardened']
 prior=t['pre_primary'];mask=prior['mask'];selfrid=prior['self_rid'];pose=prior['requested_body_transform']
 full_clear(prior,mask,selfrid,pose)
 primary=t['primary'];assert primary['hit'] is True and '/Temple/lot_' in primary['path'] and primary['rid'].startswith('RID(') and primary['shape_index']>=0
 blocker=(primary['path'],primary['rid'],primary['shape_index'])
 finite_vector(t['requested_step']);normal=finite_vector(primary['normal']);finite_vector(primary['travel']);remainder=finite_vector(primary['remainder'])
 tangent_requested=finite_vector(t['unchanged_tangent_requested']);assert tangent_requested[1]==0.0
 # Validate the logged horizontal primary normal and projected remainder.
 # This tolerance accounts only for Godot's human-readable vector rounding;
 # physical contact acceptance remains exact query count zero.
 assert abs(normal[1])<=2e-6 and math.isclose(sum(v*v for v in normal),1.0,rel_tol=2e-5,abs_tol=2e-6)
 normal_dot=sum(a*b for a,b in zip(remainder,normal))
 projected=tuple(a-b*normal_dot for a,b in zip(remainder,normal))
 assert all(math.isclose(tangent_requested[i],projected[i],rel_tol=2e-5,abs_tol=2e-6) for i in (0,2)),(tangent_requested,projected)
 town(t['after_primary'],'after_primary',mask,blocker)
 assert t['after_primary']['body_transform']!=pose
 assert len(t['restores']) in (1,2)
 assert restored(t['restores'][0],prior,mask,selfrid)==pose
 town(t['after_primary_restore'],'after_primary_restore',mask,None)
 assert t['after_primary_restore']['body_transform']==pose
 full_clear(t['pre_tangent'],mask,selfrid,pose)
 assert t['pre_tangent']['actual_capsule_query_transform']==prior['actual_capsule_query_transform']
 assert isinstance(t['tangent']['hit'],bool)
 if len(t['restores'])==2:
  town(t['after_tangent'],'after_tangent',mask,blocker)
  assert restored(t['restores'][1],t['pre_tangent'],mask,selfrid)==pose
  assert t['after_tangent_transaction']['body_transform']==pose
 else:
  town(t['after_tangent'],'after_tangent',mask,None)
  assert t['after_tangent_transaction']['body_transform']==t['after_tangent']['body_transform']
 town(t['after_tangent_transaction'],'after_tangent_transaction',mask,None)
 town(t['after_lower'],'after_lower',mask,None)
print(json.dumps({'status':'ACTUAL_SAFE_TRANSACTION_TRIGGER_AND_STRICT_FIXTURE_PASS_DIAGNOSTIC_ONLY','native_log_sha256':hashlib.sha256(b).hexdigest(),'actual_trigger_count':len(traces),'all_exact_prior_pose_restorations_revalidated_full_mask_self_only':True,'all_actual_zero_town_contacts_after_restore_tangent_lower':True,'traces':traces},sort_keys=True,indent=2))
