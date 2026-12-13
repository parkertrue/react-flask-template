"""Fail when a rule's paths: match no file, or an on-demand Claude file grows too big.

CI's Workflows job runs this. A rule in .claude/rules/ with a `paths:` block
loads only when Claude works on a file one of its globs matches: after a
rename or a moved folder a glob can match nothing, and the rule then never
loads, with nothing to say so. And a file Claude reads on demand (a
path-scoped rule, a nested CLAUDE.md, a SKILL.md) costs its whole size each
time it loads, so each stays under LIMIT bytes.

The globs are matched as Claude Code reads them, against `git ls-files`:
`**` spans folders, `*` and `?` stay within one, `{a,b}` is either. Git's own
pathspecs cannot read braces, so the matching is done here. Sizes count LF
line endings, so a CRLF checkout measures what CI measures.
"""
import re
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
RULES = ROOT / '.claude' / 'rules'
LIMIT = 30 * 1024
GLOB_LINE = re.compile(r'  - "([^"]+)"')


def glob_regex(glob):
    """The regex for a paths: glob, matched against a whole repo-relative path."""
    out, i = [], 0
    while i < len(glob):
        if glob.startswith('**/', i):
            out.append('(?:.*/)?')
            i += 3
        elif glob.startswith('**', i):
            out.append('.*')
            i += 2
        elif glob[i] == '*':
            out.append('[^/]*')
            i += 1
        elif glob[i] == '?':
            out.append('[^/]')
            i += 1
        elif glob[i] == '{':
            end = glob.index('}', i)
            out.append('(?:' + '|'.join(re.escape(part) for part in glob[i + 1:end].split(',')) + ')')
            i = end + 1
        else:
            out.append(re.escape(glob[i]))
            i += 1
    return re.compile(''.join(out))


def paths_globs(text):
    """The globs of a rule's paths: block; None for a rule without one."""
    text = text.replace('\r\n', '\n')
    if not text.startswith('---\n') or '\n---\n' not in text[3:]:
        return None
    lines = text[4:text.index('\n---\n', 3)].split('\n')
    if 'paths:' not in lines:
        if any(line.startswith('paths:') for line in lines):
            raise ValueError('paths: is not a block of `  - "<glob>"` lines')
        return None
    globs = []
    for line in lines[lines.index('paths:') + 1:]:
        if not line.startswith(' '):
            break
        match = GLOB_LINE.fullmatch(line)
        if not match:
            raise ValueError(f'paths: line {line!r} is not `  - "<glob>"`')
        globs.append(match.group(1))
    if not globs:
        raise ValueError('paths: lists no glob')
    return globs


def rule_problems(name, text, files):
    try:
        globs = paths_globs(text)
    except ValueError as error:
        return [f'{name}: {error}']
    return [f'{name}: paths: glob "{glob}" matches no tracked file, so the rule never loads'
            for glob in globs or [] if not any(glob_regex(glob).fullmatch(f) for f in files)]


def size_problem(name, data):
    size = len(data.replace(b'\r\n', b'\n'))
    if size > LIMIT:
        return f'{name}: {size} bytes, over the {LIMIT}-byte limit for a file Claude loads on demand'
    return None


def planted_failures():
    """Cases that prove each check fires, and stays quiet on a good file."""
    files = ['frontend/src/App.tsx', 'frontend/src/styles/main.css', 'backend/app/notes/models.py',
             'docker-compose.dev.yml']
    rule = '---\npaths:\n{}---\n\n# Rule\n'
    cases = [
        ('an unmatched glob', rule.format('  - "backend/gone/**"\n'), True),
        ('* crossing a folder', rule.format('  - "frontend/*.tsx"\n'), True),
        ('paths: with no glob', rule.format(''), True),
        ('an inline paths:', '---\npaths: "backend/**"\n---\n', True),
        ('a brace glob', rule.format('  - "frontend/src/**/*.{tsx,css}"\n'), False),
        ('**/ matching no folder', rule.format('  - "frontend/src/**/App.tsx"\n'), False),
        ('a * glob', rule.format('  - "backend/app/*/models.py"\n  - "docker-compose*.yml"\n'),
         False),
        ('a CRLF rule', rule.format('  - "backend/**"\n').replace('\n', '\r\n'), False),
        ('a rule without paths:', '# Always loaded\n', False),
    ]
    failures = [f'planted {label}: expected {"a failure" if fails else "a pass"}'
                for label, text, fails in cases if bool(rule_problems('x', text, files)) != fails]
    if not size_problem('x', b'x' * (LIMIT + 1)):
        failures.append('planted an oversized file: expected a failure')
    if size_problem('x', b'x\r\n' * (LIMIT // 2)):
        failures.append('planted a CRLF file at the limit: expected a pass')
    return failures


def tracked_files():
    listed = subprocess.run(['git', 'ls-files', '-z'], cwd=ROOT, capture_output=True,
                            check=True).stdout.decode('utf-8')
    return [name for name in listed.split('\0') if name]


def main():
    if failures := planted_failures():
        sys.exit('\n'.join(failures))
    files = tracked_files()
    problems, scoped, on_demand = [], 0, []
    for rule in sorted(RULES.glob('*.md')):
        name = rule.relative_to(ROOT).as_posix()
        text = rule.read_text(encoding='utf-8')
        problems += rule_problems(name, text, files)
        try:
            if paths_globs(text):
                scoped += 1
                on_demand.append(name)
        except ValueError:
            pass
    on_demand += [f for f in files if f.endswith('/CLAUDE.md')
                  or re.fullmatch(r'\.claude/skills/[^/]+/SKILL\.md', f)]
    problems += filter(None, (size_problem(f, (ROOT / f).read_bytes())
                              for f in on_demand if (ROOT / f).is_file()))
    sys.stdout.write(''.join(f'::error::{problem}\n' for problem in problems))
    if problems:
        sys.exit(f'{len(problems)} problem(s) in the Claude files')
    # Finding none means the layout changed, and this checks nothing
    if not scoped or not on_demand:
        sys.exit('no path-scoped rule or on-demand file found: has the layout changed?')
    sys.stdout.write(f'{scoped} path-scoped rules match files; {len(on_demand)} on-demand files '
                     f'are under {LIMIT} bytes\n')


if __name__ == '__main__':
    main()
