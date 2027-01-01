#!/usr/bin/env python3
"""Read-only, bounded context routing for Lone Star. Not a permission sandbox."""
import argparse
import json
import pathlib
import re
import subprocess
import sys
from collections import Counter

TEXT = {'.gd','.gdshader','.gdshaderinc','.json','.md','.txt','.csv','.tsv','.py','.sh','.yml','.yaml','.cfg','.godot','.tscn','.tres','.dialogue','.toml','.ini','.html','.css','.js','.ts'}
DEFAULT_CONFIG = pathlib.Path(__file__).resolve().parent.parent / 'docs/agents/context/lanes.json'


def matches(path, pattern):
    if pattern.endswith('/') or pattern.endswith('_') or pattern.endswith('thumb'):
        return path.startswith(pattern)
    return path == pattern


def tracked(root, deleted=False):
    args = ['git','-C',str(root),'ls-files','-z']
    if deleted:
        args.append('--deleted')
    data = subprocess.check_output(args)
    return sorted(set(p.decode('utf-8') for p in data.split(b'\0') if p))


def missing_deleted(root, path, deleted):
    # Bulk discovery may skip a genuine unstaged deletion, not a dangling
    # symlink, non-regular replacement or path resolving outside the repo.
    if path not in deleted:
        return False
    f = root.joinpath(*pathlib.PurePosixPath(path).parts)
    try:
        f.lstat()
    except FileNotFoundError:
        return f.resolve().is_relative_to(root)
    return False


def safe_file(root,path):
    p = pathlib.PurePosixPath(path)
    if p.is_absolute() or '..' in p.parts or not path or '\\' in path:
        raise ValueError(f'unsafe relative path: {path}')
    f = root.joinpath(*p.parts)
    if f.is_symlink() or not f.is_file() or not f.resolve().is_relative_to(root):
        raise ValueError(f'not an ordinary in-repo file: {path}')
    return f


def is_test(path,lane):
    return path.startswith(('src/tests/','tests/')) and any(x in pathlib.PurePosixPath(path).name.lower() for x in lane['tests'])


def scope_for(paths, cfg, lane):
    included=[]
    for p in paths:
        if any(matches(p,e) for e in cfg['always_exclude']):continue
        if any(matches(p,e) for e in lane.get('exclude',[])):continue
        if pathlib.PurePosixPath(p).suffix.lower() not in TEXT:continue
        if any(matches(p,x) for x in lane['include']) or p in cfg['shared_contracts'] or is_test(p,lane):included.append(p)
    return included


def within_focus(path,focus):
    if not focus:return True
    focus=focus.rstrip('/')
    if not focus or pathlib.PurePosixPath(focus).is_absolute() or '..' in pathlib.PurePosixPath(focus).parts:raise ValueError('focus must be a named in-repo path')
    return path==focus or path.startswith(focus+'/')


def emit(text,budget):
    # The output contract is UTF-8 bytes even when piped through a legacy
    # console codec. Count the exact bytes, including our final newline.
    data=(text if text.endswith('\n') else text+'\n').encode('utf-8')
    count=len(data)
    if count>budget:raise ValueError(f'output would be {count:,} bytes above {budget:,}; narrow focus, lines or ID')
    sys.stdout.buffer.write(data)


def lookup(node,target,limit=8):
    found=[]
    def walk(x,path):
        if len(found)>=limit:return
        if isinstance(x,dict):
            if any(isinstance(x.get(k),str) and x[k].casefold()==target for k in ('id','name','tag','key','archive_key','asset_tag','source_id','location_id','uid')):
                found.append((path,x)); return
            for key,value in x.items():
                p=f'{path}.{key}'
                if key.casefold()==target:
                    found.append((p,value))
                    if len(found)>=limit:return
                else:walk(value,p)
        elif isinstance(x,list):
            for i,value in enumerate(x):walk(value,f'{path}[{i}]')
    walk(node,'$');return found


