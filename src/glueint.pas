{ The interface of UMacPaint, which the ToolKit application (UPaint)
  calls: MacPaint's events, as its main program made them on the
  Macintosh. Put in UMacPaint's interface by macpaintp2lisa.py; the
  routines are in PAINT/GLUE.TEXT (src/glue.pas) }

{ Memory for MacPaint, for a document named title: FALSE if there is
  none. First of all }
FUNCTION  MPInit: BOOLEAN;

{ Bytes of the document, a MacPaint document, which it opens: from addr,
  count of them, offset bytes into it. After MPInit, before MPStart }
PROCEDURE MPPut(offset, count, addr: LONGINT);

{ Starts MacPaint: its screen, window and palettes, and the page: the
  document MPPut gave if hasDoc, a blank one if not. FALSE if MacPaint
  could not start }
FUNCTION  MPStart(hasDoc: BOOLEAN): BOOLEAN;

{ Saves the page as a MacPaint document, which MPGet reads: its size in
  bytes, or -1 if it could not be saved }
FUNCTION  MPSave: LONGINT;

{ Bytes of the document MPSave saved: count of them, offset bytes into it,
  to addr }
PROCEDURE MPGet(offset, count, addr: LONGINT);

{ Frees the memory of the document MPSave saved, once MPGet has read it }
PROCEDURE MPRelease;

{ Whether the page has changed since it was last saved }
FUNCTION  MPDirty: BOOLEAN;

{ Rows top and on of MacPaint's screen, which the view shows, in a bitmap
  of the process's memory (UMacTB's MacBand): its bounds say which rows }
PROCEDURE MPBand(top: INTEGER; VAR band: BitMap);

{ The window MacPaint follows the mouse in, and where its screen is there }
PROCEDURE MPHost(port: GrafPtr; h, v: INTEGER);

{ The mouse pressed at a point of MacPaint's screen }
PROCEDURE MPMouseDown(h, v: INTEGER; modifiers: INTEGER; again: BOOLEAN);

{ The cursor at a point of MacPaint's screen: 0 is the arrow, 1 the tool's,
  in MacPaint's window and not in a selection, and 2 the hand the pencil is
  while Option is down in FatBits. MPSetCursor sets 1 or 2 }
FUNCTION  MPCursor(h, v: INTEGER): INTEGER;
{ TRUE if it hid the cursor, until the mouse moves, since the last time }
FUNCTION  MPObscured: BOOLEAN;
PROCEDURE MPSetCursor;

{ A key }
PROCEDURE MPKey(ch: CHAR; modifiers: INTEGER);

{ Item item of MacPaint's menu menu. Nothing if it is not enabled }
PROCEDURE MPMenu(menu, item: INTEGER);

{ Has MacPaint enable the items of its menus, for MPItemState }
PROCEDURE MPReady;

{ Whether item item of menu menu is enabled and checked }
PROCEDURE MPItemState(menu, item: INTEGER; VAR enabled, checked: BOOLEAN);

{ While nothing happens: the caret blinks, and the edges of a selection
  move }
PROCEDURE MPIdle;

{ Copies what has changed of MacPaint's screen to the window MPHost gave }
PROCEDURE MPShowAll;

{ The view has shown all of MacPaint's screen, for the first time }
PROCEDURE MPShown;

{ For the Lisa's Clipboard: what the last Cut or Copy took, FALSE if it was
  not one, or there was no memory for it. lasso: its white around is not
  part of it. MPClipDrop frees it }
FUNCTION  MPClip(VAR bits: BitMap; VAR lasso: BOOLEAN): BOOLEAN;
PROCEDURE MPClipDrop;
{ The picture at addr is what Paste will paste: FALSE if it is no good }
FUNCTION  MPClipPut(addr: LONGINT): BOOLEAN;
{ The same for size characters of text at addr }
FUNCTION  MPTextPut(addr, size: LONGINT): BOOLEAN;

{ The alert MacPaint wanted to show, by its number in its resource file, or
  0; it is asked once }
CONST
    memFull = 2110;
FUNCTION  MPAlert: INTEGER;

{ Prints the page with MacPaint's own PrintDoc, to port, the printer's, in
  page there: fine for its smoothed print, of 144 dots to the inch, if the
  page is not too detailed for the memory of the Lisa }
PROCEDURE MPPrint(port: GrafPtr; page: Rect; fine: BOOLEAN);
