#!/usr/bin/env python3
"""Deterministic read-only routing tests; no import of game/assets."""
import argparse
import json
import pathlib
import subprocess
import sys
import tempfile
import unittest
import agent_context as scope

class RoutingTests(unittest.TestCase):
    def call(self, *args, ok=True):
        p=subprocess.run([sys.executable,str(self.cli),*args,'--repo',str(self.root),'--config',str(self.config)],capture_output=True,text=True,check=False)
        self.assertEqual(p.returncode,0 if ok else 2,p.stdout+p.stderr)
        return p.stdout+p.stderr
    def test_five_lanes_disjoint_from_raw_history_vendor_defaults(self):
        cfg=json.loads(self.config.read_text()); paths=scope.tracked(self.root)
        for name,lane in cfg['lanes'].items():
            scoped=scope.scope_for(paths,cfg,lane)
            self.assertTrue(scoped,name)
            self.assertFalse(any(any(scope.matches(p,x) for x in cfg['always_exclude']) for p in scoped),name)
            self.assertTrue(all(pathlib.PurePosixPath(p).suffix.lower() in scope.TEXT for p in scoped),name)
        self.assertIn('content/story/quests.json',scope.scope_for(paths,cfg,cfg['lanes']['story']))
        self.assertNotIn('content/zones/city_atlas.json',scope.scope_for(paths,cfg,cfg['lanes']['story']))
    def test_default_is_metadata_only_and_deterministic(self):
        a=self.call('soft');b=self.call('soft');self.assertEqual(a,b);self.assertIn('No code or asset contents read',a);self.assertLess(len(a.encode()),18000)
    def test_focus_and_bounded_read(self):
        a=self.call('soft','--focus','src/rendering','--limit','5');self.assertIn('src/rendering/lighting.gd',a);self.assertNotIn('src/archive/',a)
        a=self.call('story','--read','src/story/news.gd','--lines','1:12');self.assertIn('class_name News',a);self.assertNotIn('13:',a)
    def test_large_manifest_and_cross_lane_rejected(self):
        self.assertIn('large manifest',self.call('world','--read','content/zones/city_atlas.json',ok=False))
        self.assertIn('not in lane',self.call('story','--read','content/zones/city_atlas.json',ok=False))
        self.assertIn('requires a reason',self.call('story','--escalate','src/gameplay/armory.gd',ok=False))
        self.assertIn('excluded',self.call('story','--escalate','CODEX_CHECKPOINTS.md','--reason','old files',ok=False))
    def test_exact_query_and_explicit_escalation(self):
        a=self.call('world','--json','content/zones/i35_corridor.json','--id','temple');self.assertIn('Brazos Boneyard',a);self.assertNotIn('San Antone',a)
        a=self.call('story','--read','src/gameplay/armory.gd','--lines','1:2','--escalate','src/gameplay/armory.gd','--reason','quest weapon contract');self.assertIn('Named escalation',a)
    def test_bounded_search(self):
        a=self.call('hard','--search','func reload','--focus','src/gameplay','--limit','5');self.assertIn('reload_weapon',a);self.assertLess(len(a.encode()),18000)

    def synthetic_repo(self, root):
        def git(*args):
            return subprocess.run(['git','-C',str(root),*args],check=True,capture_output=True,text=True)
        git('init','-q')
        paths={}
        for name,data in {
            'a.gd':'func sample_needle():\n\tpass\n',
            'b.gd':'func other():\n\tpass\n',
            'c.json':'{"id":"sample"}\n',
        }.items():
            path=root/'src/gameplay'/name
            path.parent.mkdir(parents=True,exist_ok=True)
            path.write_text(data)
            paths[name]=path
        git('add','.')
        git('-c','user.name=Routing Fixture','-c','user.email=fixture@example.invalid','commit','-qm','synthetic tracked files')
        return paths,git

    def synthetic_call(self, root, *args, ok=True):
        p=subprocess.run([sys.executable,str(self.cli),'hard','--repo',str(root),'--config',str(self.config),'--focus','src/gameplay',*args],capture_output=True,text=True,check=False)
        self.assertEqual(p.returncode,0 if ok else 2,p.stdout+p.stderr)
        return p.stdout+p.stderr

    def test_bulk_missing_tracked_paths_reported_explicit_access_refused(self):
        with tempfile.TemporaryDirectory() as path:
            root=pathlib.Path(path)
            paths,git=self.synthetic_repo(root)
            self.assertNotIn('Missing tracked files',self.synthetic_call(root,'--list'))
            self.assertIn('sample_needle',self.synthetic_call(root,'--search','sample_needle'))
            paths['b.gd'].unlink()
            paths['c.json'].unlink()
            self.assertEqual(set(git('ls-files','--deleted').stdout.splitlines()),{'src/gameplay/b.gd','src/gameplay/c.json'})
            for args in [('--list',),('--search','sample_needle')]:
                out=self.synthetic_call(root,*args)
                self.assertIn('Missing tracked files (unstaged deletions): 2',out)
                self.assertIn('missing: src/gameplay/b.gd',out)
                self.assertIn('missing: src/gameplay/c.json',out)
                self.assertIn('src/gameplay/a.gd',out)
            self.assertIn('not an ordinary in-repo file',self.synthetic_call(root,'--read','src/gameplay/b.gd',ok=False))
            self.assertIn('not an ordinary in-repo file',self.synthetic_call(root,'--json','src/gameplay/c.json','--id','sample',ok=False))
            self.assertIn('not an ordinary in-repo file',self.synthetic_call(root,'--escalate','src/gameplay/b.gd','--reason','fixture',ok=False))

    def test_bulk_nonregular_and_dangling_symlink_still_fail(self):
        with tempfile.TemporaryDirectory() as path:
            root=pathlib.Path(path)
            paths,_=self.synthetic_repo(root)
            blocked=paths['b.gd']
            blocked.unlink()
            blocked.mkdir()
            self.assertIn('not an ordinary in-repo file',self.synthetic_call(root,'--list',ok=False))
            self.assertIn('not an ordinary in-repo file',self.synthetic_call(root,'--search','sample_needle',ok=False))
            blocked.rmdir()
            try:
                blocked.symlink_to(root/'not-present')
            except (OSError,NotImplementedError):
                self.skipTest('Directory symlinks unavailable')
            self.assertIn('not an ordinary in-repo file',self.synthetic_call(root,'--list',ok=False))
            self.assertIn('not an ordinary in-repo file',self.synthetic_call(root,'--search','sample_needle',ok=False))

if __name__=='__main__':
    ap=argparse.ArgumentParser(); ap.add_argument('--repo',type=pathlib.Path,default=pathlib.Path(__file__).resolve().parent.parent); ap.add_argument('--config',type=pathlib.Path,default=scope.DEFAULT_CONFIG); args=ap.parse_args(); RoutingTests.root=args.repo.resolve();RoutingTests.config=args.config.resolve();RoutingTests.cli=pathlib.Path(scope.__file__).resolve(); unittest.main(argv=[sys.argv[0]])
