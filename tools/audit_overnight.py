#!/usr/bin/env python3
"""Lean offline overnight audit of an explicitly pinned, clean checkout.

Use --checkout PATH --expected-sha FULL_SHA. Optional CI arguments are supplied
by the caller from independently verified metadata; this script never queries CI.
Only existing schema/reference validators are run, not test suites or Godot.
"""
import argparse
import hashlib
import json
import os
from pathlib import Path
import re
import subprocess
import sys

VENDORED="src/addons/"

from jsonschema import Draft202012Validator

def read(path):
    def unique(pairs):
        result=dict(pairs)
        if len(result)!=len(pairs):
            raise ValueError(f"{path}: duplicate JSON key")
        return result
    return json.loads(path.read_text(encoding="utf-8"),object_pairs_hook=unique)

def git(root,*args):
    return subprocess.check_output(["git","--no-optional-locks","-C",str(root),*args],
                                   text=True,encoding="utf-8").strip()

def tracked(root):
    return set(git(root,"ls-files","-z").split("\0"))-{""}

def run_validator(root,script,*args):
    env=dict(os.environ,PYTHONDONTWRITEBYTECODE="1")
    p=subprocess.run([sys.executable,str(root/script),*args],cwd=root,env=env,
                     capture_output=True,text=True,timeout=60,check=False)
    return {"exit":p.returncode,"output":p.stdout.rstrip(),"stderr":p.stderr.rstrip()}

def ref_audit(root,files):
    """Only known catalog relationships; no heuristic scan of arbitrary IDs."""
    errors=[]; counts={}; pending=[]
    def check(kind,ok,where):
        counts[kind]=counts.get(kind,0)+1
        if not ok: errors.append(f"{kind}: {where}")
    def data(rel): return read(root/"content"/rel)
    qdoc=data("quests/act1_quests.json")
    manifest=data("dialogue/act1_dialogue_manifest.json")
    quests={q["id"]:q for q in qdoc["quests"]}
    transitions={t["id"]:(q["id"],t) for q in quests.values() for t in q["transitions"]}
    flags={f for _,t in transitions.values() for f in t["set_flags"]}
    for q in quests.values():
        stages={s["id"] for s in q["stages"]}
        for stage in [q["initial_stage"],*q["terminal_stages"]]:
            check("quest_stage",stage in stages,f"{q['id']}:{stage}")
        for f in q["prerequisites"]:
            check("quest_flag",f in flags,f"{q['id']}:{f}")
        for t in q["transitions"]:
            for stage in (t["from"],t["to"]):
                check("quest_stage",stage in stages,f"{t['id']}:{stage}")
            for f in t["requires"]:
                check("quest_flag",f in flags,f"{t['id']}:{f}")
            for faction in t["reward"]["reputation"]:
                check("quest_faction",faction in qdoc["faction_ids_draft"],f"{t['id']}:{faction}")
    for event in qdoc["automatic_world_events"]:
        check("world_event",event in transitions and transitions[event][1]["trigger"]["kind"]=="world_event",event)
    for d in manifest["dialogues"]:
        npc=d["npc_id"]; qid=d["quest_id"]
        src="content/dialogue/"+d["file"]
        mirror="content/dialogue/"+npc+".json"
        check("dialogue_file",src in files and (root/src).is_file(),src)
        check("dialogue_file",mirror in files and (root/mirror).is_file(),mirror)
        check("dialogue_quest",qid in quests and quests[qid]["giver_id"]==npc,f"{npc}:{qid}")
        check("dialogue_cue",d["entry_cue"] in d["cues"],npc)
        for e in d["event_cues"]:
            event=e["transition_id"]; cue=e["cue"]
            check("dialogue_cue",cue in d["cues"],f"{npc}:{cue}")
            check("dialogue_transition",event in transitions and transitions[event][0]==qid
                  and transitions[event][1]["trigger"]=={"kind":"dialogue","actor_id":npc,"cue":cue},
                  f"{npc}:{event}")
        if src in files and mirror in files and (root/src).is_file() and (root/mirror).is_file():
            m=read(root/mirror)
            check("dialogue_mirror",m["npc_id"]==npc and m["quest_id"]==qid and
                  m["entry_cue"]==d["entry_cue"] and [c["id"] for c in m["cues"]]==d["cues"]
                  and m["event_cues"]==d["event_cues"] and
                  m["source_sha256"]==hashlib.sha256((root/src).read_bytes()).hexdigest(),npc)
    paper="content/dialogue/"+manifest["field_papers_file"]
    check("dialogue_file",paper in files and (root/paper).is_file(),paper)
    # Optional asset hooks. Null is unresolved. A missing file is a placeholder only at
    # its archive manifest slot or its documented Tripo drop-in path; the game draws a fallback.
    slots=data("assets/archive_manifest.json")["slots"]
    def local(value,label,ident):
        if value is None:return
        rel="src/"+value.removeprefix("res://")
        present=value.startswith("res://") and rel in files and (root/rel).is_file()
        slot=slots.get(ident,{})
        placeholder=value in (slot.get("mesh_path"),slot.get("local_path"),f"res://assets/characters/{ident}.glb",f"res://assets/vehicles/{ident}.glb")
        check("local_asset",present or placeholder,label)
        if placeholder and not present:pending.append(label)
    specs=[("items/weapons.json","weapons"),("items/consumables_loot.json","items"),
           ("buildings/settlement_pieces.json","buildings"),("enemies/enemies.json","enemies")]
    for rel,key in specs:
        for row in data(rel)[key]:
            local(row.get("mesh_path"),f"{rel}:{row['id']}",row["id"])
    for wave in data("enemies/roundhouse_waves.json")["waves"]:
        for group in wave["groups"]:
            local(group.get("mesh_path"),f"{wave['id']}:{group['enemy_id']}",group["enemy_id"])
    audio=data("audio/sfx_manifest.json")
    for row in audio["assets"]:
        for provider in row["source_candidates"]:
            check("audio_provider",provider in audio["providers"],f"{row['id']}:{provider}")
        check("audio_bus",row["bus"] in audio["mix"]["bus_names"],row["id"])
        local(row["asset"]["local_path"],row["id"],row["id"])
    return {"checked":counts,"total":sum(counts.values()),"dangling":errors,"pending_assets":pending,
            "scope":"typed quest, dialogue, SFX and present mesh/local paths; RPG IDs checked by existing RPG validator"}

