#!/usr/bin/env python3
"""
macpaintp2lisa: MacPaint's Pascal program (MacPaint.p) as a unit of the
LisaPaint ToolKit application, for the Lisa Workshop's Pascal compiler.

    python3 macpaintp2lisa.py MacPaint.p GLUEINT OUT.TEXT

MacPaint was compiled by this same compiler, so its Pascal stays as it is.
What changes, and nothing else:

- PROGRAM MacPaint becomes UNIT UMacPaint. It uses the Lisa's QuickDraw and
  GrafUtil, which have what the Macintosh's had, and UMacTB
  (PAINT/UMACTB, src/umactb.pas) for the rest of the Macintosh's Toolbox.
  Its interface is the glue the ToolKit application calls: its
  declarations are GLUEINT (src/glueint.pas), put in the interface here, as
  the compiler takes no include there; the routines are PAINT/GLUE.TEXT
  (src/glue.pas), included in place of the main program.
- Its EXTERNAL declarations stay for the routines of PaintAsm that
  macpaint2lisa.py keeps. The others, which were Macintosh traps or
  PaintAsm routines on the Macintosh's files, are UMacTB's.
- Str63 is UMacTB's, for the Toolbox routines that take one as a VAR.
- screenBits, the Macintosh's screen, is macScreenBits: UMacTB's offscreen
  bitmap.
- mainBuf and altBuf, the two window buffers, are in UMacTB's data
  segment, not in the global variables: @mainBuf is mainBufP and @altBuf
  is altBufP.
- TextFont, TextSize, DrawChar and CharWidth are UMacTB's MacTextFont,
  MacTextSize, MacDrawChar and MacCharWidth, which draw MacPaint's own font,
  249, the tool palette, and choose the Lisa's fonts by family and size.
- SetCursor, InitCursor, HideCursor, ShowCursor and ObscureCursor are
  UMacTB's Mac... ones, which leave the cursor to the ToolKit except while
  MacPaint follows the mouse.
- Toolbox routines whose names the Lisa's libraries also define (CLASHES)
  are UMacTB's Mac... ones: the linker binds a name to one routine only,
  and the ToolKit's calls must reach the Lisa's.
- Min and Max, of PaintAsm, are MPMin and MPMax: the ToolKit has a Min and
  a Max of its own.
- ScrollTo checks that ReadWrite wrote the page (SCROLL_FIX). MacPaint went on
  with what was written of it; now it goes back to the page without the last
  thing painted.
- Lasso puts altBuf back when there is no memory for its mask (LASSO_FIX).
  MacPaint left it with what the lasso took, and the next thing painted took
  that for the page.
- EditDoc reads the mouse up to twice before the tool reads where to start.
  All of them get the point that was pressed (PRESS_FIX): on the Macintosh
  they were at once, and here a dragged selection was left behind.
"""
import os
import re
import sys

# PaintAsm's routines that macpaint2lisa.py keeps, and the names they define
ASM = """
PixelTrue Stretch2x Trunc8 MapSym EqualString ExpandPat DrawBrush NearPt
HToneRow SampleBits DeleteChar AppendChar TrimBBox Min Max PinWord PinPt
SwapBool SwapWord SwapPt SwapRect EqualLongs CopyLongs GetSelPat CalcEdges
InvertChunk AntsToScrn MASKIT VertSeed VSeed InvertBuf ZeroBuf ZeroMem
ZeroFat ScrnToBuf BufToScrn BufToBuf BufOrBuf BufXorBuf BufAndBuf SwapBuf
FatToScrn VFlipBuf HFlipBuf RotBuf
""".upper().split()

SCROLL = '  ReadWrite(workFrom,dstFile,workDirty,TRUE,FALSE,FALSE,FALSE);'
SCROLL_FIX = """  IF workDirty AND (rwResult <> 0) THEN
    BEGIN  { LisaPaint: no memory for the new page, keep the old one }
      workDirty := FALSE;
      ReadWrite(workFrom,0,FALSE,TRUE,FALSE,FALSE,FALSE);
    END;"""
LASSO = '  IF NOT AllocMask THEN GOTO 9;'
LASSO_FIX = """  IF NOT AllocMask THEN
    BEGIN  { LisaPaint: restore alt, as below }
      IF fatFlag THEN BufToBuf(@mainBufP^,@altBufP^);
      ScrnToAlt;
      SetRect(selRect,0,0,0,0);
      GOTO 9;
    END;"""

PRESS = '  GetFatMouse(pt);      { not gridded }'
PRESS_FIX = '  MacPressAgain;\n' + PRESS + '\n  MacPressAgain;'

HEADER = """UNIT UMacPaint;

{ MacPaint 1.3, by Bill Atkinson (Copyright 1984 Apple Inc., for
  non-commercial use), as a unit of LisaPaint: made by
  scripts/host/macpaintp2lisa.py from MacPaint.p }

{$D- }
{$R- }
{$X- }

INTERFACE

USES {$U QuickDraw    }  QuickDraw,
     {$U GrafUtil     }  GrafUtil,
     {$U PAINT/UMACTB }  UMacTB;

%GLUEINT%

IMPLEMENTATION

"""

