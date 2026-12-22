#!/usr/bin/env python3
"""
mkfont249: MacPaint's own font, 249, for LisaPaint, as Pascal.

    python3 mkfont249.py font249.txt OUT.TEXT

font249.txt (src/font249.txt) has the glyphs, of our own design: the tool
palette, the cursors and their masks. The 32 brushes, chars 120 to 151,
are made here: MacPaint's brush n is char 120 + n, and its brush chooser
shows them in 8 columns of 4, n = row + 4 * column.

OUT is a procedure, MakeGlyphs, which gives each glyph to UMacTB's
G(ch, row0, ..., row15), a row an INTEGER with the leftmost pixel in its
top bit.
"""
import math
import re
import sys

SIZE = 16
MAX_GLYPHS = 96         # UMacTB's room for them


def parse(path):
    glyphs = {}
    fills = []
    lines = open(path).read().split('\n')
    i = 0
    while i < len(lines):
        line = lines[i].strip()
        i += 1
        if not line or line.startswith('#'):
            continue
        m = re.match(r'char\s+(\d+)\s*(=\s*(fill\s+(\d+)|all|none))?', line)
        if not m:
            sys.exit('font249: what is %r?' % line)
        ch = int(m.group(1))
        if m.group(4):
            fills.append((ch, int(m.group(4))))
        elif m.group(3) == 'all':
            glyphs[ch] = [[1] * SIZE for _ in range(SIZE)]
        elif m.group(3) == 'none':
            glyphs[ch] = [[0] * SIZE for _ in range(SIZE)]
        else:
            rows = lines[i:i + SIZE]
            i += SIZE
            if len(rows) < SIZE or any(len(r) != SIZE or set(r) - set('.#') for r in rows):
                sys.exit('font249: char %d needs %d rows of %d . or #' % (ch, SIZE, SIZE))
            glyphs[ch] = [[1 if c == '#' else 0 for c in r] for r in rows]
    for ch, of in fills:
        glyphs[ch] = filled(glyphs[of])
    return glyphs


def filled(g):
    """An outline and what it closes: all but what a 4-connected flood
    reaches from the border over white"""
    out = [[False] * SIZE for _ in range(SIZE)]
    todo = [(r, c) for r in range(SIZE) for c in range(SIZE)
            if (r in (0, SIZE - 1) or c in (0, SIZE - 1)) and not g[r][c]]
    while todo:
        r, c = todo.pop()
        if 0 <= r < SIZE and 0 <= c < SIZE and not g[r][c] and not out[r][c]:
            out[r][c] = True
            todo += [(r + 1, c), (r - 1, c), (r, c + 1), (r, c - 1)]
    return [[0 if out[r][c] else 1 for c in range(SIZE)] for r in range(SIZE)]


def shape(kind, size):
    g = [[0] * SIZE for _ in range(SIZE)]
    start = SIZE // 2 - size // 2
    centre = start + size / 2
    for r in range(SIZE):
        for c in range(SIZE):
            x, y = c + 0.5 - centre, r + 0.5 - centre
            inside = start <= c < start + size and start <= r < start + size
            if kind == 'square':
                on = inside
            elif kind == 'round':
                on = x * x + y * y <= (size / 2) ** 2
            elif kind == 'ring':
                d = math.hypot(x, y)
                on = size / 2 - 1.2 <= d <= size / 2
            elif kind == 'across':
                on = inside and r == SIZE // 2
            elif kind == 'down':
                on = inside and c == SIZE // 2
            elif kind == 'rising':
                on = inside and (c - start) == (start + size - 1 - r)
            elif kind == 'falling':
                on = inside and (c - start) == (r - start)
            g[r][c] = 1 if on else 0
    return g


# the brushes, a column of 4 at a time: brush 7, the first one, is a small
# round one, as MacPaint's was
COLUMNS = [
    [('square', 16), ('square', 12), ('square', 8), ('square', 4)],
    [('round', 12), ('round', 8), ('round', 6), ('round', 4)],
    [('across', 12), ('across', 8), ('across', 5), ('across', 2)],
    [('down', 12), ('down', 8), ('down', 5), ('down', 2)],
    [('rising', 12), ('rising', 8), ('rising', 5), ('rising', 3)],
    [('falling', 12), ('falling', 8), ('falling', 5), ('falling', 3)],
    [('round', 3), ('round', 2), ('square', 2), ('square', 1)],
    [('ring', 14), ('ring', 10), ('ring', 7), ('square', 3)],
]


def brushes(glyphs):
    for col, column in enumerate(COLUMNS):
        for row, (kind, size) in enumerate(column):
            ch = 120 + row + 4 * col
            if ch == 120:
                continue        # "all", from font249.txt: the eraser's mask
            glyphs[ch] = shape(kind, size)


def word(bits):
    v = 0
    for b in bits:
        v = v * 2 + b
    return v - 65536 if v >= 32768 else v


def main(src, dst):
    glyphs = parse(src)
    brushes(glyphs)
    if len(glyphs) > MAX_GLYPHS:
        sys.exit('font249: %d glyphs, room for %d' % (len(glyphs), MAX_GLYPHS))
    out = ['{ PAINT/FONT249.TEXT: MacPaint\'s font 249, of our own design, made by',
           '  scripts/host/mkfont249.py from src/font249.txt }', '',
           'PROCEDURE MakeGlyphs;', 'BEGIN']
    for ch in sorted(glyphs):
        rows = ', '.join(str(word(r)) for r in glyphs[ch])
        out.append('    G(%d, %s);' % (ch, rows))
    out += ['END;', '']
    with open(dst, 'w', newline='\n') as f:
        f.write('\n'.join(out))


if __name__ == '__main__':
    if len(sys.argv) != 3:
        sys.exit(__doc__)
    main(*sys.argv[1:])