def save_audit(root):
    schema=read(root/"tools/schemas/save_state.v1.schema.json")
    example=read(root/"tools/tests/rpg_data/save_state.example.json")
    Draft202012Validator.check_schema(schema)
    problems=[f"{list(e.absolute_path)}: {e.message}" for e in Draft202012Validator(schema).iter_errors(example)]
    src=(root/"src/core/save_manager.gd").read_text(encoding="utf-8")
    result={"schema_example_errors":problems,"runtime_static_status":"NOT_IMPLEMENTED_OR_UNRECOGNIZED",
            "runtime_required_not_schema_required":[],"runtime_required_missing_in_example":[],
            "runtime_required_not_in_schema_properties":[]}
    # Match only literal exact(obj,[...]) checks in the known decoder. This is
    # evidence of required keys, not a GDScript interpreter or save roundtrip.
    if "static func decode(" not in src:return result
    mapping={"doc":(schema,[example],"$"),
             "p":(schema["properties"]["player"],[example.get("player",{})],"$.player"),
             "row":(schema["properties"]["buildings"]["items"],example.get("buildings",[]),"$.buildings[]"),
             "item":(schema["properties"]["player"]["properties"]["inventory"]["items"],
                     example.get("player",{}).get("inventory",[]),"$.player.inventory[]")}
    runtime=schema["properties"].get("runtime",{})
    mapping["state"]=(runtime,[example["runtime"]] if "runtime" in example else [],"$.runtime")
    found=set()
    for var,raw in re.findall(r"\bexact\((doc|p|state|row|item),\s*(\[[^\]\n]*\])\)",src):
        keys=set(json.loads(raw)); found.add(var)
        node,examples,path=mapping[var]
        for k in sorted(keys-set(node.get("required",[]))):
            result["runtime_required_not_schema_required"].append(path+"."+k)
        for k in sorted(keys-set(node.get("properties",{}))):
            result["runtime_required_not_in_schema_properties"].append(path+"."+k)
        for i,obj in enumerate(examples):
            for k in sorted(keys-set(obj)):
                result["runtime_required_missing_in_example"].append(path+(f"[{i}]" if len(examples)>1 else "")+"."+k)
    result["runtime_static_status"]="STATIC_LITERAL_KEYS_ONLY" if found==set(mapping) else "PARTIAL_LITERAL_KEYS_ONLY"
    result["literal_objects_found"]=sorted(found)
    result["limitation"]="Does not execute Godot, infer dynamic checks or require optional legacy save fields. Runtime-only missing fields may be deliberate legacy compatibility."
    return result

