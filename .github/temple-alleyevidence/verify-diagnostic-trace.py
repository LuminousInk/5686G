import pathlib,sys,json,re,hashlib
assert not sys.flags.optimize
p=pathlib.Path(sys.argv[1]); receipt=json.loads((p/'actual-expected-negative-receipt.json').read_text())
assert receipt['reason']=='actual_live_capsule_overlaps_town_wall' and receipt['native_exit']==1 and receipt['parser_exit']==0 and receipt['stock_cleanup_marker_count']==1
b=(p/'native.log').read_bytes();assert hashlib.sha256(b).hexdigest()==receipt['native_log_sha256']
lines=b.decode().splitlines()
holds=[x for x in lines if x.startswith('TEMPLE_TRIAGE_ACTUAL_LIVE_CAPSULE_WALL_HOLD ')]
assert len(holds)==1
w=holds[0];m=re.search(r'id=(\d+) role=\S+ physics_frame=(\d+) sample=\d+ collider=(\S+) .*? actual_rid=(RID\(\d+\)) actual_shape_index=(\d+) .*? brain_clock=(\d+)',w);assert m,w
actor,frame=int(m[1]),int(m[2]);lot=m[3];rid=m[4];idx=int(m[5]);brain=int(m[6]);matches=[]
prefix='TEMPLE_TRIAGE_GHOUL_SWEEP_SUBSTEP_DIAGNOSTIC '
for l in lines:
 if not l.startswith(prefix):continue
 t=json.loads(l[len(prefix):])
 if t['actor']!=actor or t['physics_frame'] not in (frame,frame-1) or t['brain_clock']!=brain:continue
 labels=[r['stage'] for r in t['stages']]
 if t['kind']=='slide':
  assert labels in (['before_lift','after_lift','after_primary_sweep','after_lower'],['before_lift','after_lift','after_primary_sweep','after_tangent_sweep','after_lower'])
  assert {'requested_horizontal_step','primary'}<=t['movement'].keys()
  if 'after_tangent_sweep' in labels:assert {'tangent_requested','tangent'}<=t['movement'].keys()
 elif t['kind']=='settle':
  assert labels in (['before_settle','after_settle'],['before_settle','after_settle_no_support'])
  if labels[-1]=='after_settle':assert {'existing_support_point','existing_support_normal','existing_support_collider','gap','fallen','loft'}<=t['movement'].keys()
 else:raise AssertionError(t['kind'])
 for r in t['stages']:
  assert 'status' not in r and 0<=r['shape_query_hits']<64
  assert {'capsule_transform','capsule_radius','capsule_height','shape_query_margin','body_safe_margin','lot_contacts'}<=r.keys()
  for c in r['lot_contacts']:
   if (c['path'],c['rid'],c['shape_index'])!=(lot,rid,idx):continue
   assert {'actual_box_transform','actual_box_size','box_local_capsule_center','nearest_box_xz','planar_distance','box_basis_scale','capsule_basis_scale','capsule_axis','contact_pairs','capsule_segment_half_height','vertical_segment_overlaps_box'}<=c.keys()
   matches.append({'stage':r['stage'],'trace':t,'matching_contact':c})
assert matches, ('No failure-correlated actual trace',actor,frame,brain,lot,rid,idx)
print(json.dumps({'status':'ACTUAL_REPRODUCED_STRICT_FAILURE_WITH_SUBSTEP_DIAGNOSTIC_NO_RELEASE_CLAIM','native_log_sha256':receipt['native_log_sha256'],'failed_actor':actor,'failed_frame':frame,'failed_brain_clock':brain,'actual_lot':lot,'actual_rid':rid,'actual_shape_index':idx,'matching_actual_contact_traces':matches},indent=2,sort_keys=True))
