"""Focused atomic desktop packaging tests using only synthetic project files."""
from pathlib import Path
import subprocess
import tempfile
import unittest
from unittest.mock import patch

import stage


class AtomicStageTests(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.addCleanup(self.temp.cleanup)
        self.root = Path(self.temp.name)
        self.repo = self.root / "repo"
        self.out = self.root / "output"
        self.repo.mkdir()
        self.write(self.repo / "src/project.godot", b"[application]\n")
        self.write(self.repo / "src/node.gd", b"extends Node\n")
        self.write(self.repo / "src/scene.tscn", b"[gd_scene format=3]\n")
        self.write(self.repo / "content/dialogue/sample.dialogue", b"sample")
        self.tools = self.repo / "tools"
        self.write(self.tools / "foley.py",
                   b"from pathlib import Path\nimport sys\nPath(sys.argv[1], 'generated.bin').write_bytes(b'ok')\n")
        for attr, value in (("ROOT", self.repo), ("HERE", self.tools)):
            context = patch.object(stage, attr, value)
            context.start()
            self.addCleanup(context.stop)

    def write(self, path, data):
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_bytes(data)

    def build(self):
        return stage.atomic_stage(self.out, stage.stage_into, root=self.repo)

    def no_partial(self):
        self.assertFalse(self.out.exists())
        self.assertEqual(list(self.root.glob(".lone-star-stage-*")), [])

    def test_complete_actual_stage_published_after_runtime_check(self):
        self.assertEqual(self.build(), 3)
        self.assertEqual((self.out / "node.gd").read_bytes(), (self.repo / "src/node.gd").read_bytes())
        self.assertEqual((self.out / "generated.bin").read_bytes(), b"ok")
        self.assertEqual((self.out / "content/dialogue/sample.txt").read_bytes(), b"sample")
        self.assertFalse((self.out / "content/dialogue/sample.dialogue").exists())
        self.assertIn('name="Linux"', (self.out / "export_presets.cfg").read_text())
        self.assertEqual(list(self.root.glob(".lone-star-stage-*")), [])

    def test_nested_story_books_are_packaged_without_changing_source(self):
        books = {
            "dialogue/sample.dialogue": b"sample",
            "story/talk/jo.dialogue": b"~ greeting\nJo: Welcome.\n",
            "story/talk/ticket.dialogue": b"~ greeting\nQuartermaster: Report.\n",
        }
        for name, data in books.items():
            self.write(self.repo / "content" / name, data)
        self.write(self.repo / "content/story/keep.txt", b"existing text")
        self.assertEqual(self.build(), 3)
        for name, data in books.items():
            original = self.repo / "content" / name
            staged = self.out / "content" / name
            self.assertEqual(original.read_bytes(), data)
            self.assertFalse(staged.exists())
            self.assertEqual(staged.with_suffix(".txt").read_bytes(), data)
        self.assertEqual((self.out / "content/story/keep.txt").read_bytes(), b"existing text")
        self.assertEqual(list((self.out / "content").rglob("*.dialogue")), [])

    def test_nested_alias_collision_leaves_source_and_output_untouched(self):
        book = self.repo / "content/story/talk/jo.dialogue"
        alias = book.with_suffix(".txt")
        self.write(book, b"original book")
        self.write(alias, b"existing alias")
        with self.assertRaisesRegex(FileExistsError, "Dialogue alias already exists"):
            self.build()
        self.no_partial()
        self.assertEqual(book.read_bytes(), b"original book")
        self.assertEqual(alias.read_bytes(), b"existing alias")
        self.assertEqual((self.repo / "content/dialogue/sample.dialogue").read_bytes(), b"sample")
        alias.unlink()
        self.assertEqual(self.build(), 3)
        self.assertEqual((self.out / "content/story/talk/jo.txt").read_bytes(), b"original book")

    def test_real_copy_failure_leaves_no_final_or_temp(self):
        (self.repo / "src").rename(self.repo / "missing")
        with self.assertRaises(FileNotFoundError):
            self.build()
        self.no_partial()

    def test_real_foley_subprocess_failure_leaves_retryable_output(self):
        self.write(self.tools / "foley.py", b"raise SystemExit(3)\n")
        with self.assertRaises(subprocess.CalledProcessError):
            self.build()
        self.no_partial()
        self.write(self.tools / "foley.py", b"print('synthetic foley success')\n")
        self.assertEqual(self.build(), 3)

    def test_real_runtime_byte_verification_failure_is_not_published(self):
        self.write(self.tools / "foley.py",
                   b"from pathlib import Path\nimport sys\nPath(sys.argv[1], 'node.gd').write_text('changed')\n")
        with self.assertRaisesRegex(SystemExit, "Desktop and package sources differ"):
            self.build()
        self.no_partial()
        self.assertEqual((self.repo / "src/node.gd").read_bytes(), b"extends Node\n")

    def test_preexisting_empty_and_nonempty_are_untouched(self):
        self.out.mkdir()
        with self.assertRaises(ValueError):
            self.build()
        self.assertEqual(list(self.out.iterdir()), [])
        (self.out / "owner.txt").write_bytes(b"untouched")
        with self.assertRaises(ValueError):
            self.build()
        self.assertEqual((self.out / "owner.txt").read_bytes(), b"untouched")

    def test_existing_or_dangling_output_symlink_is_refused(self):
        actual = self.root / "actual"
        actual.mkdir()
        try:
            self.out.symlink_to(actual, target_is_directory=True)
        except (OSError, NotImplementedError):
            self.skipTest("Directory symlinks unavailable")
        with self.assertRaises(ValueError):
            self.build()
        self.assertTrue(self.out.is_symlink())
        actual.rmdir()
        with self.assertRaises(ValueError):
            self.build()
        self.assertTrue(self.out.is_symlink())
        self.assertFalse(actual.exists())

    def test_source_directory_or_alias_is_refused(self):
        with self.assertRaises(ValueError):
            stage.atomic_stage(self.repo / "new", stage.stage_into, root=self.repo)
        alias = self.root / "alias"
        try:
            alias.symlink_to(self.repo, target_is_directory=True)
        except (OSError, NotImplementedError):
            self.skipTest("Directory symlinks unavailable")
        with self.assertRaises(ValueError):
            stage.atomic_stage(alias / "new", stage.stage_into, root=self.repo)
        self.assertFalse((self.repo / "new").exists())

    def test_raced_output_is_untouched_and_only_own_temp_cleaned(self):
        def build(work):
            work.mkdir()
            (work / "data").write_bytes(b"new")
            self.out.mkdir()
            (self.out / "owner.txt").write_bytes(b"untouched")
            return 1
        with self.assertRaises(FileExistsError):
            stage.atomic_stage(self.out, build, root=self.repo)
        self.assertEqual((self.out / "owner.txt").read_bytes(), b"untouched")
        self.assertEqual(list(self.root.glob(".lone-star-stage-*")), [])

    def test_final_rename_itself_never_replaces_empty_output(self):
        source = self.root / "source"
        source.mkdir()
        (source / "data").write_bytes(b"new")
        self.out.mkdir()
        with self.assertRaises(FileExistsError):
            stage.publish_no_replace(source, self.out)
        self.assertEqual(list(self.out.iterdir()), [])
        self.assertEqual((source / "data").read_bytes(), b"new")


if __name__ == "__main__":
    unittest.main()