def main():
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument("--checkout",type=Path,required=True)
    p.add_argument("--expected-sha",required=True)
    p.add_argument("--ci-head");p.add_argument("--ci-status");p.add_argument("--ci-conclusion")
    p.add_argument("--ci-run-id");p.add_argument("--ci-job-id")
    p.add_argument("--ci-passed",type=int);p.add_argument("--ci-failed",type=int)
    args=p.parse_args(); root=args.checkout.resolve()
    if not re.fullmatch(r"[0-9a-f]{40}",args.expected_sha):p.error("expected full lowercase SHA")
    try:
        if git(root,"rev-parse","--show-toplevel")!=str(root):raise ValueError("checkout is not repository root")
        head=git(root,"rev-parse","HEAD")
        if head!=args.expected_sha:raise ValueError(f"HEAD mismatch: actual {head}, expected {args.expected_sha}")
        # Permit the new audit script only, when invoked from its own QA draft.
        status=git(root,"status","--porcelain","--untracked-files=all")
        if status not in ("","?? tools/audit_overnight.py"):raise ValueError("checkout is not clean")
        files=tracked(root)
        lines={f:len((root/f).read_text(encoding="utf-8").splitlines()) for f in sorted(files)
               if f.endswith(".gd") and not f.startswith(VENDORED)}
        over={f:n for f,n in lines.items() if n>350}
        ci_input=(args.ci_head,args.ci_status,args.ci_conclusion,args.ci_run_id,args.ci_job_id,args.ci_passed,args.ci_failed)
        if all(x is None for x in ci_input):
            ci={"status":"NOT_PROVIDED","verified_by_script":False}
        elif any(x is None for x in ci_input):
            raise ValueError("provide all seven CI fields or none")
        else:
            if args.ci_head!=head or not args.ci_run_id.isdecimal() or not args.ci_job_id.isdecimal() or min(args.ci_passed,args.ci_failed)<0:
                raise ValueError("CI metadata SHA/ID/count mismatch")
            ci={"head":args.ci_head,"status":args.ci_status,"conclusion":args.ci_conclusion,
                "run_id":args.ci_run_id,"job_id":args.ci_job_id,"passed":args.ci_passed,"failed":args.ci_failed,
                "verified_by_script":False,"source":"caller-provided independently verified metadata",
                "green":args.ci_status=="completed" and args.ci_conclusion=="success" and args.ci_passed>0 and args.ci_failed==0}
        general=run_validator(root,"tools/validate.py")
        rpg=run_validator(root,"tools/validate_rpg_data.py","--save",str(root/"tools/tests/rpg_data/save_state.example.json"))
        refs=ref_audit(root,files) if general["exit"]==0 else {"status":"SKIPPED_SCHEMA_FAILURE","dangling":[]}
        save=save_audit(root)
        failed=bool(over or general["exit"] or rpg["exit"] or refs["dangling"] or save["schema_example_errors"]
                    or save["runtime_required_not_in_schema_properties"] or ci.get("green") is False)
        if git(root,"rev-parse","HEAD")!=head or git(root,"status","--porcelain","--untracked-files=all")!=status:
            raise ValueError("checkout changed during audit")
        report={"head":head,"status":"FAIL" if failed else "PASS_WITH_NOTES" if save["runtime_required_missing_in_example"] or ci["status"]=="NOT_PROVIDED" or save["runtime_static_status"]!="STATIC_LITERAL_KEYS_ONLY" else "PASS",
                "gd":{"tracked_count":len(lines),"line_limit":350,"excluded":VENDORED,"over_limit":over,
                      "largest":dict(sorted(lines.items(),key=lambda x:(-x[1],x[0]))[:5])},
                "project_validator":general,"rpg_validator":rpg,"references":refs,"save":save,"ci":ci}
        print(json.dumps(report,indent=2,sort_keys=True))
        return int(failed)
    except (ValueError,OSError,subprocess.SubprocessError,KeyError,TypeError) as e:
        print(json.dumps({"status":"ERROR","error":str(e)},indent=2))
        return 2
if __name__=="__main__":
    raise SystemExit(main())
