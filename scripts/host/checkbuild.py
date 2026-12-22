"""
checkbuild: tells if the Workshop built the tool: reads the listings
PAINT/MAKE left on the build disk and prints their error lines.

    python3 checkbuild.py BUILD.image

Exits with 1 if a listing is missing or tells of errors. Needs this
folder on PYTHONPATH, as lisaget.py does.
"""
import sys

from lisaget import read, text, volume



def assembled(line):
    return line.split() == ['0', 'Errors']


def compiled(line):
    return 'Compilation complete - no errors found.' in line


# each listing, and the test of the line it has when all went well
LISTINGS = [
    ('PAINT/ASMLIST.TEXT', assembled),
    ('PAINT/LPASMLIST.TEXT', assembled),
    ('PAINT/UMOUSELIST.TEXT', compiled),
    ('PAINT/UMACTBLIST.TEXT', compiled),
    ('PAINT/MACPAINTLIST.TEXT', compiled),
    ('PAINT/UPAINTLIST.TEXT', compiled),
    ('PAINT/MPAINTLIST.TEXT', compiled),
    ('PAINT/TOOLDISKLIST.TEXT', compiled),
]


def main(disk):
    vol = volume(disk)
    ok = True
    for name, good in LISTINGS:
        raw = read(vol, name)
        if raw is None:
            print('checkbuild: no %s: the build stopped before it' % name)
            ok = False
            continue
        lines = text(raw).split('\n')
        if not any(good(line) for line in lines):
            print('checkbuild: %s tells of errors:' % name)
            for line in lines:
                if '***' in line or 'Error' in line:
                    print('   ', line)
            ok = False
    sys.exit(0 if ok else 1)


if __name__ == '__main__':
    if len(sys.argv) != 2:
        sys.exit(__doc__)
    main(sys.argv[1])
