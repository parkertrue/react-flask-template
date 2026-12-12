"""Fail when a skill's frontmatter would not parse as YAML.

CI's Workflows job runs this. A SKILL.md whose frontmatter fails to parse
still loads, but with every field dropped: its description falls back to the
first line of the body, and disable-model-invocation and context: fork stop
applying, with no warning. The usual cause is a plain value holding ": " or
" #", which YAML reads as a new key or a comment.

The skills' frontmatter is one `key: value` per line, so this checks that
form with the standard library alone: every line is a key and a value, and
an unquoted value holds nothing YAML would read differently.
"""
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
SKILLS = sorted((ROOT / '.claude' / 'skills').glob('*/SKILL.md'))
REQUIRED = ('name', 'description')
LINE = re.compile(r'([a-z][a-z-]*): (.+)')
# A plain value may not start with one of YAML's indicators
INDICATORS = tuple('[]{},&*!|>%@`"\'#')


def problems_in(text):
    text = text.replace('\r\n', '\n')
    if not text.startswith('---\n') or '\n---\n' not in text[3:]:
        return ['no frontmatter between --- lines']
    block = text[4:text.index('\n---\n', 3)]
    problems, keys = [], set()
    for number, line in enumerate(block.split('\n'), 2):
        match = LINE.fullmatch(line)
        if not match:
            problems.append(f'line {number}: not a `key: value` line')
            continue
        key, value = match.groups()
        keys.add(key)
        if value[0] in '"\'':
            if value[-1] != value[0] or len(value) < 2:
                problems.append(f'line {number}: {key} opens a quote it does not close')
        elif ': ' in value or ' #' in value or value.startswith(INDICATORS):
            problems.append(f'line {number}: {key} needs quotes (": ", " #" or a leading '
                            f'indicator change what YAML reads)')
    problems += [f'no {key}' for key in REQUIRED if key not in keys]
    return problems


def main():
    if not SKILLS:
        sys.exit('no .claude/skills/*/SKILL.md found: has the layout changed?')
    failures = [f'{skill.relative_to(ROOT).as_posix()}: {problem}'
                for skill in SKILLS for problem in problems_in(skill.read_text(encoding='utf-8'))]
    sys.stdout.write(''.join(f'::error::{failure}\n' for failure in failures))
    if failures:
        sys.exit(f'{len(failures)} problem(s) in skill frontmatter')
    sys.stdout.write(f'{len(SKILLS)} skills have frontmatter that parses\n')


if __name__ == '__main__':
    main()