# Toolbox routines whose names are also routines of the Lisa's libraries,
# which the linker would take for UMacTB's: UMacTB's are Mac...
CLASHES = '''
BeginUpdate CheckItem CreateFile DisableItem DrawMenuBar EnableItem EndUpdate
GetCursor GetKeys GetMouse GetScrap HideWindow HiliteMenu InitMenus
InsertMenu MenuKey MenuSelect Moov NewHandle PackBits PutScrap ShieldCursor
ShowWindow StillDown UnpackBits ValidRect
'''.split()

RENAMES = [
    (r'\bscreenBits\b', 'macScreenBits'),
    (r'@mainBuf\b', 'mainBufP'),
    (r'@altBuf\b', 'altBufP'),
    (r'\bTextFont\s*\(', 'MacTextFont('),
    (r'\bTextSize\s*\(', 'MacTextSize('),
    (r'\bDrawChar\s*\(', 'MacDrawChar('),
    (r'\bCharWidth\s*\(', 'MacCharWidth('),
    (r'\bSetCursor\s*\(', 'MacSetCursor('),
    (r'\bInitCursor\b', 'MacInitCursor'),
    (r'\bHideCursor\b', 'MacHideCursor'),
    (r'\bShowCursor\b', 'MacShowCursor'),
    (r'\bObscureCursor\b', 'MacObscureCursor'),
    (r'\bMin\b', 'MPMin'),
    (r'\bMax\b', 'MPMax'),
] + [(r'\b%s\b' % n, 'Mac' + n) for n in CLASHES]


def strip_comments(line):
    return re.sub(r'\{[^}]*\}|\(\*.*?\*\)', '', line)


def main(src, glueint, dst):
    raw = open(src, 'rb').read().decode('mac_roman')
    header = HEADER.replace('%GLUEINT%', open(glueint).read())
    lines = raw.replace('\r\n', '\r').replace('\n', '\r').split('\r')

    # the program's heading and USES, up to the first CONST, give way to
    # the unit's
    first_const = next(i for i, l in enumerate(lines) if re.match(r'CONST\b', l))
    body = lines[first_const:]

    # the main program, from its BEGIN to END., gives way to the glue
    main_begin = max(i for i, l in enumerate(body) if re.match(r'BEGIN\b', l))
    assert 'main program' in body[main_begin], body[main_begin]
    body = body[:main_begin] + ['{$I PAINT/GLUE.TEXT }', '', 'END.']

    out = []
    i = 0
    while i < len(body):
        line = body[i]
        m = re.match(r'(PROCEDURE|FUNCTION)\s+(\w+)', line, re.I)
        if m:
            # a declaration: to its ';' that ends with EXTERNAL; or FORWARD;
            j = i
            text = strip_comments(line)
            while (text.count('(') > text.count(')')
                   or not text.rstrip().endswith(';')) and j + 1 < len(body):
                j += 1
                text += ' ' + strip_comments(body[j])
            if re.search(r'\bEXTERNAL\s*;', text, re.I) and m.group(2).upper() not in ASM:
                i = j + 1
                continue
        # the two window buffers leave the global variables
        if re.match(r'\s+(mainBuf|altBuf)\s*:\s*ARRAY', line):
            i += 1
            continue
        # and Str63 the types
        line = re.sub(r'^TYPE\s+Str63\s*=\s*String\[63\];', 'TYPE', line, flags=re.I)
        for pat, new in RENAMES:
            code, sep, comment = line.partition('{')
            code = re.sub(pat, new, code, flags=re.I)   # Pascal is case-blind
            line = code + sep + comment
        out.append(line)
        i += 1

    assert out.count(SCROLL) == 1
    out.insert(out.index(SCROLL) + 1, SCROLL_FIX)
    lasso = next(k for k, l in enumerate(out) if l.startswith('PROCEDURE Lasso('))
    out[out.index(LASSO, lasso)] = LASSO_FIX
    assert out.count(PRESS) == 1
    out[out.index(PRESS)] = PRESS_FIX

    # for finding faults: LPTRACE=Name,Name:expr,... traces the start of
    # each of those procedures (nested ones too) to the file LPTRACE,
    # through UMacTB's MacTrace, with the value of expr if it is given
    traced = [n for n in os.environ.get('LPTRACE', '').split(',') if n]
    for item in traced:
        name, _, expr = item.partition(':')
        head = next((k for k, l in enumerate(out)
                     if re.match(r'\s*(PROCEDURE|FUNCTION)\s+%s\b' % name, l, re.I)
                     and not re.search(r'\b(FORWARD|EXTERNAL)\s*;', l, re.I)), None)
        if head is None:
            sys.exit('LPTRACE: no %s' % name)
        indent = re.match(r'\s*', out[head]).group(0)
        begin = next(k for k in range(head + 1, len(out))
                     if re.match(re.escape(indent) + r'BEGIN\b', out[k]))
        out.insert(begin + 1, "%s  MacTrace('%s', %s);" % (indent, name, expr or '0'))

    with open(dst, 'w', newline='\n') as f:
        f.write(header + '\n'.join(out) + '\n')


if __name__ == '__main__':
    if len(sys.argv) != 4:
        sys.exit(__doc__)
    main(*sys.argv[1:])
