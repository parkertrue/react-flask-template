"""Fail when a citation of docs/decisions/ names a file that doesn't exist.

CI's Workflows job runs this. Code comments and docs cite a decision by its
area file, as (docs/decisions/rate-limits.md), and the area files cite each
other by bare name. Renaming or merging an area file would otherwise leave
every citation of it pointing nowhere, with nothing to say so. Whether the
cited file still holds the entry is /audit-docs's to check.
"""
import re
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
DECISIONS = ROOT / 'docs' / 'decisions'
# A citation from anywhere in the repository
CITATION = re.compile(r'docs/decisions/([\w.-]+\.md)')
# Inside docs/decisions/, another area file named in backticks
SIBLING = re.compile(r'`([a-z][\w-]*\.md)`')


def tracked_files():
    listed = subprocess.run(['git', 'ls-files', '-z'], cwd=ROOT, capture_output=True,
                            check=True).stdout.decode('utf-8')
    return [ROOT / name for name in listed.split('\0') if name]


def main():
    if not (DECISIONS / 'README.md').is_file():
        sys.exit('no docs/decisions/README.md: has the layout changed?')
    problems, citations = [], 0
    for path in tracked_files():
        if not path.is_file():
            continue
        try:
            text = path.read_text(encoding='utf-8')
        except UnicodeDecodeError:
            continue
        sibling = path.parent == DECISIONS
        for number, line in enumerate(text.splitlines(), 1):
            names = CITATION.findall(line) + (SIBLING.findall(line) if sibling else [])
            for name in names:
                citations += 1
                if not (DECISIONS / name).is_file():
                    problems.append(f'{path.relative_to(ROOT).as_posix()}:{number}: '
                                    f'cites docs/decisions/{name}, which does not exist')
    sys.stdout.write(''.join(f'::error::{p}\n' for p in problems))
    if problems:
        sys.exit(f'{len(problems)} citation(s) of a missing decisions file')
    # Finding none means the citations changed form, and this checks nothing
    if not citations:
        sys.exit('no docs/decisions/ citation found: has their form changed?')
    sys.stdout.write(f'{citations} citations of docs/decisions/ name files that exist\n')


if __name__ == '__main__':
    main()
