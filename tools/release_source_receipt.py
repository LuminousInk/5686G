"""Read-only public source/evidence receipt before an owner or desktop staging run.

This is provenance, not native QA, private asset qualification or a release gate
replacement. Never enumerate or read untracked optional owner assets.
"""
import argparse
import hashlib
import json
import os
from pathlib import Path, PurePosixPath
import re
import subprocess
import sys

ROOT = Path(__file__).resolve().parents[1]
INPUT_ROOTS = ("assets/materials", "src", "content/zones", "content/assets")
REPORTS = {
    "artifacts/phase3_budget.json": "pass",
    "artifacts/world_budget.json": "passed",
}
SOURCE_SCOPE = ("src", "content", "tools", "assets", *REPORTS)
BYTE_SCOPE = ("src", "content", "tools", "assets/materials", *REPORTS)
HEX40 = re.compile(r"[0-9a-f]{40}")
MATERIALS_LINK = PurePosixPath("src/rendering/materials")
MATERIALS_TARGET = PurePosixPath("assets/materials/roundhouse")
MATERIALS_LINK_TEXT = "../../assets/materials/roundhouse"
MATERIALS_LINK_BLOB = "907d6084c5ea1eb28a2e31d94dd4f6d54cccd20a"


class ReceiptError(Exception):
    """The exact public source/evidence cannot be established."""


def git(root, *args, check=True):
    result = subprocess.run(
        ["git", "--no-optional-locks", "-C", str(root), *args],
        stdout=subprocess.PIPE, stderr=subprocess.PIPE, check=False,
    )
    if check and result.returncode != 0:
        raise ReceiptError("Git command failed: " + args[0])
    return result


def parse_tree(raw):
    entries = {}
    for row in raw.split(b"\0"):
        if not row:
            continue
        try:
            meta, name = row.split(b"\t", 1)
            mode, kind, oid = meta.decode("ascii").split()
            path = PurePosixPath(name.decode("utf-8"))
        except (ValueError, UnicodeError) as error:
            raise ReceiptError("Invalid tracked tree entry") from error
        if path.is_absolute() or ".." in path.parts or path in entries:
            raise ReceiptError("Invalid or duplicate tracked path")
        link = mode == "120000" and path == MATERIALS_LINK and oid == MATERIALS_LINK_BLOB
        if kind != "blob" or (mode not in {"100644", "100755"} and not link) or not HEX40.fullmatch(oid):
            raise ReceiptError("Non-regular tracked source entry: " + path.as_posix())
        entries[path] = (oid, mode)
    return entries


def public_path(root, path):
    target = root.joinpath(*path.parts)
    if target.is_symlink() or not target.is_file() or not target.resolve().is_relative_to(root):
        raise ReceiptError("Missing or non-regular tracked file: " + path.as_posix())
    return target


def file_sha256(path):
    digest = hashlib.sha256()
    with path.open("rb") as source:
        for chunk in iter(lambda: source.read(1024 * 1024), b""):
            digest.update(chunk)
    return digest.digest()


def read_public_blob(root, batch, path, oid, mode):
    """Hash bytes from the immutable Git object; compare actual tracked bytes."""
    batch.stdin.write(oid.encode("ascii") + b"\n")
    batch.stdin.flush()
    fields = batch.stdout.readline().split()
    if len(fields) != 3 or fields[0].decode("ascii") != oid or fields[1] != b"blob":
        raise ReceiptError("Unable to read tracked Git blob")
    try:
        remaining = int(fields[2])
    except ValueError as error:
        raise ReceiptError("Invalid tracked Git blob size") from error
    digest = hashlib.sha256()
    while remaining:
        chunk = batch.stdout.read(min(remaining, 1024 * 1024))
        if not chunk:
            raise ReceiptError("Truncated tracked Git blob")
        digest.update(chunk)
        remaining -= len(chunk)
    if batch.stdout.read(1) != b"\n":
        raise ReceiptError("Invalid tracked Git blob delimiter")
    value = digest.digest()
    if mode == "120000":
        # The existing public rendering/materials alias is a Git directory
        # link. Verify its own bytes, never traverse it or inspect untracked
        # descendants; the actual assets/materials tree is verified directly.
        target = root.joinpath(*path.parts)
        destination = root.joinpath(*MATERIALS_TARGET.parts)
        if path != MATERIALS_LINK or not target.is_symlink():
            raise ReceiptError("Expected the original tracked materials directory link")
        link = os.readlink(target)
        if link != MATERIALS_LINK_TEXT or target.resolve() != destination or not target.is_dir():
            raise ReceiptError("Tracked materials link has an unexpected target")
        if hashlib.sha256(os.fsencode(link)).digest() != value:
            raise ReceiptError("Tracked materials link byte mismatch")
        return None
    if file_sha256(public_path(root, path)) != value:
        raise ReceiptError("Tracked public source byte mismatch: " + path.as_posix())
    return value


