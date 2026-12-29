"""Stage exact MIT recorder only in explicitly marked private test clone."""
from pathlib import Path
import sys,hashlib,json
assert len(sys.argv)==3, "usage: stage.py exact-recorder-fixture-root scratch-project-root"
vendor=Path(sys.argv[1]).resolve(); dest=Path(sys.argv[2]).resolve()
assert (dest/'.lone-star-recorder-disposable').is_file(), "mark an isolated disposable clone, never shipping project"
project=dest/'project.godot'
base=project.read_text()
assert base.count('[autoload]\n')==1 and 'DemoRecorder=' not in base and '[demo_recorder]' not in base
target=dest/'addons/demo_recorder'
assert not target.exists()
pins={
'demo_file.gd':'74d9a475840635eeca5eb60d981871390f9a370915e5bc3baf7b102bb94b1408',
'demo_recorder.gd':'9f37a4c4145ad7f9cd6952dde1334c1699eeb25a2d039b4cfd7043455d24370d',
'event_codec.gd':'385bcf463025ed07813f9b14c70a2ec4c217530d85f93346e952fe27f2009187',
'overlay.gd':'136bf25b88c46e863fc7784517237b3a3cc6151776347ca297cc452e76d10029',
'settings.gd':'e9d62a884b808709a66f873e95850db1e63aa705f1a4d1d3e80aa1528f95f316',
'watch_list.gd':'70dda9190f7ac92ab4e186d33516c94c460b512f00c706946593de337149b000',
'LICENSE':'5cf145cb774a01febbd90428f74af8906e47d365936ea7e7b30617059fe3b6c9'
}
blobs={}
for name,sha in pins.items():
 p=vendor/name if name=='LICENSE' else vendor/'addons/demo_recorder'/name
 data=p.read_bytes()
 assert hashlib.sha256(data).hexdigest()==sha,name
 blobs[name]=data
config=base.replace('[autoload]\n','[autoload]\nDemoRecorder="*res://addons/demo_recorder/demo_recorder.gd"\n',1)
config+='''
[demo_recorder]
hotkeys/record=""
hotkeys/play_last=""
hotkeys/marker=""
hotkeys/pause=""
hotkeys/step=""
record/raw_events=true
record/restart_scene=false
record/output_dir="user://qa_demos"
record/seed_rng=false
playback/mode="events"
playback/correct_actions=false
trace/sync_interval=1
trace/write_csv=true
overlay/enabled=false
'''
target.mkdir(parents=True)
for name,data in blobs.items(): (target/name).write_bytes(data)
project.write_text(config)
(dest/'recorder-receipt.json').write_text(json.dumps({'source_commit':'e2a342167bdf783df47413f49b0c05707df20c40','license':'MIT','files':pins,'original_project_sha256':hashlib.sha256(base.encode()).hexdigest(),'staged_project_sha256':hashlib.sha256(config.encode()).hexdigest(),'scope':'disposable native QA only; do not export'},indent=2)+'\n')
print('Recorder staged in explicitly marked disposable project only.')
