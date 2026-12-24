#!/usr/bin/env python3
"""checkimage: tells if a document came back as it was painted.

    python3 checkimage.py PAINTED.png REOPENED.png

Both are izlisa screenshots of LisaPaint with a new document's window where
the Office System puts it. Exits with 1 if the painting area is not the same
in both, or if it is blank.
"""
import struct
import sys
import zlib

# MacPaint's painting area, inside its frame
AREA = (84, 62, 496, 298)


def gray(png):
    """The rows of 8-bit gray pixels of an izlisa screenshot"""
    raw = open(png, 'rb').read()
    i, idat, w, h = 8, b'', 0, 0
    while i < len(raw):
        n, kind = struct.unpack('>I4s', raw[i:i + 8])
        chunk = raw[i + 8:i + 8 + n]
        if kind == b'IHDR':
            w, h, depth, colour = struct.unpack('>IIBB', chunk[:10])
            if (depth, colour) != (8, 0):
                sys.exit('checkimage: %s is not 8-bit gray' % png)
        elif kind == b'IDAT':
            idat += chunk
        i += 12 + n
    data = zlib.decompress(idat)
    rows, prev = [], bytearray(w)
    for y in range(h):
        kind = data[y * (w + 1)]
        row = bytearray(data[y * (w + 1) + 1:(y + 1) * (w + 1)])
        for x in range(w):
            a = row[x - 1] if x else 0
            b = prev[x]
            c = prev[x - 1] if x else 0
            if kind == 1:
                row[x] = (row[x] + a) & 255
            elif kind == 2:
                row[x] = (row[x] + b) & 255
            elif kind == 3:
                row[x] = (row[x] + (a + b) // 2) & 255
            elif kind == 4:
                pa, pb, pc = abs(b - c), abs(a - c), abs(a + b - 2 * c)
                p = a if pa <= pb and pa <= pc else b if pb <= pc else c
                row[x] = (row[x] + p) & 255
        rows.append(row)
        prev = row
    return rows


def main(painted, reopened):
    x1, y1, x2, y2 = AREA
    one, two = ([bytes(row[x1:x2]) for row in gray(png)[y1:y2]]
                for png in (painted, reopened))
    black = sum(v < 128 for row in one for v in row)
    if not 1000 < black < 50000:
        sys.exit('checkimage: %s has no picture: %d black pixels' % (painted, black))
    wrong = sum(a != b for r, s in zip(one, two) for a, b in zip(r, s))
    if wrong:
        sys.exit('checkimage: %d pixels of %s are not those of %s' % (wrong, reopened, painted))
    print('The document came back as it was painted: %d black pixels' % black)


if __name__ == '__main__':
    if len(sys.argv) != 3:
        sys.exit(__doc__)
    main(*sys.argv[1:])
