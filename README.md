# LisaPaint

On the way to a port of MacPaint 1.3 (Bill Atkinson's, from the Computer
History Museum's release, `third_party/macpaint/`, "made available only for
non-commercial use") to the Apple Lisa
Office System, as a ToolKit application. It is built the way
[ehBasicLisa](https://github.com/ivanizag/EhBasicLisa) is: with the Lisa Workshop 3.0, in the izlisa emulator.

## Step 1: a ToolKit painting test (done)

`src/upaint.pas` and `src/mpaint.pas` are a ToolKit application, tool 6801,
with MacPaint's 576×720 page and a pencil:

- `LisaPaint Paper` tears off a document whose window shows the page, with
  scroll bars and the ToolKit's standard menus (`src/phrase.text`, which
  includes `TK/PABC`, the ToolKit's phrase file from Workshop diskette 9).
- Dragging the mouse draws: `TPaintSelection` gets the ToolKit's
  `MousePress`/`MouseMove`/`MouseRelease`. Each line goes into the page's
  bitmap, through a GrafPort of our own, and onto every pane of the panel.
  `TPaintView.Draw` copies the page with the pad's `DrawLBits`.
- The page lives in the document's heap, so Save & Put Away keeps it.
  It is in 8 strips of 90 rows: one heap object of 52K made the tool
  fail (heap objects must stay under 32K).

Found along the way:

- A ToolKit application needs only TKLIB and TK2LIB (diskette 8). Their
  units (UObject, UDraw, UABC) are intrinsic, and INTRINSIC.LIB lists them.
  The phrase file is compiled by `ALERT` from diskette 9.
- `TStdPrintManager` is in UDialog. QuickDraw already has `Bits16`. Printing is step 11.
- Mouse tracking in the ToolKit is callbacks (press, move, release), but a
  `MousePress` may also keep the mouse until the button comes up, polling
  it with the Window Manager's `GetMouse` and `StillDown` (`src/umouse.pas`)
  as MacPaint's tool loops do. So those loops can stay as they are.

## Build

It needs GNU make, bash, git, curl, `shasum`, Python 3 and Go (the version
in `scripts/host/un7z/go.mod`, or later), and the network the first time:
izlisa from GitHub, Apple's diskettes from a mirror of Bitsavers, and Go's
modules. Nothing else has to be at hand: ehBasicLisa is not needed.

    make            # the two disks: out/LisaPaint.dc42 and out/LisaPaint.image
    make diskette   # only the diskette with the tool
    make help       # all the targets, and what each step does

    make test             # opens it, paints, puts it away, reopens
    make test-menus       # chooses from MacPaint's menus
    make test-cursors     # the cursor of each tool
    make test-dialogs     # MacPaint's dialogs and Show Page
    make test-clipboard   # Revert, and Copy and Paste between two documents
    make test-calculator  # pastes the Calculator's tape
    make test-text        # pastes text
    make test-print       # prints on an ImageWriter
    make test-fixes       # what was once wrong
    make test-image       # starts from the hard disk, paints and reopens
    make test-all         # all of them

Each test takes pictures, `out/test*.png` and `out/work/*.png`. **They have
to be looked at**: a test does not fail if a picture is wrong, except
`test-image`, which compares the picture painted with the one reopened.

## The disks

- **`LisaPaint.image`** is a 5 MB ProFile with the Office System 3.1 and
  LisaPaint installed. It starts the Lisa: `izlisa LisaPaint.image`. Open
  LisaPaint Paper to tear off a sheet, and open the sheet to paint.
- **`LisaPaint.dc42`** is the tool's diskette, for a Lisa that already has the
  Office System 3.1. Insert it, open it, and drag LisaPaint, LisaPaint Paper
  and, if wanted, LisaPaint Examples onto the hard disk.

The diskette is made as Apple's own of LisaWrite or LisaDraw: a name with the
version (`make VERSION=1.0`), and in it the tool, its stationery and a folder
of examples. As with Apple's, **the Lisa does not start from it**: it has
the same boot blocks, but no operating system, and the Lisa says 10735 with
any of them. The Office System with its libraries takes five diskettes. It has
no copy protection, so the tool needs no Duplicate first, as Apple's do.

It is for installing. A document can be painted on the diskette itself, but an
open one takes about 127K there, and with two open the diskette is full: the
Office System says that LisaPaint has technical difficulties.

## Emulators

**izlisa** runs `LisaPaint.image` as it is, with 1 MB (its default) or 2 MB.
With 1 MB it is slower: a new document on the diskette takes about 22 seconds
to open, and 12 with 2 MB.

**[LisaEm](https://github.com/rayarachelian/lisaem)** (1.2.7 RC4, and its
`unstable` branch) runs it too:

- Convert the hard disk first with LisaEm's own tool, and choose the result,
  `LisaPaint.image.dc42`, as the ProFile on the parallel port:

      raw-to-dc42 LisaPaint.image

  The diskette, `LisaPaint.dc42`, needs no conversion.
- Give the Lisa 2 MB. With 1 MB, the fourth or fifth time a document is
  opened the Office System says that LisaPaint is having technical
  difficulties: it happened in each of 19 runs. With 2 MB it was 2 of 94
  openings, and the message says that the document may be damaged.
- Choose Redisplay, or click in the window, and the document opens. No
  picture was damaged.

The cause is LisaEm's emulation of the ProFile, not LisaPaint: the drive stops
answering at times, even before LisaPaint is opened. With 1 MB the Office
System has to read the tool's code from the disk again and again. When its
retries fail too, it ends the tool, with the reason `swap_error`. The same
steps do not fail in izlisa, with 1 or 2 MB.

## Builds and releases on GitHub

- `.github/workflows/build.yml` builds the disks and runs all the tests for
  each push to `master` and each pull request. The disks and the screenshots
  are artifacts of the run.
- `.github/workflows/release.yml` does the same for a version tag, names the
  diskette after it, and puts both disks in a **draft** release, to be
  published by hand:

      git tag v1.0 && git push origin v1.0

`LisaPaint.image` holds Apple's Office System 3.1, and both disks MacPaint's
code, which the Computer History Museum offers for non-commercial use only.

The scripts in `scripts/host` are ehBasicLisa's, but for `macpaint2lisa.py`,
`macpaintp2lisa.py` and `mkfont249.py`.

## Step 2: MacPaint's assembly language (done)

`scripts/host/macpaint2lisa.py` makes `PAINT/PAINTASM.TEXT` from MacPaint's
`PaintAsm.a`, and the Workshop assembles it with no errors or warnings:
MacPaint was assembled by this same assembler. The converter:

- includes `QD/GRAFTYPES.TEXT`, the Lisa's QuickDraw equates from Workshop
  diskette 9, instead of the Macintosh's `MAC:` includes;
- keeps the 37 routines that work on bitmaps and numbers (brushes,
  patterns, buffers, flips, rotation, FatBits, the lasso's edges, marching
  ants, the flood fill's seeds), and drops those that call the Macintosh's
  File Manager, Menu Manager or ROM;
- makes `screenRow` 90: MacPaint's "screen" will be an offscreen bitmap
  720 pixels wide. `FatToScrn` already had a loop for a Lisa (MacPaint ran on
  the Lisa under MacWorks);
- stubs out the cursor shielding, which has nothing to do offscreen.

The brush in LisaPaint is now MacPaint's: `ExpandPat` and `DrawBrush`
paint a round brush with a pattern of diagonal lines, stepped along each
mouse move as MacPaint's `BrushLine` does.

![step 2](doc/step2.png)

## Step 3: MacPaint itself (working, not finished)

LisaPaint now runs MacPaint's own Pascal, `MacPaint.p`, with its own event
handling, tools and palettes. It runs "in a box": MacPaint draws on a
Macintosh screen of its own, and the ToolKit view shows that screen.

![step 3](doc/step3.png)

- `scripts/host/macpaintp2lisa.py` turns the program into a unit,
  `UMacPaint` (`PAINT/MACPAINT.TEXT`), which the Workshop's Pascal compiles
  as it is. The converter only renames things and drops what UMacTB
  provides. Its main program, the event loop, gives way to the glue
  (`src/glue.pas`, `src/glueint.pas`): `MPStart`, `MPMouseDown` and so on
  make the events the loop would have got and call `ProcessTheEvent`.
- `src/umactb.pas`, UMacTB, is the Macintosh Toolbox that MacPaint calls:
  windows, menus, dialogs, resources, a heap of handles that never move,
  and its scratch files kept in memory. All of it lives in a data segment
  (352K then, 256K now): the screen (720×364, 90-byte rows, as `screenRow` says), the
  two window buffers and the heap. Toolbox calls that the Lisa's QuickDraw
  and GrafUtil already have go to those.
- While MacPaint follows the mouse, UMacTB's `GetMouse` copies its screen
  to the window before each read of the mouse. Only the current port's
  part is copied, which is MacPaint's window while painting. The mouse
  comes from the Window Manager, in MacPaint's coordinates.
- MacPaint's font 249 (tool palette, cursors, brushes) and the system's
  38 patterns are not in its source. LisaPaint has its own: the glyphs are
  ASCII art in `src/font249.txt`, made into Pascal by
  `scripts/host/mkfont249.py`, which also draws the 32 brushes. Cursors
  and patterns are of our own design too.
- The brush, the rectangle and the other tools draw, the palettes choose,
  and the view scrolls to MacPaint's line widths and patterns.

![step 3, scrolled](doc/step3-scrolled.png)

Found along the way:

- **The linker binds a name to one routine only**, and says so with
  "Duplicate entry definitions". UMacTB's `GetMouse` took the place of the
  Window Manager's, so the mouse routines called themselves. Toolbox
  routines whose names the Lisa's libraries also have are `Mac...` in
  UMacTB, and the converter renames MacPaint's calls. MacPaint's `Min` and
  `Max` are `MPMin` and `MPMax`: the ToolKit has its own.
- **Names are 8 characters.** `macMenus` and `MacMenuSelect`, or
  `InitFont249` and `InitFonts`, are one name to the compiler.
- **QuickDraw hangs copying from a private data segment to the display**,
  whatever its logical number. Copies from one to memory are fine, and so
  are copies from the process's own memory to the display. So the screen
  goes to the window through a buffer of 8K in the unit's globals.
- **The Office System clears the menu bar while a tool opens a document.**
  A tool that hangs leaves the screen half drawn and gives no message.
- `LPTRACE=Name,Name:expr make` puts a trace at the start of those
  MacPaint procedures, written to the file `LPTRACE` on the boot disk.
  To use it, set `tracing` to TRUE in `src/umouse.pas`, and remove
  `out/stage/PAINT-MACPAINT.TEXT` if it is there. Tracing slows
  the start of each press, so scripted strokes lose their first pixels
  while it is on. `lisaget.py
  out/work/test.image LPTRACE` reads the file after `make test`.

## Step 4: speed and the document (done)

![step 4](doc/step4.png)

The picture above is a document reopened after Save & Put Away.

- **Speed.** While MacPaint follows the mouse, only the rows that changed
  are copied to the window: `DiffRows` (`src/lpasm.text`, assembly)
  compares the screen with a shadow copy of what the window shows. The
  window is copied at most 20 times a second, and MacPaint reads the
  mouse in between: about 90 reads in a scripted stroke where there were
  9. `TickCount` comes from the hardware's millisecond timer (`Timer`).
- **The document.** The page is kept in the document's heap as a MacPaint
  document, the format MacPaint writes, in `TArray`s of 512-byte blocks
  (a heap object must be under 32K). The document manager's
  `SaveVersion` and `Suspend` have MacPaint save it first (`MPSave`,
  which also accepts the last edit, as MacPaint's File menu does). When a
  document opens, its bytes go back to MacPaint (`MPPut`) and MacPaint
  opens them as its own file. The file in memory is named as the
  document, which is the window's title. A press that changes the page
  marks the document changed.
- **A process for each document.** The tool says it takes one document at
  a time (`multiDoc` FALSE in `src/tooldisk.pas`): MacPaint's globals are
  one MacPaint. The 352K segment is made once a process, as the process
  lives on to open the next document.

Found along the way:

- **`WITH` hides parameters.** `Grow(refNum, size)` did
  `WITH files[refNum] DO IF size > room`, and `size` was the file's, so
  files in memory never grew and the heap was overrun.
- **MacPaint takes all free memory to read a file into**, the size
  `MaxMem` says. With its files on a disk that was fine; here they are in
  the same heap, so `MaxMem` says 32K at most, about what a 128K
  Macintosh had free.
- **Clascal will not assign a new object to a field of `SELF`** (error
  813, "unsafe use of a handle"): it goes to a local variable first.
- Saving takes a few seconds (MacPaint packs all 720 rows), so the test
  waits longer for Save & Put Away and for reopening.

## Step 5: the start of a stroke, and the layout (done)

![step 5](doc/step5.png)

- **The start of a stroke.** MacPaint takes the first point of a stroke
  from its first `GetMouse` after the press, which on the Macintosh came
  at once. Here it comes about a third of a second later, and a stroke
  lost its first pixels. Now the first read after a press gives the point
  that was pressed (`MacDownStart` in UMacTB).
- **The layout.** The window shows all of MacPaint's screen but its menu
  bar, whose menus are the Lisa's: rows 20 to 342, 512×322 (and the strips
  at the window's edges, see step 15), with no scroll bars, the way MacWorks shows a Macintosh's screen. The Office
  System opens new stationery at 714×281, so `BlankStationery` resizes
  the window (`TWindow.ResizeTo`); a document keeps its window's size.
  The Lisa's pixels are taller than they are wide, so pictures look
  taller than on a Macintosh, as they did under MacWorks.
- The test chooses a pattern and paints a filled rectangle with it,
  instead of scrolling.
- **Opening the tool's own icon** opens a scratch document, as the
  ToolKit does by default: it is not saved (`shouldToolSave`). Step 1
  refused it, which the Office System reports as "technical difficulties
  displaying LisaPaint". Documents to keep are torn off LisaPaint Paper.
  The test opens the tool's icon last.

## Step 6: MacPaint's menus (done)

![step 6](doc/step6.png)

- **The menus** are in the phrase file: Edit, Goodies, Font, FontSize and
  Style, with MacPaint's items and Apple-key equivalents. A command's
  number is 1000 times MacPaint's menu plus its item. The selection's
  `CanDoCommand` asks MacPaint what is enabled and checked (its
  `CheckMenus`), and `NewCommand` has it do the command (`MenuCommand`).
  Undo is MacPaint's too, not the ToolKit's.
- **Cut, Copy and Paste** work with the marquee and with the lasso, through
  a scrap in memory (and, since step 9, the Lisa's Clipboard).
- **Fonts** are the Lisa's: Modern and Classic, and their monospaced
  versions. The Lisa has a font for each size and does not stretch them, so
  FontSize dims the sizes a font does not have, and choosing a font takes
  the nearest size it has.
- **Typing** works with the text tool, and the Clear and Backspace keys
  clear a selection.
- **While nothing happens** the ToolKit's `IdleContinue` calls MacPaint's
  `TrackCursor`: the caret blinks, the edges of a selection move, and a
  press inside a selection drags it.

Found along the way: two faults in MacPaint's assembly language, which the
Macintosh let pass. `macpaint2lisa.py` mends both.

- **`PixelTrue`** set the low word of a register and indexed with all of it.
  With something left in the high word it read far from the bitmap, and the
  Lisa's memory protection stopped the tool. The lasso, the paint bucket and
  the pencil use it.
- **`CalcEdges`** put its buffer over the registers it had just saved, and
  gave its caller back something else.
- Reading a trace: switch the Lisa off (`power` in the script) before
  `lisaget.py`, or the last lines may not be on the disk.

## Step 7: polygons (done)

The polygon tools stopped LisaPaint for good: between clicks `PolyLine` waits
for events from `GetNextEvent`, and UMacTB's never gave any. Now it takes
them from the Lisa's queue (`HostEvent` in UMouse): presses in MacPaint's
screen, releases, and keys. Anything else, such as a menu, an Apple key or
another window, stays in the queue for the ToolKit, and MacPaint is told of a
key, which ends the polygon.

## Step 8: dialogs, Show Page and double clicks (done)

- **Dialogs:** Edit Pattern, Brush Shape and Brush Mirrors, laid out as in
  MacPaint's resource file. UMacTB draws them on MacPaint's screen, keeps what
  they cover, and calls MacPaint's own filter, which picks up a pattern from
  the picture. Return and Enter are OK.
- **Show Page** has its OK and Cancel buttons.
- **What is not for MacPaint** (a menu, an Apple key, another window) leaves
  any of them as if nothing had been chosen, and then goes to the ToolKit.
- **Double clicks** are the ToolKit's `clickState`: the brush, the hand, the
  pencil, the eraser, the selection rectangle and the patterns have
  MacPaint's. Shift, Option and Apple, as they were at the press, go to
  MacPaint with it.
- Introduction and Short Cuts stay dimmed: their pictures are not in
  MacPaint's release.

## Step 9: the Lisa's Clipboard (done)

- **Cut and Copy** also put the selection on the Lisa's Clipboard, as a
  bitmap in a view of its own class, `TPaintClip`. From its `Draw` the ToolKit
  makes the picture that other tools can paste.
- **Paste** takes the Clipboard's picture as MacPaint's scrap, which is the
  same thing: a QuickDraw picture. If this document put it there, MacPaint's
  own scrap is used. If there is no picture, it takes the
  text (step 13), and if there is none the ToolKit's alert says so.
- **The lasso** keeps its shape between documents: the picture has the comment,
  12345, by which MacPaint marks its own.
- **Undo** undoes what a Cut did to the page, not to the Clipboard, as on the
  Macintosh.
- **Revert to Previous Version** needed nothing: the ToolKit closes the
  document and opens the saved one, and MacPaint starts again with it.

## Step 10: warnings, and running out of memory (done)

- **MacPaint's alerts** are the ToolKit's: `Alert` keeps the first one's
  number, and UPaint's `ShowAlert` shows it once MacPaint is done, with the
  wording of the phrase file (1101 to 1105). They have one button, so MacPaint
  does not wait for the answer.
- **MacPaint's files are in memory**, up to three copies of a page: the one
  being painted, the one before, and the document's while it is opened or
  saved. A page that packs badly takes 53K, and three did not fit: it opened
  blank, without a word. Now a file grows where it is when it can, and saving
  first empties the copy that is not in use.
- **A document that does not fit is not opened**, and stays as it is on the
  disk. If a page can't be saved, the document stays open.
- **Switching the Lisa off** saves the page too (`Suspend`; Set Aside does
  not: the document stays open). If the page can't be saved then, the Office
  System waits, with its message about turning off, until Apple and `.` are
  pressed, and the document is there with all its work. An alert of ours would
  hang the Lisa: nobody sees it under that message.
- **`StoreDoc`** writes over the arrays the document has, and makes those it
  lacks before it writes any: if the disk is full, the ToolKit ends the tool
  while the document grows, and what it had must be whole.
- **Two faults of MacPaint** when there is no memory are mended by
  `macpaintp2lisa.py`: ScrollTo and Lasso could lose the page.

## Step 11: printing (done)

- **MacPaint prints the page itself**, with its `PrintDoc`: the ToolKit calls
  `TPagePrint.DrawPage` for the page, and the strips MacPaint sends to the
  Macintosh's printer driver (`PrCtlCall`) are copied to the printer's port.
  The page is 8 by 10 inches, in the middle of the paper, or smaller if it
  does not fit.
- **The first 80/144 inch of an upright sheet** is above the print head when
  the sheet starts, and the server feeds a whole sheet to print there. The
  page keeps out of it: on Letter it is 0.06 inch lower than the middle.
- **Sideways at low resolution** the server says it has 96 by 64 dots to the
  inch, and prints 144 by 96: `DrawPage` allows for it.
- **At high resolution** it is MacPaint's smoothed print, of 144 dots to the
  inch. A page that packs to more than 28000 bytes is printed without
  smoothing: the print server has the whole page in memory, and a Lisa with
  1 MB only swapped.
- **A strip is copied in halves of 576 dots**: the print server hangs on a
  bitmap 1152 dots wide.
- **MacPaint's data segment** is logical segment 10: with 12, which the
  printing library uses, its dialogs did not open.
- **Sideways at high resolution** the first ten rows of the paper are left
  empty when the page would reach them. The print server draws in bands 112
  dots wide, and QuickDraw, scaling a strip, starts each row of a band as far
  back as the strip's left edge. On the first rows that is before the band's
  memory segment: the server got a bus error and nothing was printed.
- **izlisa's ImageWriter** (at the pinned commit) does not return the head
  on a line feed. The Lisa's driver sends no carriage returns, so where
  something starts at the left edge of the paper the lines after the first go
  too far right, or off the page. `-serial-b file:NAME` has what was sent.
- **`TPaintView.Draw`** may be asked for only a part of the window, so it no
  longer notes the whole screen as shown: half of a selection's outline was
  left after printing or saving.

- **A document made before this step** has no print manager in its heap: it
  gets one when it is opened.

`make test-print` prints a page at both resolutions, and one sideways.

## Step 12: the tool's cursor (done)

The cursor is the tool's whenever it is over the page, not only while
painting, and the arrow over the palettes, a selection and everything else.

- **`TPaintView.CursorAt`** tells the ToolKit so: the tool's cursor is number
  100, the first the ToolKit leaves to applications, and
  `TPaintProcess.DoCursorChange` sets it from MacPaint's `toolCursor`.
- **The ToolKit sets a cursor only when its number changes.** MacPaint may
  have set another, or changed the tool, so after a press, a key or a command
  `CursorAgain` makes the ToolKit forget the number and look again.

`make test-cursors` shows the cursors. In an emulator script `up=X,Y` with
the button up only moves the pointer.

## Step 13: text from the Clipboard (done)

- **`TPaintSelection.GetText`** reads the Clipboard's universal text with the
  ToolKit's `TTKReadUnivText`, without its fonts and margins, up to 4096
  characters. It becomes MacPaint's scrap, of type `TEXT`, and MacPaint
  pastes it as on the Macintosh: until something else is done, the Font,
  FontSize and Style menus change it.
- **`TextBox`**, which MacPaint draws it with, is written in UMacTB: it breaks
  lines at spaces and aligns them left, middle or right.
- **A picture comes first**, as in MacPaint: the Calculator puts both on the
  Clipboard, and its tape is pasted as a picture.
- **Text alone** is what copying an icon of the desktop gives: its name.

`make test-calculator` pastes the Calculator's tape, and `make test-text` the
name of the Clock's icon.

## Step 14: held keys (done)

- **`GetKeys`** tells MacPaint of Shift and Option, read from the Lisa's
  keyboard with `KeyIsDown`: Option scrolls with the pencil in FatBits (the
  cursor is then the hand), and Shift makes Trace Edges' wider shadow.
- izlisa's scripts cannot hold a key, so no test covers this.

## Step 15: repairs (done)

- **The document's file in memory** had the document's name, and one named
  `Paint1` or `Paint2` was MacPaint's work file too: it opened blank and
  could be lost. Now it is always `The document`.
- **A dragged selection** stopped short of the pointer: `EditDoc` read the
  mouse, and with it the point pressed, before `DragImage` did. Now all the
  reads up to the tool's first one give that point (`MacPressAgain`).
- **A new window** has room for the strips where scroll bars would be. A
  document made before this keeps its window's size: drag its size box.
- **The cursor** is hidden from the text while typing, until the mouse moves
  (`ObscureCursor`).
- **Shift and Backspace** is the ToolKit's `KeyForward`, and deletes too.

`make test-fixes` shows them.

## Memory and speed on a 1 MB Lisa

izlisa's Lisa has 1 MB unless told otherwise (`-ram 2048`). There, opening
a new document from the diskette takes about 22 seconds (12 with 2 MB):
15 of them are the Office System's "Just a moment, please...", starting
the process and the ToolKit, as long as for EhBASIC. MacPaint's own start
is the rest. While painting, MacPaint reads the mouse about 45 times a
second with either memory.

MacPaint's data segment is 256K, not 352K: its heap of files in memory is
167K, the document's copy there is freed once MacPaint or the ToolKit has
it, and MacPaint reads its files 16K at a time.

## Next

- **Introduction and Short Cuts:** their pictures are not in MacPaint's
  source.

Will not be done:

- **Apple with `,` or `.`**, for the size and the font, do nothing: the
  ToolKit gives an Apple key only to the menu that has it.
- **A window made small** cannot be scrolled.
