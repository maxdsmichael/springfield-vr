# Run: python tools/roadmap.py     (after changing a table in ROADMAP.md)
# ROADMAP.md lists every place as a block that folds shut, with its rooms in tables. This writes each
# block's one-line summary from the ticks in its tables, and copies the blocks into README.md between
# its two "status" marks, so the counts and the README never fall behind the tables.
#   python tools/roadmap.py --check    changes nothing; fails if either file is behind (the tests run this)
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
STEPS = ('shells', 'designed', 'furnished', 'working')   # the tick columns that are counted, in table order
BLOCK = re.compile(r'<details( open)?>\n<summary>(.*?)</summary>\n(.*?)</details>\n', re.S)
MARKS = re.compile(r'(<!-- status:start -->\n).*?(<!-- status:end -->)', re.S)


def summary(old: str, body: str) -> str:
    """The place's name in bold, kept as written, then what its tables add up to."""
    name = re.match(r'<b>.*?</b>', old).group(0)
    rows = [[cell.strip() for cell in line.split('|')[2:]] for line in body.splitlines()
            if line.startswith('| ') and not line.startswith(('| Room', '| Place'))]
    counts = [sum(row[i] == '✅' for row in rows) for i in range(len(STEPS))]
    done = ', '.join('%d %s' % (n, step) for n, step in zip(counts, STEPS) if n)
    what = 'places' if '| Place |' in body else 'rooms'   # the table's own first heading says which
    return '%s — %d %s: %s' % (name, len(rows), what, done or 'not started')


def main(check: bool = False) -> int:
    roadmap = (ROOT / 'ROADMAP.md').read_text(encoding='utf-8')
    readme = (ROOT / 'README.md').read_text(encoding='utf-8')
    new_roadmap = BLOCK.sub(lambda m: '<details%s>\n<summary>%s</summary>\n%s</details>\n'
                            % (m.group(1) or '', summary(m.group(2), m.group(3)), m.group(3)), roadmap)
    blocks = '\n'.join(m.group(0) for m in BLOCK.finditer(new_roadmap))
    assert blocks and MARKS.search(readme), 'ROADMAP.md needs <details> blocks and README.md its status marks'
    new_readme = MARKS.sub(lambda m: m.group(1) + '\n' + blocks + '\n' + m.group(2), readme)
    if check:
        behind = [name for name, old, new in (('ROADMAP.md', roadmap, new_roadmap), ('README.md', readme, new_readme)) if old != new]
        if behind:
            print('behind its tables: %s. Run: python tools/roadmap.py' % ', '.join(behind))
        return 1 if behind else 0
    (ROOT / 'ROADMAP.md').write_text(new_roadmap, encoding='utf-8', newline='\n')
    (ROOT / 'README.md').write_text(new_readme, encoding='utf-8', newline='\n')
    for m in BLOCK.finditer(new_roadmap):
        print(re.sub(r'</?b>', '', m.group(2)))
    return 0


if __name__ == '__main__':
    sys.exit(main('--check' in sys.argv))