def main():
    ap=argparse.ArgumentParser(description=__doc__)
    ap.add_argument('lane',choices=['world','story','soft','hard','shared']);ap.add_argument('--repo',type=pathlib.Path,default=pathlib.Path(__file__).resolve().parent.parent);ap.add_argument('--config',type=pathlib.Path,default=DEFAULT_CONFIG,help='optional config path for tested checkout');ap.add_argument('--focus',help='exact file or directory inside lane');ap.add_argument('--limit',type=int,default=20);ap.add_argument('--budget',type=int,default=None,help='explicit output byte budget (max 65536)');ap.add_argument('--list',action='store_true',help='list scoped path metadata, bounded'); modes=ap.add_mutually_exclusive_group();modes.add_argument('--read',nargs='+',help='explicit tracked text paths only');modes.add_argument('--search',help='regex within lane, excludes whole large manifests');modes.add_argument('--json',help='one exact tracked JSON file for ID lookup');ap.add_argument('--lines',help='one-based START:END (inclusive) for read');ap.add_argument('--id',help='exact JSON id/key/name/tag, case-insensitive');ap.add_argument('--escalate',nargs='+',default=[],help='name exact additional tracked text contract(s), requires --reason');ap.add_argument('--reason',help='cross-lane dependency reason (logged in output)');a=ap.parse_args()
    root=a.repo.resolve();cfg=json.loads(a.config.read_text(encoding='utf-8'));lane=cfg['lanes'][a.lane]; budget=a.budget if a.budget is not None else cfg['read_budget_bytes'];
    if not 1000<=budget<=65536 or not 1<=a.limit<=100:raise ValueError('budget 1000..65536; limit 1..100')
    if a.escalate and not a.reason:raise ValueError('explicit cross-lane escalation requires a reason')
    if a.id and not a.json:raise ValueError('--id requires --json')
    if a.lines and not a.read:raise ValueError('--lines requires --read')
    paths=tracked(root);allowed=set(scope_for(paths,cfg,lane));
    for p in a.escalate:
        if p not in paths or pathlib.PurePosixPath(p).suffix.lower() not in TEXT or any(matches(p,x) for x in cfg['always_exclude']):raise ValueError(f'escalation excluded or not tracked text: {p}')
        safe_file(root,p);allowed.add(p)
    qonly=set(cfg['large_query_only']);focused=sorted(p for p in allowed if within_focus(p,a.focus));
    if a.focus and not focused:raise ValueError(f'no scoped tracked text for focus: {a.focus}')
    prefix=f'Lane: {a.lane} | brief: {lane["brief"]}\n'
    if a.escalate:prefix+=f'Named escalation: {", ".join(a.escalate)} | reason: {a.reason}\n'
    if not (a.read or a.json):
        deleted=set(tracked(root,deleted=True))
        missing=[p for p in focused if missing_deleted(root,p,deleted)]
        if missing:
            focused=sorted(set(focused)-set(missing))
            prefix+=f'Missing tracked files (unstaged deletions): {len(missing)}; omitted from bulk query.\n'
            prefix+=''.join(f'  missing: {p}\n' for p in missing[:a.limit])
            if len(missing)>a.limit:prefix+=f'  … {len(missing)-a.limit} more missing paths.\n'
    if a.read:
        output=[prefix];lrange=None
        if a.lines:
            m=re.fullmatch(r'(\d+):(\d+)',a.lines)
            if not m:raise ValueError('line range is START:END')
            lo,hi=map(int,m.groups())
            if lo<1 or hi<lo or hi-lo>1000:raise ValueError('bounded line range 1.., max 1001 lines')
            lrange=(lo,hi)
        for p in a.read:
            if p not in focused:raise ValueError(f'not in lane/focus: {p}; name a real shared dependency and escalate')
            if p in qonly and not lrange:raise ValueError(f'large manifest: use --json --id or narrow --lines: {p}')
            f=safe_file(root,p)
            if not lrange and f.stat().st_size>budget:raise ValueError(f'whole file exceeds budget, use --lines: {p}')
            lines=f.read_text(encoding='utf-8',errors='strict').splitlines()
            lo,hi=lrange or (1,len(lines));output.append(f'\n--- {p} [{lo}:{min(hi,len(lines))}] ---\n');output.append('\n'.join(f'{i}: {line}' for i,line in enumerate(lines[lo-1:hi],lo))+'\n')
        emit(''.join(output),budget)
    elif a.json:
        if a.json not in focused or not a.id:raise ValueError('use --json exact scoped file with --id exact key')
        if pathlib.PurePosixPath(a.json).suffix.lower()!='.json':raise ValueError('--json requires JSON')
        result=lookup(json.loads(safe_file(root,a.json).read_text(encoding='utf-8')),a.id.casefold(),min(a.limit,8))
        if not result:raise ValueError(f'ID not found: {a.id}')
        emit(prefix+json.dumps([{'path':p,'record':x} for p,x in result],indent=2,ensure_ascii=False),budget)
    elif a.search:
        pattern=re.compile(a.search,re.IGNORECASE);out=[prefix];count=0
        for p in focused:
            if p in qonly:continue
            f=safe_file(root,p)
            for n,line in enumerate(f.read_text(encoding='utf-8',errors='replace').splitlines(),1):
                if pattern.search(line):
                    out.append(f'{p}:{n}: {line[:250]}'+(' [line clipped]' if len(line)>250 else '')+'\n');count+=1
                    if count>=a.limit:break
            if count>=a.limit:break
        emit(''.join(out),budget)
    else:
        sizes={p:safe_file(root,p).stat().st_size for p in focused};groups=Counter()
        for p in focused:groups['/'.join(p.split('/')[:2])]+=1
        head=subprocess.check_output(['git','-C',str(root),'rev-parse','HEAD'],text=True).strip();out=[prefix,f'Checkout: {head}\nScoped tracked text: {len(focused):,} files / {sum(sizes.values()):,} bytes (metadata, not prompt bytes)\n',f'Focus: {a.focus or "none — choose a path before reading"}\n','Groups:\n']
        out.extend(f'  {p}: {n} files\n' for p,n in sorted(groups.items(),key=lambda x:(-x[1],x[0]))[:a.limit])
        if a.list or a.focus:
            out.append(f'Exact paths (up to {a.limit}):\n');out.extend(f'  {p} ({sizes[p]:,} B){" [ID query / bounded lines only]" if p in qonly else ""}\n' for p in focused[:a.limit]);
            if len(focused)>a.limit:out.append(f'  … {len(focused)-a.limit} more; narrow --focus.\n')
        out.append('No code or asset contents read. Select exact --focus/--read/--search, or --json --id.\n'); emit(''.join(out),budget)
    return 0

if __name__=='__main__':
    try:sys.exit(main())
    except (ValueError,OSError,subprocess.CalledProcessError) as exc:print(f'CONTEXT HOLD: {exc}',file=sys.stderr);sys.exit(2)
