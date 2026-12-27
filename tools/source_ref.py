"""Inspect or check out a pinned pre-integration source without switching this checkout."""
import argparse
import csv
from pathlib import Path
import re
import subprocess

ROOT = Path(__file__).resolve().parents[1]


def git(*args, check=True):
    return subprocess.run(['git', *args], cwd=ROOT, check=check)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('source', help='exact branch name or original PR number')
    parser.add_argument('--worktree', type=Path, help='create a new detached sibling checkout')
    args = parser.parse_args()
    with (ROOT / 'docs/agents/sources.tsv').open(encoding='utf-8') as f:
        rows = [r for r in csv.DictReader(f, delimiter='\t')
                if args.source == r['branch'] or (r['pr'] and args.source == r['pr'])]
    if len(rows) != 1:
        parser.error('Expected one pinned source. See docs/agents/sources.tsv')
    row = rows[0]
    sha = row['sha']
    if not re.fullmatch('[0-9a-f]{40}', sha):
        parser.error('Invalid commit ID')
    for key, value in row.items():
        if value:
            print(key, value)
    if not args.worktree:
        return
    target = args.worktree.resolve()
    if target.exists() or ROOT in target.parents:
        parser.error('Use a new path outside this checkout')
    if git('cat-file', '-e', sha + '^{commit}', check=False).returncode:
        git('fetch', '--no-tags', 'origin', sha)
    git('worktree', 'add', '--detach', str(target), sha)


if __name__ == '__main__':
    main()