def render_inputs(root, entries):
    """Match evidence.inputs() for a clean public POSIX checkout.

    Git tree paths are sorted by path components, not raw slash-delimited text.
    Keep the original input root order and skip the same sidecars/test folders.
    Unlike the renderer's actual worktree hash, ignored owner assets are absent.
    """
    digest = hashlib.sha256()
    count = 0
    values = {}
    report_paths = {PurePosixPath(name) for name in REPORTS}
    with subprocess.Popen(
        ["git", "--no-optional-locks", "-C", str(root), "cat-file", "--batch"],
        stdin=subprocess.PIPE, stdout=subprocess.PIPE, stderr=subprocess.DEVNULL,
    ) as batch:
        try:
            # Verify all committed source/content/tool bytes, including test
            # and UID sidecars, without reading any untracked owner file.
            for path in sorted(p for p in entries if p not in report_paths):
                oid, mode = entries[path]
                value = read_public_blob(root, batch, path, oid, mode)
                if value is not None:
                    values[path] = value
                elif not any(p.is_relative_to(MATERIALS_TARGET) for p in entries):
                    raise ReceiptError("Tracked materials link lacks a committed target")
            batch.stdin.close()
            if batch.wait() != 0:
                raise ReceiptError("Unable to finish tracked Git blob verification")
        finally:
            if batch.poll() is None:
                batch.kill()
                batch.wait()
    for name in INPUT_ROOTS:
        prefix = PurePosixPath(name)
        for path in sorted(p for p in values if p.is_relative_to(prefix)):
            if ".godot" in path.parts or "tests" in path.parts:
                continue
            if path.suffix in {".uid", ".import"}:
                continue
            digest.update(path.as_posix().encode("utf-8") + b"\0")
            digest.update(values[path])
            count += 1
    if not count:
        raise ReceiptError("No committed render inputs")
    return digest.hexdigest(), count, len(entries) - len(report_paths.intersection(entries))


def receipt(checkout, expected):
    if not HEX40.fullmatch(expected):
        raise ReceiptError("Supply the full 40-character expected commit SHA")
    root = Path(checkout).resolve()
    top = git(root, "rev-parse", "--show-toplevel").stdout.decode("utf-8").strip()
    if Path(top).resolve() != root:
        raise ReceiptError("Use the root of the intended Git checkout")
    head = git(root, "rev-parse", "HEAD").stdout.decode("ascii").strip()
    if head != expected:
        raise ReceiptError("Checkout HEAD differs from the expected source commit")
    tree = git(root, "rev-parse", "HEAD^{tree}").stdout.decode("ascii").strip()
    if not HEX40.fullmatch(tree):
        raise ReceiptError("Invalid checkout tree identity")
    clean = git(root, "diff", "--quiet", "--no-ext-diff", "--no-textconv",
                "HEAD", "--", *SOURCE_SCOPE, check=False)
    if clean.returncode != 0:
        raise ReceiptError("Tracked runtime, tooling, content or report changes present")
    flags = git(root, "ls-files", "-v", "-z", "--", *SOURCE_SCOPE).stdout
    if any(row[:1] == b"S" or row[:1].islower() for row in flags.split(b"\0") if row):
        raise ReceiptError("Hidden tracked source changes are not permitted")
    entries = parse_tree(git(root, "ls-tree", "-r", "-z", "--full-tree", head,
                             "--", *BYTE_SCOPE).stdout)
    source_digest, count, checked = render_inputs(root, entries)
    reports = {}
    for name, flag in REPORTS.items():
        path = PurePosixPath(name)
        entry = entries.get(path)
        if entry is None:
            raise ReceiptError("Missing committed numerical report: " + name)
        oid, _mode = entry
        raw = git(root, "cat-file", "blob", oid).stdout
        if public_path(root, path).read_bytes() != raw:
            raise ReceiptError("Tracked numerical report byte mismatch: " + name)
        try:
            report = json.loads(raw)
        except (ValueError, UnicodeError) as error:
            raise ReceiptError("Invalid numerical report: " + name) from error
        if not isinstance(report, dict) or report.get(flag) is not True or \
                report.get("render_inputs_sha256") != source_digest or \
                not isinstance(report.get("hardware_tested"), bool):
            raise ReceiptError("Stale or unsuccessful committed numerical report: " + name)
        reports[path.name] = {
            "git_blob": oid,
            "sha256": hashlib.sha256(raw).hexdigest(),
            "hardware_tested": report["hardware_tested"],
        }
    # Recheck the identity after reading; never produce a receipt for a moving ref.
    if git(root, "rev-parse", "HEAD").stdout.decode("ascii").strip() != head or \
            git(root, "diff", "--quiet", "--no-ext-diff", "--no-textconv",
                "HEAD", "--", *SOURCE_SCOPE, check=False).returncode != 0:
        raise ReceiptError("Tracked source changed during the preflight")
    return {
        "scope": "committed_public_source_only",
        "source_commit": head,
        "source_tree": tree,
        "render_inputs_sha256": source_digest,
        "tracked_render_files": count,
        "tracked_source_files": checked,
        "reports": reports,
        "private_assets_verified": False,
        "native_runtime_verified": False,
    }


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--expect", required=True, help="Full expected Git commit SHA")
    parser.add_argument("--checkout", type=Path, default=ROOT, help="Git checkout root")
    args = parser.parse_args()
    try:
        value = receipt(args.checkout, args.expect)
    except ReceiptError as error:
        print("HOLD: " + str(error), file=sys.stderr)
        return 1
    except (OSError, UnicodeError, ValueError):
        print("HOLD: unable to inspect exact tracked public source", file=sys.stderr)
        return 1
    print(json.dumps(value, sort_keys=True))
    return 0


if __name__ == "__main__":
    sys.exit(main())
