#!/usr/bin/env python3
"""
macpaint2lisa: MacPaint's assembly language (PaintAsm.a), for the Lisa
Workshop's assembler and a LisaPaint without the Macintosh.

    python3 macpaint2lisa.py PaintAsm.a OUT.TEXT

MacPaint was assembled by this same assembler, on a Lisa, so its syntax
stays as it is. What changes:

- The Macintosh includes (MAC:...) give way to the Lisa's QuickDraw
  equates, QD/GRAFTYPES.TEXT of Workshop diskette 9: what the routines
  kept here need of them is the layout of a Rect and of a BitMap.
- Only the routines that work on bitmaps and numbers are kept (KEEP). The
  rest call the Macintosh's File Manager, Menu Manager or ROM, or set its
  low-memory globals: LisaPaint does that its own way.
- screenRow, the Macintosh's global with the bytes in a row of the screen,
  is the constant 90: MacPaint's "screen" here is an offscreen bitmap as
  wide as the Lisa's screen, 720 pixels. FatToScrn has the Lisa's loop
  for it already (MacPaint ran on the Lisa under MacWorks); its test of
  screenRow is taken out.
- The screen is not the screen, so there is no cursor to keep off it:
  ShieldWindow, HideCursor and ShowCursor are routines that return at once
  (at the end of the file), and AntsToScrn does not look at the cursor's
  rectangle, the Macintosh's CrsrRect.
- CalcEdges put its buffer of a row where it had just saved its caller's
  registers, and gave them back overwritten: MacPaint's Pascal kept nothing
  in them, but the ToolKit does, and the tool failed. The buffer is in the
  space that its LINK makes for it.
- PixelTrue set the low word of D1 and indexed with all of it: with
  something left in the high word it read far from the bitmap, which the
  Macintosh let pass, but not the Lisa's memory protection. It indexes with
  the word.
"""
import re
import sys

KEEP = """
PixelTrue Stretch2x Trunc8 MapSym EqualString ExpandPat DrawBrush NearPt
HToneRow SampleBits DeleteChar AppendChar TrimBBox Min Max PinWord SwapBool
EqualLongs CopyLongs GetSelPat CalcEdges InvertChunk AntsToScrn MASKIT
VertSeed InvertBuf ZeroBuf ZeroMem ZeroFat ScrnToBuf BufToScrn BufToBuf
BufOrBuf BufXorBuf BufAndBuf SwapBuf FatToScrn VFlipBuf HFlipBuf RotBuf
""".split()

SCREEN_ROW = 90

# names of the cursor routines, which the Lisa's libraries may have too, and
# of Min and Max, which the ToolKit has (macpaintp2lisa.py renames MacPaint's
# calls of them)
RENAME = {'SHIELDWINDOW': 'LPSHIELD', 'HIDECURSOR': 'LPHIDE',
          'SHOWCURSOR': 'LPSHOW', 'MIN': 'MPMIN', 'MAX': 'MPMAX'}

HEADER = """; PAINT/PAINTASM.TEXT: MacPaint's PaintAsm, by Bill Atkinson, for LisaPaint:
; made by scripts/host/macpaint2lisa.py from MacPaint 1.3's PaintAsm.a
; (Copyright 1984 Apple Inc., for non-commercial use)

          .INCLUDE QD/GRAFTYPES.TEXT

"""

STUBS = """

          .SEG '        '
;------------------------------------------------------
;
;  The cursor shielding of MacPaint's routines, which here draw offscreen
;
          .PROC LPSHIELD
          .DEF  LPHIDE,LPSHOW
LPHIDE
LPSHOW    RTS

          .END
"""


def units(lines):
    """The file cut before each .SEG or .PROC/.FUNC line: (name, lines),
    name None for a piece that is not a routine"""
    out = []
    cur_name, cur = None, []
    for line in lines:
        code = line.split(';')[0]
        m = re.match(r'\s+\.(SEG|PROC|FUNC)\b\s*(\S*)', code, re.I)
        if m and m.group(1).upper() == 'SEG':
            out.append((cur_name, cur))
            cur_name, cur = None, [line]
            continue
        if m:
            if cur_name is not None:
                out.append((cur_name, cur))
                cur = []
            cur_name = m.group(2).split(',')[0]
        cur.append(line)
    out.append((cur_name, cur))
    return out


def convert_line(line):
    code, sep, comment = line.partition(';')
    for old, new in RENAME.items():
        code = re.sub(r'\b%s\b' % old, new, code, flags=re.I)
    code = re.sub(r'\bscreenRow\b', '#%d' % SCREEN_ROW, code, flags=re.I)
    return code + sep + comment


def ants(lines):
    """AntsToScrn without the test of CrsrRect: from its first use to the
    label CRSROK, D6 and D7 stay 1000, never"""
    out, skipping = [], False
    for line in lines:
        if 'CRSRRECT' in line.upper():
            skipping = True
        if skipping and re.match(r'CRSROK\b', line):
            skipping = False
        if not skipping:
            out.append(line)
    return out


def fat(lines):
    """FatToScrn without its test of screenRow: the Lisa's loop only"""
    out, i = [], 0
    while i < len(lines):
        if re.search(r'CMP\s+#90,\s*screenRow', lines[i], re.I):
            assert re.search(r'BNE\s+MACROW', lines[i + 1], re.I)
            i += 2
            continue
        out.append(lines[i])
        i += 1
    return out


def edges(lines):
    """CalcEdges with its buffer in its stack frame, below A6, and not over
    the registers it saved"""
    at = [i for i, l in enumerate(lines) if re.search(r'MOVE\.L\s+SP,A2', l, re.I)]
    assert len(at) == 1
    lines = list(lines)
    lines[at[0]] = re.sub(r'MOVE\.L\s+SP,A2 ', 'LEA      -ROW(A6),A2', lines[at[0]])
    return lines


def pixel(lines):
    """PixelTrue indexing with the word of D1 that it sets"""
    assert sum('0(A1,D1.L)' in l for l in lines) == 1
    return [l.replace('0(A1,D1.L)', '0(A1,D1.W)') for l in lines]


def main(src, dst):
    raw = open(src, 'rb').read().decode('mac_roman')
    lines = raw.replace('\r\n', '\r').replace('\n', '\r').split('\r')
    out = []
    kept = set()
    pending_seg = None
    for name, body in units(lines):
        if name is None:
            # a .SEG line (and what follows before the next routine) is
            # kept only if a kept routine follows it
            seg = [l for l in body if re.match(r'\s+\.SEG\b', l, re.I)]
            if seg:
                pending_seg = seg[-1]
            continue
        if name not in KEEP:
            continue
        kept.add(name)
        if name == 'AntsToScrn':
            body = ants(body)
        if name == 'CalcEdges':
            body = edges(body)
        if name == 'PixelTrue':
            body = pixel(body)
        if name == 'FatToScrn':
            body = fat(body)
        if pending_seg is not None:
            out += ['', pending_seg]
            pending_seg = None
        out += [convert_line(l) for l in body]
    missing = set(KEEP) - kept
    if missing:
        sys.exit('macpaint2lisa: not in %s: %s' % (src, ' '.join(sorted(missing))))
    # the last routine ran to the end of the file: take its .END off
    while out and (not out[-1].strip() or re.match(r'\s+\.END\b', out[-1], re.I)):
        out.pop()
    text = HEADER + '\n'.join(out) + STUBS
    with open(dst, 'w', newline='\n') as f:
        f.write(text)


if __name__ == '__main__':
    if len(sys.argv) != 3:
        sys.exit(__doc__)
    main(*sys.argv[1:])
