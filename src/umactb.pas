UNIT UMacTB;

{ The Macintosh Toolbox, as much of it as MacPaint 1.3 uses, for MacPaint on
  the Lisa, in a ToolKit application.

  MacPaint draws on a "screen" of its own: an offscreen bitmap 720 pixels
  wide (90 bytes a row, MacPaint's screenRow here) and 364 high. Its windows
  are GrafPorts on that bitmap. The ToolKit application shows the bitmap in
  its view, and while MacPaint follows the mouse, GetMouse copies the bitmap
  to the window it was clicked in (the host), so that what MacPaint draws is
  seen as it draws it.

  The bitmap, MacPaint's two window buffers and a heap for its handles are
  in a data segment of the process: nothing in them moves. Its scratch
  files, Paint1 and Paint2, are kept in handles of that heap.

  The desk accessories, and the dialogs that choose a file, are not here:
  they do nothing, or answer Cancel. }

INTERFACE

USES
    {$U QuickDraw   } QuickDraw,
    {$U GrafUtil    } GrafUtil,
    {$U PAINT/UMOUSE} UMouse;

CONST
  { events }
    nullEvent   = 0;
    mouseDown   = 1;
    mouseUp     = 2;
    keyDown     = 3;
    keyUp       = 4;
    autoKey     = 5;
    updateEvt   = 6;
    diskEvt     = 7;
    activateEvt = 8;
    everyEvent  = -1;
  { modifiers }
    activeFlag  = 1;
    cmdKey      = 256;
    shiftKey    = 512;
    alphaLock   = 1024;
    optionKey   = 2048;
  { FindWindow }
    inDesk      = 0;
    inMenuBar   = 1;
    inSysWindow = 2;
    inContent   = 3;
    inDrag      = 4;
    inGrow      = 5;
    inGoAway    = 6;
  { window kinds }
    documentProc = 0;
  { TextBox }
    teFillLeft   = 0;
    teFillCenter = 1;
    teFillRight  = -1;
  { fonts }
    systemFont   = 0;
    applFont     = 1;
  { printing }
    iPrDevCtl    = 7;
    iPrBitsCtl   = 4;
    lPaintBits   = 0;
    lPrReset     = $00010000;
    lPrPageEnd   = $00020000;
  { the screen (names differ in their first 8 characters, as Lisa Pascal
    asks) }
    msWidth      = 720;
    msHeight     = 364;
    msRow        = 90;
    maxGlyphs    = 96;          { font 249's, as mkfont249.py knows }
  { MacPaint's window buffers: 240 rows of 52 bytes }
    winBufBytes  = 12480;

TYPE
    Ptr          = QDPtr;
    Handle       = QDHandle;
    ProcPtr      = QDPtr;
    StringPtr    = ^Str255;
    StringHandle = ^StringPtr;
    Str63        = STRING[63];
    ResType      = PACKED ARRAY [1..4] OF CHAR;
    SFTypeList   = ARRAY [0..3] OF ResType;
    KeyMap       = PACKED ARRAY [0..127] OF BOOLEAN;

    EventRecord = RECORD
        what:       INTEGER;
        message:    LONGINT;
        when:       LONGINT;
        where:      Point;
        modifiers:  INTEGER;
        END;

    WindowPtr  = GrafPtr;
    WindowPeek = ^WindowRecord;
    WindowRecord = RECORD
        port:       GrafPort;
        windowKind: INTEGER;
        visible:    BOOLEAN;
        hilited:    BOOLEAN;
        goAwayFlag: BOOLEAN;
        spareFlag:  BOOLEAN;
        strucRgn:   RgnHandle;
        contRgn:    RgnHandle;
        updateRgn:  RgnHandle;
        title:      Str255;
        END;
    DialogPtr = WindowPtr;

    ControlRecord = RECORD
        ctlRect:    Rect;
        visible:    BOOLEAN;
        title:      STRING[31];
        END;
    ControlPtr    = ^ControlRecord;
    ControlHandle = ^ControlPtr;

    MenuInfo = RECORD
        menuID:      INTEGER;
        enableFlags: LONGINT;
        checks:      LONGINT;
        nItems:      INTEGER;
        menuData:    Str255;
        END;
    MenuPtr    = ^MenuInfo;
    MenuHandle = ^MenuPtr;

    SFReply = RECORD
        good:       BOOLEAN;
        copy:       BOOLEAN;
        fType:      ResType;
        vRefNum:    INTEGER;
        version:    INTEGER;
        fName:      STRING[63];
        END;

    ScrapStuff = RECORD
        scrapSize:   LONGINT;
        scrapHandle: Handle;
        scrapCount:  INTEGER;
        scrapState:  INTEGER;
        scrapName:   StringPtr;
        END;
    pScrapStuff = ^ScrapStuff;

VAR
    macScreenBits:  BitMap;     { MacPaint's screen }
    mainBufP:       QDPtr;      { its window buffers }
    altBufP:        QDPtr;
    macReady:       BOOLEAN;    { the data segment is there }

  { the host: the port of the ToolKit's window and where MacPaint's screen
    is in it, set while MacPaint has the mouse }
    hostPort:       GrafPtr;
    hostOffset:     Point;
    hostLive:       BOOLEAN;
    hostCursor:     BOOLEAN;    { MacPaint may set the cursor }

  { while MacPaint prints: the printer's port, and where the page, of 8 by
    10 inches, is on its paper }
    printPort:      GrafPtr;
    printPage:      Rect;

  { the first of MacPaint's alerts that UPaint has not shown yet, or 0 }
    alertWanted:    INTEGER;

  { the brush, for the Brush Shape dialog that is left without choosing }
    brushNow:       INTEGER;

  { what MacPaint's menus say: checked and enabled items }
    shimMenus:       ARRAY [1..8] OF MenuHandle;

{ the Toolbox for MacPaint }
FUNCTION  MacInit: BOOLEAN;
PROCEDURE ShowScreen;
PROCEDURE MacShowAll;       { ShowScreen, of all the screen }
PROCEDURE MacShown;         { the host's window shows all the screen now }
PROCEDURE MacBand(top: INTEGER; VAR band: BitMap);
PROCEDURE MacTrace(s: Str255; n: LONGINT);     { UMouse's Trace }
PROCEDURE MacFlush;                             { UMouse's TraceFlush }
{ A press at h, v on MacPaint's screen: the first read of the mouse after
  it is there, as on the Macintosh, where it came at once. Counts for
  finding faults start too }
PROCEDURE MacDownStart(h, v: INTEGER);
PROCEDURE MacDownEnd;      { and traces them }

{ Memory Manager }
FUNCTION  MacNewHandle(byteCount: LONGINT): Handle;
PROCEDURE DisposHandle(h: Handle);
PROCEDURE HLock(h: Handle);
PROCEDURE HUnlock(h: Handle);
PROCEDURE HPurge(h: Handle);
PROCEDURE HNoPurge(h: Handle);
FUNCTION  MaxMem(VAR grow: LONGINT): LONGINT;
FUNCTION  FreeMem: LONGINT;
FUNCTION  MemError: INTEGER;
PROCEDURE SetApplLimit(p: Ptr);
PROCEDURE SetGrowZone(p: Ptr);
PROCEDURE MoreMasters;
FUNCTION  StackPtr: LONGINT;
FUNCTION  WorstStack: LONGINT;

{ Event Manager }
FUNCTION  GetNextEvent(mask: INTEGER; VAR event: EventRecord): BOOLEAN;
PROCEDURE FlushEvents(mask, stopMask: INTEGER);
PROCEDURE MacGetMouse(VAR pt: Point);
FUNCTION  MacStillDown: BOOLEAN;
FUNCTION  TickCount: LONGINT;
PROCEDURE MacGetKeys(VAR keys: KeyMap);
FUNCTION  GetDoubleTime: LONGINT;
FUNCTION  GetCaretTime: LONGINT;
PROCEDURE SystemTask;
PROCEDURE SystemClick(event: EventRecord; w: WindowPtr);
FUNCTION  SystemEdit(item: INTEGER): BOOLEAN;
FUNCTION  OpenDeskAcc(name: Str255): INTEGER;
PROCEDURE SystemBeep(duration: INTEGER);
FUNCTION  Monkey: BOOLEAN;

{ Window Manager }
PROCEDURE InitWindows;
FUNCTION  NewWindow(storage: Ptr; bounds: Rect; title: Str255; visible: BOOLEAN;
                    procID: INTEGER; behind: WindowPtr; goAwayFlag: BOOLEAN;
                    refCon: LONGINT): WindowPtr;
FUNCTION  FindWindow(pt: Point; VAR w: WindowPtr): INTEGER;
PROCEDURE MacBeginUpdate(w: WindowPtr);
PROCEDURE MacEndUpdate(w: WindowPtr);
PROCEDURE MacValidRect(r: Rect);
PROCEDURE SetWTitle(w: WindowPtr; title: Str255);
PROCEDURE MacShowWindow(w: WindowPtr);
PROCEDURE MacHideWindow(w: WindowPtr);
PROCEDURE SelectWindow(w: WindowPtr);
FUNCTION  TrackGoAway(w: WindowPtr; pt: Point): BOOLEAN;
PROCEDURE WindPaint(flag: BOOLEAN);
PROCEDURE MacShieldCursor(shieldRect: Rect; offset: Point);
{ The cursor, MacPaint's: the Lisa's own while MacPaint follows the mouse,
  and nothing otherwise, as the ToolKit has the cursor then }
PROCEDURE MacSetCursor(crsr: Cursor);
PROCEDURE MacInitCursor;
PROCEDURE MacHideCursor;
PROCEDURE MacShowCursor;
PROCEDURE MacObscureCursor;
{ TRUE if MacPaint asked for that since the last time }
FUNCTION  CurHidden: BOOLEAN;
{ The next GetMouse gives the point that was pressed, again }
PROCEDURE MacPressAgain;
PROCEDURE GridMouse(hMask, vMask, hOffset, vOffset: INTEGER);
FUNCTION  GetRgnMax: INTEGER;

{ Control Manager }
FUNCTION  GetNewControl(id: INTEGER; w: WindowPtr): ControlHandle;
PROCEDURE ShowControl(c: ControlHandle);
PROCEDURE HideControl(c: ControlHandle);
FUNCTION  FindControl(pt: Point; w: WindowPtr; VAR c: ControlHandle): INTEGER;
FUNCTION  TrackControl(c: ControlHandle; pt: Point; action: ProcPtr): INTEGER;

{ Menu Manager }
PROCEDURE MacInitMenus;
FUNCTION  GetMenu(id: INTEGER): MenuHandle;
PROCEDURE MacInsertMenu(m: MenuHandle; beforeID: INTEGER);
PROCEDURE MacDrawMenuBar;
PROCEDURE AddResMenu(m: MenuHandle; theType: ResType);
FUNCTION  CountMItems(m: MenuHandle): INTEGER;
PROCEDURE MacCheckItem(m: MenuHandle; item: INTEGER; checked: BOOLEAN);
PROCEDURE MacEnableItem(m: MenuHandle; item: INTEGER);
PROCEDURE MacDisableItem(m: MenuHandle; item: INTEGER);
PROCEDURE MacHiliteMenu(id: INTEGER);
FUNCTION  MacMenuSelect(pt: Point): LONGINT;
FUNCTION  MacMenuKey(ch: CHAR): LONGINT;
PROCEDURE MySetItemStyle(menu: MenuHandle; item: INTEGER; txFace: INTEGER);
PROCEDURE MyGetItem(menu: MenuHandle; item: INTEGER; VAR itemString: Str63);

{ Dialog Manager }
PROCEDURE InitDialogs(restart: ProcPtr);
FUNCTION  GetNewDialog(id: INTEGER; storage: Ptr; behind: WindowPtr): DialogPtr;
PROCEDURE ModalDialog(filter: ProcPtr; VAR item: INTEGER);
PROCEDURE DisposDialog(d: DialogPtr);
FUNCTION  Alert(id: INTEGER; filter: ProcPtr): INTEGER;

{ TextEdit, fonts, resources }
PROCEDURE TEInit;
PROCEDURE TextBox(text: Ptr; length: LONGINT; box: Rect; just: INTEGER);
PROCEDURE InitFonts;
PROCEDURE GetFontName(fontNum: INTEGER; VAR name: Str255);
PROCEDURE GetFNum(name: Str255; VAR fontNum: INTEGER);
FUNCTION  RealFont(fontNum, size: INTEGER): BOOLEAN;
PROCEDURE SetFontLock(lock: BOOLEAN);
PROCEDURE MacTextFont(font: INTEGER);
PROCEDURE MacTextSize(size: INTEGER);
PROCEDURE MacDrawChar(ch: CHAR);
FUNCTION  MacCharWidth(ch: CHAR): INTEGER;
FUNCTION  GetResource(theType: ResType; id: INTEGER): Handle;
FUNCTION  GetString(id: INTEGER): StringHandle;
FUNCTION  MacGetCursor(id: INTEGER): Handle;
FUNCTION  GetPicture(id: INTEGER): PicHandle;
PROCEDURE MapCursor(tool, lineSize, brush: INTEGER; dstPtr: QDPtr);
PROCEDURE MacMoov(dh, dv: INTEGER);

{ Scrap Manager }
FUNCTION  ZeroScrap: LONGINT;
FUNCTION  UnloadScrap: LONGINT;
FUNCTION  InfoScrap: pScrapStuff;
{ What is at addr, of size bytes, is the scrap: text, or a picture }
PROCEDURE ScrapPut(isText: BOOLEAN; addr, size: LONGINT);
FUNCTION  MacGetScrap(h: Handle; theType: ResType; VAR offset: LONGINT): LONGINT;
FUNCTION  MacPutScrap(length: LONGINT; theType: ResType; source: Ptr): LONGINT;

{ Printing }
PROCEDURE PrDrvrOpen;
PROCEDURE PrDrvrClose;
FUNCTION  PrDrvrVers: INTEGER;
PROCEDURE PrNoPurge;
PROCEDURE PrPurge;
PROCEDURE PrCtlCall(iWhichCtl: INTEGER; lParam1, lParam2, lParam3: LONGINT);

{ Standard File }
PROCEDURE SFGetFile(where: Point; prompt: Str255; fileFilter: ProcPtr; numTypes: INTEGER;
                    typeList: Ptr; dlgHook: ProcPtr; reply: Ptr);
PROCEDURE SFPutFile(where: Point; prompt: Str255; origName: Str255; dlgHook: ProcPtr;
                    reply: Ptr);

{ Segment Loader }
PROCEDURE UnloadSeg(p: Ptr);
PROCEDURE ExitToShell;
PROCEDURE EjectReset;

{ MacPaint's files, which were its PaintAsm's: here, files in memory }
PROCEDURE FlushVol(driveNum: INTEGER);
FUNCTION  FinderDoc(VAR drive, version: INTEGER; strPtr: QDPtr): INTEGER;
PROCEDURE SetDocType(drive, version: INTEGER; docName: Str255);
FUNCTION  CheckPntg(drive, version: INTEGER; docName: Str255): BOOLEAN;
PROCEDURE FileInfo(drive, version: INTEGER; fName: Str255; VAR fileDate, fileSize: LONGINT);
FUNCTION  DiskSpace(drive: INTEGER): LONGINT;
FUNCTION  CountFiles(drive: INTEGER; VAR str: Str63): INTEGER;
FUNCTION  NextFile(drive: INTEGER; index: INTEGER; fileType: ResType;
                   VAR str: Str63; VAR version: INTEGER): BOOLEAN;
FUNCTION  MacCreateFile(drive, version: INTEGER; fileName: Str255): INTEGER;
FUNCTION  DeleteFile(drive, version: INTEGER; fileName: Str255): INTEGER;
FUNCTION  OpenFile(drive, version: INTEGER; fileName: Str255;
                   ownBuf: QDPtr; VAR refNum: INTEGER): INTEGER;
FUNCTION  CloseFile(refNum: INTEGER): INTEGER;
FUNCTION  SetEOF(refNum: INTEGER; byteCount: LONGINT): INTEGER;
FUNCTION  ReadData(refNum: INTEGER; VAR startByte: LONGINT; byteCount: LONGINT;
                   bufPtr: QDPtr): INTEGER;
FUNCTION  WriteData(refNum: INTEGER; VAR startByte: LONGINT; byteCount: LONGINT;
                    bufPtr: QDPtr): INTEGER;

{ the Macintosh's ROM }
PROCEDURE MacPackBits(VAR srcPtr, dstPtr: QDPtr; srcBytes: INTEGER);
PROCEDURE MacUnpackBits(VAR srcPtr, dstPtr: QDPtr; dstBytes: INTEGER);


IMPLEMENTATION

{$S MacTB }    { a segment of its own: the blank one is MacPaint's, and full }

CONST
    segBytes    = 262144;       { the data segment: 256K, of which the heap
                                  is 167K. On a Lisa of 1 MB every K counts:
                                  it was 352K, and opening a document took
                                  twice as long as with 2 MB }
    screenBytes = 32768;        { the screen, 90 * 364 bytes, rounded up }
    shadowStart = 57728;        { after the screen and the two buffers: the
                                  screen as the window shows it }
    heapStart   = 90496;        { after that }
    maxHandles  = 200;
    maxFiles    = 5;            { the document, Paint1, Paint2, the scrap, one more }
    eofErr      = -39;
    fnfErr      = -43;
    dupFNErr    = -48;
    tooManyErr  = -42;
    paintFontNum = 249;
    nFonts      = 4;            { the fonts of the Font menu: }
    fontBase    = 200;          { their numbers for MacPaint are 201 and on }

TYPE
    LongPtr = ^LONGINT;
    BytePtr = ^QDByte;
    MacFile = RECORD
        name:   STRING[63];
        data:   Handle;         { NIL: no file }
        size:   LONGINT;        { its bytes }
        room:   LONGINT;        { the bytes of the handle }
        isOpen: BOOLEAN;
        END;

VAR
    segBase:    LONGINT;        { the data segment's address }
    bandBuf:    ARRAY [0..4095] OF INTEGER;     { MacBand's rows: 8K, 128 rows of 64 bytes }
    screenArea: Rect;           { the part of the screen the Macintosh had: 512 by 342 }
    shadowP:    QDPtr;          { the screen as the host's window shows it }
    lastShow:   LONGINT;        { when ShowScreen last copied }
    heapPtr:    LONGINT;        { the first byte of the heap }
    heapLim:    LONGINT;        { the byte after it }
    masters:    ARRAY [1..maxHandles] OF QDPtr;
    files:      ARRAY [1..maxFiles] OF MacFile;
    lastMemErr: INTEGER;
    paintPorts: ARRAY [1..4] OF GrafPtr;  { the ports whose font is MacPaint's own, 249 }
    nPaintPorts: INTEGER;
    curFamily:  INTEGER;        { the font MacPaint chose of the Font menu's, 1 and on }
    familyPort: GrafPtr;        { and its port, or NIL }
    cursors:    ARRAY [1..4] OF Handle;  { GetCursor's }
    glyphOf:    ARRAY [0..255] OF INTEGER;      { font 249: which glyph a char is, or 0 }
    glyphs:     ARRAY [1..maxGlyphs] OF Bits16;
    nGlyphs:    INTEGER;
    wPorts:     ARRAY [1..4] OF WindowPeek;
    nWindows:   INTEGER;
    scrap:      ScrapStuff;
    scrapName:  Str255;
    scrapText:  BOOLEAN;        { the scrap is text, not a picture }
    ticks:      LONGINT;
    polls:      LONGINT;        { for finding faults: GetMouse's, since the press }
    shows:      LONGINT;        { ShowScreen's }
    showMs:     LONGINT;        { the time in ShowScreen }
    toBandMs:   LONGINT;        { of which in copies to the band }
    compareMs:  LONGINT;        { and in comparing with the shadow }
    rowsShown:  LONGINT;
    menuStore:  ARRAY [1..8] OF MenuInfo;
    menuPtrs:   ARRAY [1..8] OF MenuPtr;
    nMenus:     INTEGER;
    patList:    PACKED ARRAY [0..305] OF 0..255;    { a 'PAT#': count, 38 patterns }
    patHandle:  QDPtr;
    strHolder:  Str255;
    strPtr:     StringPtr;
    ctlStore:   ARRAY [1..4] OF ControlRecord;
    ctlPtrs:    ARRAY [1..4] OF ControlPtr;
    nControls:  INTEGER;
    dlgRec:     WindowRecord;   { the dialog: one at a time }
    dlgAlive:   BOOLEAN;        { it is on the screen }
    dlgFrame:   Rect;           { where, with its border }
    dlgUnder:   Handle;         { what it covers }
    dlgCount:   INTEGER;        { its items: }
    dlgRects:   ARRAY [1..3] OF Rect;
    dlgNames:   ARRAY [1..3] OF STRING[31];     { a button's title, or '' }
    dlgQuit:    INTEGER;        { the item that leaves it as it was }
    printRow:   LONGINT;        { rows of the page printed, 144 to the inch }
    lastKind:   INTEGER;        { HostEvent's answer to GetNextEvent }
    ctlForced:  BOOLEAN;        { the Cancel button is pressed for the user }
    pressPending: BOOLEAN;      { the mouse is to be read where it was pressed, }
    pressPt:    Point;          { here, on the screen }
    obscured:   BOOLEAN;        { MacPaint wants the cursor hidden }


{ ---------------------------------------------------------- the heap }

{ The heap is blocks, each a LONGINT of its size (with the header, a
  multiple of 4) and a LONGINT that is 0 if it is free, else the index of
  its master pointer. Blocks are never moved: a handle's master pointer
  points after the header for as long as the handle lives }

FUNCTION LongAt(addr: LONGINT): LONGINT;
VAR p: LongPtr;
BEGIN
    p := POINTER(addr);
    LongAt := p^;
END;

PROCEDURE SetLongAt(addr, value: LONGINT);
VAR p: LongPtr;
BEGIN
    p := POINTER(addr);
    p^ := value;
END;

PROCEDURE InitMacHeap;
VAR i: INTEGER;
BEGIN
    heapPtr := segBase + heapStart;
    heapLim := segBase + segBytes;
    SetLongAt(heapPtr, heapLim - heapPtr);
    SetLongAt(heapPtr + 4, 0);
    FOR i := 1 TO maxHandles DO
        masters[i] := NIL;
END;

FUNCTION MacNewHandle{(byteCount: LONGINT): Handle};
VAR need, size, b, rest: LONGINT;
    i, m: INTEGER;
BEGIN
    MacNewHandle := NIL;
    lastMemErr := -108;
    IF NOT macReady THEN
        EXIT(MacNewHandle);
    m := 0;
    FOR i := maxHandles DOWNTO 1 DO
        IF masters[i] = NIL THEN
            m := i;
    IF m = 0 THEN
        EXIT(MacNewHandle);
    need := (byteCount + 8 + 3) DIV 4 * 4;
    b := heapPtr;
    WHILE b < heapLim DO
        BEGIN
        size := LongAt(b);
        IF (LongAt(b + 4) = 0) AND (size >= need) THEN
            BEGIN
            rest := size - need;
            IF rest >= 16 THEN
                BEGIN
                SetLongAt(b, need);
                SetLongAt(b + need, rest);
                SetLongAt(b + need + 4, 0);
                END;
            SetLongAt(b + 4, m);
            masters[m] := POINTER(b + 8);
            MacNewHandle := @masters[m];
            lastMemErr := 0;
            EXIT(MacNewHandle);
            END;
        b := b + size;
        END;
END;

PROCEDURE DisposHandle{(h: Handle)};
VAR b, next: LONGINT;
    i: INTEGER;
BEGIN
    IF h = NIL THEN
        EXIT(DisposHandle);
    IF h^ = NIL THEN
        EXIT(DisposHandle);
    b := ORD(h^) - 8;
    SetLongAt(b + 4, 0);
    h^ := NIL;
    { join the free blocks }
    b := heapPtr;
    WHILE b < heapLim DO
        BEGIN
        next := b + LongAt(b);
        IF (LongAt(b + 4) = 0) AND (next < heapLim) THEN
            IF LongAt(next + 4) = 0 THEN
                BEGIN
                SetLongAt(b, LongAt(b) + LongAt(next));
                next := b;
                END;
        b := next;
        END;
END;

FUNCTION MaxMem{(VAR grow: LONGINT): LONGINT};
CONST maxBuffer = 16384;
VAR b, best: LONGINT;
BEGIN
    grow := 0;
    best := 0;
    IF macReady THEN
        BEGIN
        b := heapPtr;
        WHILE b < heapLim DO
            BEGIN
            IF (LongAt(b + 4) = 0) AND (LongAt(b) - 8 > best) THEN
                best := LongAt(b) - 8;
            b := b + LongAt(b);
            END;
        END;
    { MacPaint takes what this says for a buffer it reads its files into,
      files that are on a disk on the Macintosh, and here in this heap:
      the rest is for them. Less than a 128K Macintosh had free: it reads
      in more pieces }
    IF best > maxBuffer THEN
        best := maxBuffer;
    MaxMem := best;
END;

FUNCTION FreeMem{: LONGINT};
VAR b, total: LONGINT;
BEGIN
    total := 0;
    IF macReady THEN
        BEGIN
        b := heapPtr;
        WHILE b < heapLim DO
            BEGIN
            IF LongAt(b + 4) = 0 THEN
                total := total + LongAt(b) - 8;
            b := b + LongAt(b);
            END;
        END;
    FreeMem := total;
END;

FUNCTION  MemError{: INTEGER};
BEGIN
    MemError := lastMemErr;
END;

PROCEDURE HLock{(h: Handle)};       BEGIN END;
PROCEDURE HUnlock{(h: Handle)};     BEGIN END;
PROCEDURE HPurge{(h: Handle)};      BEGIN END;
PROCEDURE HNoPurge{(h: Handle)};    BEGIN END;
PROCEDURE SetApplLimit{(p: Ptr)};   BEGIN lastMemErr := 0; END;
PROCEDURE SetGrowZone{(p: Ptr)};    BEGIN END;
PROCEDURE MoreMasters;              BEGIN END;

FUNCTION  StackPtr{: LONGINT};
VAR local: LONGINT;
BEGIN
    StackPtr := ORD(@local);
END;

FUNCTION  WorstStack{: LONGINT};
BEGIN
    WorstStack := 0;
END;


{ ---------------------------------------------------------- the screen }

{ count long words of zeros at addr }
PROCEDURE ClearLongs(addr, count: LONGINT);
VAR p: LongPtr;
BEGIN
    p := POINTER(addr);
    WHILE count > 0 DO
        BEGIN
        p^ := 0;
        p := POINTER(ORD(p) + 4);
        count := count - 1;
        END;
END;

{ The data segment, the screen in it, and the heap. Called once }
FUNCTION MacInit{: BOOLEAN};
VAR i: INTEGER;
BEGIN
    { Lisa Pascal does not clear the global variables: they are set here,
      before anything else of the Toolbox is called }
    TraceStart;
    lastShow := 0;
    obscured := FALSE;
    pressPending := FALSE;
    macReady := FALSE;
    hostLive := FALSE;
    hostCursor := TRUE;
    hostPort := NIL;
    nWindows := 0;
    nControls := 0;
    alertWanted := 0;
    printPort := NIL;
    dlgAlive := FALSE;
    dlgUnder := NIL;
    ctlForced := FALSE;
    lastKind := evNone;
    brushNow := 0;
    nMenus := 0;
    nPaintPorts := 0;
    FOR i := 1 TO 4 DO
        cursors[i] := NIL;
    ticks := 0;
    lastMemErr := 0;
    FOR i := 1 TO maxFiles DO
        BEGIN
        files[i].data := NIL;
        files[i].size := 0;
        files[i].room := 0;
        files[i].isOpen := FALSE;
        END;
    FOR i := 1 TO 8 DO
        shimMenus[i] := NIL;
    scrap.scrapSize := 0;
    scrap.scrapHandle := NIL;
    scrap.scrapCount := 0;
    scrap.scrapState := 0;
    BEGIN
        IF MakeSegment(segBytes, segBase) THEN
            BEGIN
            macReady := TRUE;
            WITH macScreenBits DO
                BEGIN
                baseAddr := POINTER(segBase);
                rowBytes := msRow;
                SetRect(bounds, 0, 0, msWidth, msHeight);
                END;
            SetRect(screenArea, 0, 0, 512, 342);
            mainBufP := POINTER(segBase + screenBytes);
            altBufP := POINTER(segBase + screenBytes + winBufBytes);
            { a data segment is not cleared when it is made }
            shadowP := POINTER(segBase + shadowStart);
            ClearLongs(segBase, heapStart DIV 4);
            InitMacHeap;
            END;
        END;
    MacInit := macReady;
END;

{ written at once: what LPTRACE traces may be just before a crash }
PROCEDURE MacTrace{(s: Str255; n: LONGINT)};
BEGIN
    Trace(s, n);
    TraceFlush;
END;

PROCEDURE MacFlush;
BEGIN
    TraceFlush;
END;

PROCEDURE MacDownStart{(h, v: INTEGER)};
BEGIN
    pressPending := TRUE;
    SetPt(pressPt, h, v);
    polls := 0;
    shows := 0;
    showMs := 0;
    toBandMs := 0;
    compareMs := 0;
    rowsShown := 0;
    Trace('press', 0);
END;

PROCEDURE MacPressAgain;
BEGIN
    pressPending := TRUE;
END;

PROCEDURE MacDownEnd;
BEGIN
    pressPending := FALSE;
    Trace('released, polls', polls);
    Trace('  shows', shows);
    Trace('  ms showing', showMs);
    Trace('  of which to the band', toBandMs);
    Trace('  of which comparing', compareMs);
    Trace('  rows shown', rowsShown);
    TraceFlush;
END;

{ Copies MacPaint's screen to the host's window }
PROCEDURE CopyArea(area: Rect; off: INTEGER; VAR band: BitMap); FORWARD;

{ Rows top to top+bandRows-1 of the screen's first 512 columns (fewer at
  its bottom), in a buffer of the process: QuickDraw hangs copying to the
  display from a private data segment, but not from the process's own
  memory, nor from a data segment to that. band's bounds are where the
  rows are on the screen }
PROCEDURE MacBand{(top: INTEGER; VAR band: BitMap)};
VAR area: Rect;
BEGIN
    SetRect(area, 0, top, 512, 342);
    CopyArea(area, 0, band);
END;

{ As much as fits in the buffer of the screen's area area, from its top:
  its rows are fewer if it is wide. band's bounds are where that is on the
  screen. Its bits are where a copy to a bitmap where pixel x is at bit
  x + off of a row needs no shifting: such a copy is three times as fast }
PROCEDURE CopyArea{(area: Rect; off: INTEGER; VAR band: BitMap)};
VAR rows, left: INTEGER;
BEGIN
    { the band's first bit is a pixel x where x + off is a multiple of 16 }
    left := area.left - ((area.left + off) MOD 16 + 16) MOD 16;
    band.baseAddr := @bandBuf;
    band.rowBytes := ((area.right - left + 15) DIV 16) * 2;
    rows := SIZEOF(bandBuf) DIV band.rowBytes;
    IF area.bottom > area.top + rows THEN
        area.bottom := area.top + rows;
    SetRect(band.bounds, left, area.top, left + band.rowBytes * 8, area.bottom);
    CopyBits(macScreenBits, band, area, area, srcCopy, NIL);
END;

PROCEDURE CopyLongs(srcPtr, dstPtr: QDPtr; longCount: INTEGER);       EXTERNAL;
PROCEDURE DiffRows(a, b: QDPtr; rowBytes, longs, rows: INTEGER;
                   VAR first, last: INTEGER);                          EXTERNAL;

{ Copies the screen's area area to the host's window: the rows of it that
  have changed since the window showed them, which the shadow screen has }
PROCEDURE ShowArea(area: Rect);
VAR savePort: GrafPtr;
    band: BitMap;
    dst: Rect;
    row, first, last, top, off, byte, longs: INTEGER;
    rowAt: LONGINT;
    t, t2: LONGINT;
BEGIN
    t := Millis;
    { whole longs of each row: from a multiple of 32 pixels }
    byte := (area.left DIV 32) * 4;
    longs := ((area.right + 31) DIV 32) - area.left DIV 32;
    rowAt := LONGINT(area.top) * msRow + byte;
    DiffRows(POINTER(ORD(macScreenBits.baseAddr) + rowAt), POINTER(ORD(shadowP) + rowAt),
             msRow, longs, area.bottom - area.top, first, last);
    IF first >= 0 THEN
        BEGIN
        first := first + area.top;
        last := last + area.top;
        rowAt := LONGINT(first) * msRow + byte;
        FOR row := first TO last DO
            BEGIN
            CopyLongs(POINTER(ORD(macScreenBits.baseAddr) + rowAt),
                      POINTER(ORD(shadowP) + rowAt), longs);
            rowAt := rowAt + msRow;
            END;
        END;
    compareMs := compareMs + Millis - t;
    IF first >= 0 THEN
        BEGIN
        GetPort(savePort);
        SetPort(hostPort);
        { where a pixel of MacPaint's screen is in the display's rows }
        off := hostOffset.h - hostPort^.portBits.bounds.left;
        top := first;
        WHILE top <= last DO
            BEGIN
            area.top := top;
            area.bottom := last + 1;
            t2 := Millis;
            CopyArea(area, off, band);
            toBandMs := toBandMs + Millis - t2;
            area.bottom := band.bounds.bottom;
            dst := area;
            OffsetRect(dst, hostOffset.h, hostOffset.v);
            CopyBits(band, hostPort^.portBits, area, dst, srcCopy, NIL);
            top := band.bounds.bottom;
            END;
        SetPort(savePort);
        rowsShown := rowsShown + last + 1 - first;
        END;
    shows := shows + 1;
    showMs := showMs + Millis - t;
END;

{ Copies MacPaint's screen to the host's window, where MacPaint follows
  the mouse: the part of it the current port has, where MacPaint draws as
  it follows the mouse. At most 20 times a second: a copy takes about
  30 ms, and MacPaint draws smoother lines the more often it reads the
  mouse }
PROCEDURE ShowScreen;
CONST every = 50;           { milliseconds between copies, at least }
VAR area: Rect;
    now: LONGINT;
BEGIN
    now := Millis;
    IF hostLive AND (now - lastShow >= every) THEN
        BEGIN
        lastShow := now;
        area := thePort^.portRect;
        { from the port's coordinates to the screen's }
        OffsetRect(area, -thePort^.portBits.bounds.left, -thePort^.portBits.bounds.top);
        IF SectRect(area, screenArea, area) THEN
            ShowArea(area);
        END;
END;

PROCEDURE MacShowAll;
BEGIN
    IF hostLive THEN
        ShowArea(screenArea);
END;

PROCEDURE MacShown;
BEGIN
    CopyLongs(macScreenBits.baseAddr, shadowP, screenBytes DIV 4);
END;


{ ---------------------------------------------------------- events }

FUNCTION  GetNextEvent{(mask: INTEGER; VAR event: EventRecord): BOOLEAN};
VAR area: Rect;
    pt: Point;
    ch: CHAR;
    shifted: BOOLEAN;
    kind, i: INTEGER;
BEGIN
    { The polygons' loop waits here, which any key ends: what is not for
      MacPaint is a key to it, so that it ends and the ToolKit gets the event }
    IF printPort <> NIL THEN
        BEGIN
        { it looks for a press on its Cancel button, which is not shown }
        event.what := nullEvent;
        GetNextEvent := FALSE;
        EXIT(GetNextEvent);
        END;
    kind := evOther;
    ch := CHR(0);
    shifted := FALSE;
    SetPt(pt, 0, 0);
    IF hostLive THEN
        BEGIN
        area := screenArea;
        OffsetRect(area, hostOffset.h, hostOffset.v);
        kind := HostEvent(hostPort, area, pt, ch, shifted);
        END;
    event.what := nullEvent;
    CASE kind OF
        evPress: event.what := mouseDown;
        evLift:  event.what := mouseUp;
        evKey, evOther: event.what := keyDown;
        OTHERWISE
        END;
    event.message := ORD(ch);
    event.when := TickCount;
    event.where.h := pt.h - hostOffset.h;
    event.where.v := pt.v - hostOffset.v;
    event.modifiers := 0;
    IF shifted THEN
        event.modifiers := shiftKey;
    { Show Page waits for a press only, with its buttons there: a press on
      Cancel, for what is not for MacPaint }
    ctlForced := FALSE;
    FOR i := 1 TO nControls DO
        IF ctlStore[i].visible THEN
            IF kind = evNone THEN
                { it does not read the mouse, which shows the screen }
                ShowScreen
            ELSE IF kind = evPress THEN
                BEGIN
                pressPending := TRUE;
                pressPt := event.where;
                END
            ELSE IF (kind = evOther) AND (ctlStore[i].title = 'Cancel') THEN
                BEGIN
                ctlForced := TRUE;
                event.what := mouseDown;
                WITH ctlStore[i].ctlRect, wPorts[1]^.contRgn^^.rgnBBox.topLeft DO
                    BEGIN
                    event.where.h := h + (left + right) DIV 2;
                    event.where.v := v + (top + bottom) DIV 2;
                    END;
                END;
    lastKind := kind;
    GetNextEvent := kind <> evNone;
END;

PROCEDURE FlushEvents{(mask, stopMask: INTEGER)};   BEGIN END;

{ The mouse in the current port's coordinates: from the host's window to
  MacPaint's screen, and from there to the port }
PROCEDURE MacGetMouse{(VAR pt: Point)};
VAR savePort: GrafPtr;
BEGIN
    ShowScreen;
    IF hostLive AND pressPending THEN
        BEGIN
        pressPending := FALSE;
        pt := pressPt;
        GlobalToLocal(pt);
        END
    ELSE IF hostLive THEN
        BEGIN
        GetPort(savePort);
        SetPort(hostPort);
        MouseAt(pt);
        SetPort(savePort);
        pt.h := pt.h - hostOffset.h;
        pt.v := pt.v - hostOffset.v;
        GlobalToLocal(pt);
        END
    ELSE
        SetPt(pt, 0, 0);
    polls := polls + 1;
END;

FUNCTION  MacStillDown{: BOOLEAN};
VAR down: BOOLEAN;
BEGIN
    IF hostLive THEN
        down := MouseStillDown
    ELSE
        down := FALSE;
    MacStillDown := down;
END;

{ The Macintosh's clock, in sixtieths of a second }
FUNCTION  TickCount{: LONGINT};
BEGIN
    TickCount := Millis * 3 DIV 50;
END;

{ Of the keys, only the two MacPaint looks at, by their codes there: Shift
  for a wider shadow, Option to scroll FatBits with the pencil }
PROCEDURE MacGetKeys{(VAR keys: KeyMap)};
CONST macShift = 63; macOption = 61;
VAR i: INTEGER;
    shift, option: BOOLEAN;
BEGIN
    FOR i := 0 TO 127 DO
        keys[i] := FALSE;
    KeysHeld(shift, option);
    IF shift THEN
        BitSet(@keys, macShift);
    IF option THEN
        BitSet(@keys, macOption);
END;

FUNCTION  GetDoubleTime{: LONGINT};     BEGIN GetDoubleTime := 30; END;
FUNCTION  GetCaretTime{: LONGINT};      BEGIN GetCaretTime := 30; END;
PROCEDURE SystemTask;                   BEGIN END;
PROCEDURE SystemClick{(event: EventRecord; w: WindowPtr)};  BEGIN END;
FUNCTION  SystemEdit{(item: INTEGER): BOOLEAN};  BEGIN SystemEdit := FALSE; END;
FUNCTION  OpenDeskAcc{(name: Str255): INTEGER};  BEGIN OpenDeskAcc := 0; END;
PROCEDURE SystemBeep{(duration: INTEGER)};      BEGIN END;
FUNCTION  Monkey{: BOOLEAN};            BEGIN Monkey := FALSE; END;


{ ---------------------------------------------------------- windows }

PROCEDURE InitWindows;
BEGIN
    nWindows := 0;
END;

{ A window: a port on MacPaint's screen, its content where bounds says, and
  a title bar above it, as the Macintosh's }
FUNCTION  NewWindow{(storage: Ptr; bounds: Rect; title: Str255; visible: BOOLEAN;
                    procID: INTEGER; behind: WindowPtr; goAwayFlag: BOOLEAN;
                    refCon: LONGINT): WindowPtr};
VAR w: WindowPeek;
    frame: Rect;
BEGIN
    w := POINTER(ORD(storage));
    OpenPort(@w^.port);
    SetPortBits(macScreenBits);
    PortSize(bounds.right - bounds.left, bounds.bottom - bounds.top);
    MovePortTo(bounds.left, bounds.top);
    w^.visible := visible;
    w^.hilited := TRUE;
    w^.goAwayFlag := goAwayFlag;
    w^.windowKind := 8;
    w^.title := title;
    w^.strucRgn := NewRgn;
    w^.contRgn := NewRgn;
    w^.updateRgn := NewRgn;
    frame := bounds;
    IF goAwayFlag THEN
        frame.top := frame.top - 19;    { the title bar }
    InsetRect(frame, -1, -1);
    RectRgn(w^.strucRgn, frame);
    RectRgn(w^.contRgn, bounds);
    nWindows := nWindows + 1;
    wPorts[nWindows] := w;
    IF goAwayFlag THEN
        BEGIN
        { the frame and the title bar, drawn in screen coordinates, out
          of the port's rectangle }
        SetOrigin(bounds.left, bounds.top);
        RectRgn(w^.port.visRgn, macScreenBits.bounds);
        ClipRect(macScreenBits.bounds);
        EraseRect(frame);
        FrameRect(frame);
        MoveTo(frame.left, bounds.top - 1);
        LineTo(frame.right - 1, bounds.top - 1);
        MoveTo(frame.left + (frame.right - frame.left - StringWidth(title)) DIV 2,
               bounds.top - 6);
        DrawString(title);
        SetOrigin(0, 0);
        ClipRect(w^.port.portRect);
        END;
    { what of the screen the window has: its content, and for the desk, not
      what the first window has }
    RectRgn(w^.port.visRgn, w^.port.portRect);
    IF nWindows > 1 THEN
        DiffRgn(w^.port.visRgn, wPorts[1]^.strucRgn, w^.port.visRgn);
    NewWindow := @w^.port;
END;

FUNCTION  FindWindow{(pt: Point; VAR w: WindowPtr): INTEGER};
VAR i: INTEGER;
BEGIN
    FindWindow := inDesk;
    w := NIL;
    FOR i := nWindows DOWNTO 1 DO
        IF PtInRgn(pt, wPorts[i]^.strucRgn) THEN
            BEGIN
            w := @wPorts[i]^.port;
            IF PtInRgn(pt, wPorts[i]^.contRgn) THEN
                FindWindow := inContent
            ELSE
                FindWindow := inDrag;
            END;
    { the first window is in front of the desk }
    IF nWindows > 0 THEN
        IF PtInRgn(pt, wPorts[1]^.strucRgn) THEN
            BEGIN
            w := @wPorts[1]^.port;
            IF PtInRgn(pt, wPorts[1]^.contRgn) THEN
                FindWindow := inContent
            ELSE
                FindWindow := inDrag;
            END;
END;

PROCEDURE MacBeginUpdate{(w: WindowPtr)};  BEGIN END;
PROCEDURE MacEndUpdate{(w: WindowPtr)};    BEGIN END;
PROCEDURE MacValidRect{(r: Rect)};         BEGIN END;
PROCEDURE SetWTitle{(w: WindowPtr; title: Str255)};  BEGIN END;
PROCEDURE MacShowWindow{(w: WindowPtr)};   BEGIN END;
PROCEDURE MacHideWindow{(w: WindowPtr)};   BEGIN END;
PROCEDURE SelectWindow{(w: WindowPtr)}; BEGIN END;
FUNCTION  TrackGoAway{(w: WindowPtr; pt: Point): BOOLEAN};  BEGIN TrackGoAway := FALSE; END;
PROCEDURE WindPaint{(flag: BOOLEAN)};   BEGIN END;
PROCEDURE MacShieldCursor{(shieldRect: Rect; offset: Point)};  BEGIN END;

PROCEDURE MacSetCursor{(crsr: Cursor)};
BEGIN
    IF hostLive AND hostCursor THEN
        SetCursor(crsr);
END;

PROCEDURE MacInitCursor;
BEGIN
    IF hostLive AND hostCursor THEN
        InitCursor;
END;

{ MacPaint hid the cursor where it drew on the screen; here it draws on
  its own, out of sight }
PROCEDURE MacHideCursor;     BEGIN END;
PROCEDURE MacShowCursor;     BEGIN END;

{ the ToolKit sets the cursor after MacPaint has had the key or the press }
PROCEDURE MacObscureCursor;
BEGIN
    obscured := TRUE;
END;

FUNCTION  CurHidden{: BOOLEAN};
BEGIN
    CurHidden := obscured;
    obscured := FALSE;
END;
PROCEDURE GridMouse{(hMask, vMask, hOffset, vOffset: INTEGER)};  BEGIN END;
FUNCTION  GetRgnMax{: INTEGER};         BEGIN GetRgnMax := 0; END;


{ ---------------------------------------------------------- controls }

{ A button, in the current port, which keeps its pen and its font }
PROCEDURE DrawBtn(r: Rect; title: Str255);
VAR pen: PenState;
    font, size, mode: INTEGER;
    face: Style;
BEGIN
    GetPenState(pen);
    font := thePort^.txFont;
    size := thePort^.txSize;
    mode := thePort^.txMode;
    face := thePort^.txFace;
    PenNormal;
    TextFont(systemFont);
    TextFace([]);
    TextMode(srcOr);
    EraseRoundRect(r, 8, 8);
    FrameRoundRect(r, 8, 8);
    MoveTo(r.left + (r.right - r.left - StringWidth(title)) DIV 2,
           (r.top + r.bottom) DIV 2 + 4);
    DrawString(title);
    TextFont(font);
    TextSize(size);
    TextMode(mode);
    TextFace(face);
    SetPenState(pen);
END;

{ Follows the mouse, pressed on a button of the current port: TRUE if it
  goes up there }
FUNCTION TrackBtn(r: Rect): BOOLEAN;
VAR pt: Point;
    inside: BOOLEAN;
BEGIN
    inside := FALSE;
    REPEAT
        MacGetMouse(pt);
        IF PtInRect(pt, r) <> inside THEN
            BEGIN
            inside := NOT inside;
            InvertRoundRect(r, 8, 8);
            END;
    UNTIL NOT MacStillDown;
    IF inside THEN
        InvertRoundRect(r, 8, 8);
    TrackBtn := inside;
END;

FUNCTION  GetNewControl{(id: INTEGER; w: WindowPtr): ControlHandle};
BEGIN
    nControls := nControls + 1;
    WITH ctlStore[nControls] DO
        BEGIN
        { as MacPaint's resource file has them }
        IF id = 2501 THEN
            BEGIN
            SetRect(ctlRect, 320, 172, 400, 190);
            title := 'OK';
            END
        ELSE
            BEGIN
            SetRect(ctlRect, 320, 206, 400, 224);
            title := 'Cancel';
            END;
        visible := FALSE;
        END;
    ctlPtrs[nControls] := @ctlStore[nControls];
    GetNewControl := @ctlPtrs[nControls];
END;

PROCEDURE ShowControl{(c: ControlHandle)};
BEGIN
    c^^.visible := TRUE;
    DrawBtn(c^^.ctlRect, c^^.title);
END;

PROCEDURE HideControl{(c: ControlHandle)};  BEGIN c^^.visible := FALSE; END;
FUNCTION  FindControl{(pt: Point; w: WindowPtr; VAR c: ControlHandle): INTEGER};
VAR i: INTEGER;
BEGIN
    c := NIL;
    FindControl := 0;
    FOR i := 1 TO nControls DO
        IF ctlStore[i].visible THEN
            IF PtInRect(pt, ctlStore[i].ctlRect) THEN
                BEGIN
                c := @ctlPtrs[i];
                FindControl := 1;
                END;
END;
FUNCTION  TrackControl{(c: ControlHandle; pt: Point; action: ProcPtr): INTEGER};
BEGIN
    TrackControl := 0;
    IF ctlForced THEN
        TrackControl := 1
    ELSE IF TrackBtn(c^^.ctlRect) THEN
        TrackControl := 1;
END;


{ ---------------------------------------------------------- menus }

{ Menus are not shown: the ToolKit has the menus. These keep what MacPaint
  checks and enables, for the ToolKit to ask }

PROCEDURE MacInitMenus;
BEGIN
    nMenus := 0;
END;

FUNCTION  GetMenu{(id: INTEGER): MenuHandle};
BEGIN
    IF (id >= 1) AND (id <= 8) THEN
        BEGIN
        WITH menuStore[id] DO
            BEGIN
            menuID := id;
            enableFlags := -1;
            checks := 0;
            nItems := 20;
            menuData := ' ';
            END;
        menuPtrs[id] := @menuStore[id];
        shimMenus[id] := @menuPtrs[id];
        GetMenu := shimMenus[id];
        END
    ELSE
        GetMenu := NIL;
END;

PROCEDURE MacInsertMenu{(m: MenuHandle; beforeID: INTEGER)};  BEGIN END;
PROCEDURE MacDrawMenuBar;                                      BEGIN END;
PROCEDURE AddResMenu{(m: MenuHandle; theType: ResType)};    BEGIN END;

{ MacPaint asks it of the Font menu only }
FUNCTION  CountMItems{(m: MenuHandle): INTEGER};
BEGIN
    CountMItems := nFonts;
END;

PROCEDURE SetBit(VAR flags: LONGINT; item: INTEGER; on: BOOLEAN);
BEGIN
    IF (item >= 0) AND (item <= 31) THEN
        IF on THEN
            flags := BitOr(flags, BitShift(1, item))
        ELSE
            flags := BitAnd(flags, BitNot(BitShift(1, item)));
END;

PROCEDURE MacCheckItem{(m: MenuHandle; item: INTEGER; checked: BOOLEAN)};
BEGIN
    IF m <> NIL THEN
        SetBit(m^^.checks, item, checked);
END;

PROCEDURE MacEnableItem{(m: MenuHandle; item: INTEGER)};
BEGIN
    IF m <> NIL THEN
        SetBit(m^^.enableFlags, item, TRUE);
END;

PROCEDURE MacDisableItem{(m: MenuHandle; item: INTEGER)};
BEGIN
    IF m <> NIL THEN
        SetBit(m^^.enableFlags, item, FALSE);
END;

PROCEDURE MacHiliteMenu{(id: INTEGER)};                BEGIN END;
FUNCTION  MacMenuSelect{(pt: Point): LONGINT};         BEGIN MacMenuSelect := 0; END;
FUNCTION  MacMenuKey{(ch: CHAR): LONGINT};             BEGIN MacMenuKey := 0; END;
PROCEDURE MySetItemStyle{(menu: MenuHandle; item: INTEGER; txFace: INTEGER)};  BEGIN END;

{ The Lisa's fonts: MacPaint's Font menu, as the phrase file has it. A
  family of the Lisa's has a font for each size }
PROCEDURE FontName(n: INTEGER; VAR name: Str63);
BEGIN
    CASE n OF
        1: name := 'Modern';
        2: name := 'Classic';
        3: name := 'Modern Monospaced';
        4: name := 'Classic Monospaced';
        OTHERWISE
            name := '';
        END;
END;

PROCEDURE MyGetItem{(menu: MenuHandle; item: INTEGER; VAR itemString: Str255)};
BEGIN
    { of the Font menu, the only one MacPaint asks for }
    FontName(item, itemString);
END;


{ ---------------------------------------------------------- dialogs }

PROCEDURE InitDialogs{(restart: ProcPtr)};      BEGIN END;

FUNCTION  GetNewDialog{(id: INTEGER; storage: Ptr; behind: WindowPtr): DialogPtr};
VAR bounds: Rect;
    bits: BitMap;
    i: INTEGER;

    { an item, by its rectangle's top, left, bottom and right, as in
      MacPaint's resource file }
    PROCEDURE Item(t, l, b, r: INTEGER; name: Str255);
    BEGIN
        dlgCount := dlgCount + 1;
        SetRect(dlgRects[dlgCount], l, t, r, b);
        dlgNames[dlgCount] := name;
    END;

BEGIN
    dlgCount := 0;
    dlgQuit := 2;
    SetRect(bounds, 0, 0, 0, 0);
    CASE id OF
        2003:   { Edit Pattern }
            BEGIN
            SetRect(bounds, 116, 76, 292, 204);
            Item(94, 16, 112, 80, 'OK');
            Item(94, 96, 112, 160, 'Cancel');
            Item(16, 16, 80, 80, '');
            END;
        2004:   { Brush Shape }
            BEGIN
            SetRect(bounds, 120, 74, 408, 234);
            Item(16, 16, 144, 272, '');
            dlgQuit := 1;
            END;
        2005:   { Brush Mirrors: its second button turns them all off }
            BEGIN
            SetRect(bounds, 116, 80, 292, 256);
            Item(144, 16, 160, 80, 'OK');
            Item(144, 96, 160, 160, 'None');
            Item(16, 32, 128, 144, '');
            dlgQuit := 1;
            END;
        OTHERWISE
        END;
    dlgFrame := bounds;
    InsetRect(dlgFrame, -6, -6);

    { what it covers }
    bits.rowBytes := ((dlgFrame.right - dlgFrame.left + 15) DIV 16) * 2;
    bits.bounds := dlgFrame;
    dlgUnder := NIL;
    IF dlgCount > 0 THEN
        dlgUnder := MacNewHandle(LONGINT(bits.rowBytes) * (dlgFrame.bottom - dlgFrame.top));
    dlgAlive := dlgUnder <> NIL;

    OpenPort(@dlgRec.port);
    SetPortBits(macScreenBits);
    dlgRec.strucRgn := NewRgn;
    RectRgn(dlgRec.strucRgn, dlgFrame);
    IF dlgAlive THEN
        BEGIN
        bits.baseAddr := dlgUnder^;
        CopyBits(macScreenBits, bits, dlgFrame, dlgFrame, srcCopy, NIL);
        EraseRect(dlgFrame);
        FrameRect(dlgFrame);
        PenSize(2, 2);
        bounds := dlgFrame;
        InsetRect(bounds, 2, 2);
        FrameRect(bounds);
        PenNormal;
        InsetRect(bounds, 4, 4);
        END;
    PortSize(bounds.right - bounds.left, bounds.bottom - bounds.top);
    MovePortTo(bounds.left, bounds.top);
    { nothing is drawn if there was no memory for it }
    RectRgn(dlgRec.port.visRgn, dlgRec.port.portRect);
    ClipRect(dlgRec.port.portRect);
    IF dlgAlive THEN
        FOR i := 1 TO dlgCount DO
            IF LENGTH(dlgNames[i]) > 0 THEN
                DrawBtn(dlgRects[i], dlgNames[i]);
    GetNewDialog := @dlgRec.port;
END;

FUNCTION  CallFilter(dialog: DialogPtr; VAR event: EventRecord; VAR item: INTEGER;
                     filter: ProcPtr): BOOLEAN;                        EXTERNAL;

{ Waits for a press on an item, which MacPaint's own (not a button) then
  follows. What is not for MacPaint, such as a menu, leaves the dialog as
  it was, and so does a dialog for which there was no memory }
PROCEDURE ModalDialog{(filter: ProcPtr; VAR item: INTEGER)};
VAR event: EventRecord;
    savePort: GrafPtr;
    pt: Point;
    i: INTEGER;
    done: BOOLEAN;
BEGIN
    GetPort(savePort);
    SetPort(@dlgRec.port);
    item := dlgQuit;
    done := NOT (dlgAlive AND hostLive);
    IF NOT done THEN
        BEGIN
        MacInitCursor;
        MacShowAll;
        END;
    WHILE NOT done DO
        IF GetNextEvent(everyEvent, event) THEN
            IF lastKind = evOther THEN
                done := TRUE
            ELSE IF event.what = mouseDown THEN
                BEGIN
                IF filter <> NIL THEN
                    done := CallFilter(@dlgRec.port, event, item, filter);
                SetPort(@dlgRec.port);
                pt := event.where;
                GlobalToLocal(pt);
                FOR i := 1 TO dlgCount DO
                    IF NOT done THEN
                        IF PtInRect(pt, dlgRects[i]) THEN
                            BEGIN
                            pressPending := TRUE;
                            pressPt := event.where;
                            IF LENGTH(dlgNames[i]) > 0 THEN
                                done := TrackBtn(dlgRects[i])
                            ELSE
                                done := TRUE;
                            IF done THEN
                                item := i;
                            END;
                MacShowAll;
                END
            ELSE IF (event.what = keyDown) AND (LENGTH(dlgNames[1]) > 0) THEN
                { Return and Enter are OK }
                IF (event.message = 13) OR (event.message = 3) THEN
                    BEGIN
                    item := 1;
                    done := TRUE;
                    END;
    IF (dlgCount = 1) AND ((lastKind = evOther) OR NOT (dlgAlive AND hostLive)) THEN
        BEGIN
        { Brush Shape takes the brush where the mouse is: the one it has.
          4 rows of brushes, 32 pixels apart }
        pressPending := TRUE;
        SetPt(pressPt, 32 + brushNow DIV 4 * 32, 32 + brushNow MOD 4 * 32);
        LocalToGlobal(pressPt);
        END;
    SetPort(savePort);
END;

PROCEDURE DisposDialog{(d: DialogPtr)};
VAR bits: BitMap;
BEGIN
    IF nWindows > 0 THEN
        SetPort(@wPorts[1]^.port);
    IF dlgAlive THEN
        BEGIN
        bits.baseAddr := dlgUnder^;
        bits.rowBytes := ((dlgFrame.right - dlgFrame.left + 15) DIV 16) * 2;
        bits.bounds := dlgFrame;
        SetPort(@dlgRec.port);
        SetPortBits(macScreenBits);
        SetOrigin(0, 0);
        PortSize(msWidth, msHeight);
        RectRgn(dlgRec.port.visRgn, macScreenBits.bounds);
        ClipRect(macScreenBits.bounds);
        CopyBits(bits, dlgRec.port.portBits, dlgFrame, dlgFrame, srcCopy, NIL);
        SetPort(@wPorts[1]^.port);
        DisposHandle(dlgUnder);
        MacShowAll;
        END;
    dlgAlive := FALSE;
    dlgUnder := NIL;
    DisposeRgn(dlgRec.strucRgn);
    ClosePort(@dlgRec.port);
END;

{ MacPaint's alerts have one button, and it does not wait for an answer: the
  ToolKit shows them, once MacPaint is done }
FUNCTION  Alert{(id: INTEGER; filter: ProcPtr): INTEGER};
BEGIN
    IF alertWanted = 0 THEN
        alertWanted := id;
    Alert := 2;
END;


{ ---------------------------------------------------------- text, fonts }

PROCEDURE TEInit;                               BEGIN END;

{ Text in a box, in the current port's font: lines end at a return, or at the
  last space before the box's right edge. A word wider than the box is
  broken }
PROCEDURE TextBox{(text: Ptr; length: LONGINT; box: Rect; just: INTEGER)};
TYPE Chars = PACKED ARRAY [0..32000] OF CHAR;
VAR p: ^Chars;
    info: FontInfo;
    size, first, lim, next, gap: INTEGER;   { the line is first to lim - 1; gap is after its last space }
    wide, w, room, base, h: INTEGER;
    ch: CHAR;
    done: BOOLEAN;
BEGIN
    p := POINTER(ORD(text));
    size := length;
    GetFontInfo(info);
    room := box.right - box.left;
    base := box.top + info.ascent;
    first := 0;
    WHILE (first < size) AND (base - info.ascent < box.bottom) DO
        BEGIN
        lim := first;
        gap := first;
        wide := 0;
        done := FALSE;
        WHILE NOT done DO
            IF lim >= size THEN
                BEGIN
                next := lim;
                done := TRUE;
                END
            ELSE
                BEGIN
                ch := p^[lim];
                IF ORD(ch) = 13 THEN
                    BEGIN
                    next := lim + 1;
                    done := TRUE;
                    END
                ELSE
                    BEGIN
                    w := CharWidth(ch);
                    { spaces may go over the edge: they are not drawn }
                    IF (wide + w > room) AND (ch <> ' ') AND (lim > first) THEN
                        BEGIN
                        IF gap > first THEN
                            lim := gap;
                        next := lim;
                        done := TRUE;
                        END
                    ELSE
                        BEGIN
                        wide := wide + w;
                        lim := lim + 1;
                        IF ch = ' ' THEN
                            gap := lim;
                        END;
                    END;
                END;
        done := FALSE;
        WHILE (lim > first) AND NOT done DO
            IF p^[lim - 1] = ' ' THEN
                lim := lim - 1
            ELSE
                done := TRUE;
        IF lim > first THEN
            BEGIN
            h := box.left;
            IF just <> teFillLeft THEN
                BEGIN
                w := room - TextWidth(POINTER(ORD(text)), first, lim - first);
                IF just = teFillCenter THEN
                    w := w DIV 2;
                h := h + w;
                END;
            MoveTo(h, base);
            DrawText(POINTER(ORD(text)), first, lim - first);
            END;
        first := next;
        base := base + info.ascent + info.descent + info.leading;
        END;
END;

{ Whether the current port's font is MacPaint's own: the Macintosh kept
  the font in each port, and the Lisa's font manager has no font 249 }
FUNCTION  InPaintFont: BOOLEAN;
VAR i: INTEGER;
BEGIN
    InPaintFont := FALSE;
    FOR i := 1 TO nPaintPorts DO
        IF paintPorts[i] = thePort THEN
            InPaintFont := TRUE;
END;

{ The Lisa's font (the Font Manager's number) of a family and a size in
  points, or 0 if there is none. The 9 points are the Lisa's 15 pitch, of
  8 points }
FUNCTION  LisaFont(family, size: INTEGER): INTEGER;
VAR f: INTEGER;
BEGIN
    f := 0;
    CASE family OF
        1: BEGIN
           IF size = 12 THEN f := 4;
           IF size = 14 THEN f := 15;
           IF size = 18 THEN f := 5;
           IF size = 24 THEN f := 6;
           END;
        2: BEGIN
           IF size = 12 THEN f := 10;
           IF size = 14 THEN f := 16;
           IF size = 18 THEN f := 11;
           IF size = 24 THEN f := 12;
           END;
        3: BEGIN
           IF size = 9 THEN f := 7;
           IF size = 10 THEN f := 8;
           IF size = 12 THEN f := 9;
           END;
        4: BEGIN
           IF size = 10 THEN f := 13;
           IF size = 12 THEN f := 14;
           END;
        OTHERWISE
        END;
    LisaFont := f;
END;

{ The application font, 1, is the first of the menu }
PROCEDURE GetFontName{(fontNum: INTEGER; VAR name: Str255)};
VAR s: Str63;
BEGIN
    FontName(1, s);
    name := s;
END;

PROCEDURE GetFNum{(name: Str255; VAR fontNum: INTEGER)};
VAR i: INTEGER;
    s: Str63;
BEGIN
    fontNum := fontBase + 1;
    FOR i := 1 TO nFonts DO
        BEGIN
        FontName(i, s);
        IF s = name THEN
            fontNum := fontBase + i;
        END;
END;

FUNCTION  RealFont{(fontNum, size: INTEGER): BOOLEAN};
BEGIN
    RealFont := LisaFont(fontNum - fontBase, size) <> 0;
END;

{ The current port's font, of the family chosen: at 12 points, which all
  the families have, if there is none of the port's size }
PROCEDURE UseFamily;
VAR f: INTEGER;
BEGIN
    f := LisaFont(curFamily, thePort^.txSize);
    IF f = 0 THEN
        f := LisaFont(curFamily, 12);
    TextFont(f);
END;

PROCEDURE MacTextSize{(size: INTEGER)};
BEGIN
    TextSize(size);
    IF familyPort = thePort THEN
        UseFamily;
END;

PROCEDURE SetFontLock{(lock: BOOLEAN)};         BEGIN END;

PROCEDURE MacTextFont{(font: INTEGER)};
VAR i: INTEGER;
BEGIN
    { out of the list of ports in MacPaint's font, or into it }
    i := 1;
    WHILE i <= nPaintPorts DO
        IF paintPorts[i] = thePort THEN
            BEGIN
            paintPorts[i] := paintPorts[nPaintPorts];
            nPaintPorts := nPaintPorts - 1;
            END
        ELSE
            i := i + 1;
    IF familyPort = thePort THEN
        familyPort := NIL;
    IF (font > fontBase) AND (font <= fontBase + nFonts) THEN
        BEGIN
        curFamily := font - fontBase;
        familyPort := thePort;
        UseFamily;
        END
    ELSE IF font = paintFontNum THEN
        BEGIN
        IF nPaintPorts < 4 THEN
            BEGIN
            nPaintPorts := nPaintPorts + 1;
            paintPorts[nPaintPorts] := thePort;
            END;
        END
    ELSE
        TextFont(font);
END;

{ MacPaint's own font, 249, which has its tool palette, its cursors and
  its brushes, is not in its published source: its glyphs here are of our
  own design (src/font249.txt). Each is 16 by 16, drawn with its top left
  at the pen. Other fonts are the Lisa's }
PROCEDURE G(ch, r0, r1, r2, r3, r4, r5, r6, r7,
            r8, r9, r10, r11, r12, r13, r14, r15: INTEGER);
BEGIN
    IF nGlyphs < maxGlyphs THEN
        BEGIN
        nGlyphs := nGlyphs + 1;
        glyphOf[ch] := nGlyphs;
        glyphs[nGlyphs][0] := r0;    glyphs[nGlyphs][1] := r1;
        glyphs[nGlyphs][2] := r2;    glyphs[nGlyphs][3] := r3;
        glyphs[nGlyphs][4] := r4;    glyphs[nGlyphs][5] := r5;
        glyphs[nGlyphs][6] := r6;    glyphs[nGlyphs][7] := r7;
        glyphs[nGlyphs][8] := r8;    glyphs[nGlyphs][9] := r9;
        glyphs[nGlyphs][10] := r10;  glyphs[nGlyphs][11] := r11;
        glyphs[nGlyphs][12] := r12;  glyphs[nGlyphs][13] := r13;
        glyphs[nGlyphs][14] := r14;  glyphs[nGlyphs][15] := r15;
        END;
END;

{$I PAINT/FONT249.TEXT }

PROCEDURE MacDrawChar{(ch: CHAR)};
VAR pen: Point;
    bits: BitMap;
    dst: Rect;
    k: INTEGER;
BEGIN
    IF InPaintFont THEN
        BEGIN
        GetPen(pen);
        k := glyphOf[ORD(ch)];
        IF k > 0 THEN
            BEGIN
            bits.baseAddr := @glyphs[k];
            bits.rowBytes := 2;
            SetRect(bits.bounds, 0, 0, 16, 16);
            SetRect(dst, pen.h, pen.v, pen.h + 16, pen.v + 16);
            CopyBits(bits, thePort^.portBits, bits.bounds, dst, thePort^.txMode, NIL);
            END;
        MoveTo(pen.h + 16, pen.v);
        END
    ELSE
        DrawChar(ch);
END;

FUNCTION  MacCharWidth{(ch: CHAR): INTEGER};
BEGIN
    IF InPaintFont THEN
        MacCharWidth := 16
    ELSE
        MacCharWidth := CharWidth(ch);
END;

{ The fonts: font 249's glyphs, and no port in it yet }
PROCEDURE InitFonts;
VAR i: INTEGER;
BEGIN
    nPaintPorts := 0;
    curFamily := 1;
    familyPort := NIL;
    nGlyphs := 0;
    FOR i := 0 TO 255 DO
        glyphOf[i] := 0;
    MakeGlyphs;
END;


{ ---------------------------------------------------------- resources }

{ The patterns of the pattern palette: MacPaint uses the system's list of
  38, which is not in its source. These are a set of our own: grays, lines,
  checks, bricks and dots }
PROCEDURE MakePatterns;
VAR i, j, b: INTEGER;
    p: ARRAY [0..7] OF INTEGER;

    PROCEDURE Pat(n, b0, b1, b2, b3, b4, b5, b6, b7: INTEGER);
    BEGIN
        patList[2 + n * 8 + 0] := b0;
        patList[2 + n * 8 + 1] := b1;
        patList[2 + n * 8 + 2] := b2;
        patList[2 + n * 8 + 3] := b3;
        patList[2 + n * 8 + 4] := b4;
        patList[2 + n * 8 + 5] := b5;
        patList[2 + n * 8 + 6] := b6;
        patList[2 + n * 8 + 7] := b7;
    END;

BEGIN
    patList[0] := 0;
    patList[1] := 38;
    Pat( 0, $FF, $FF, $FF, $FF, $FF, $FF, $FF, $FF);
    Pat( 1, $00, $00, $00, $00, $00, $00, $00, $00);
    Pat( 2, $77, $DD, $77, $DD, $77, $DD, $77, $DD);
    Pat( 3, $AA, $55, $AA, $55, $AA, $55, $AA, $55);
    Pat( 4, $88, $22, $88, $22, $88, $22, $88, $22);
    Pat( 5, $80, $00, $08, $00, $80, $00, $08, $00);
    Pat( 6, $FF, $00, $FF, $00, $FF, $00, $FF, $00);
    Pat( 7, $AA, $AA, $AA, $AA, $AA, $AA, $AA, $AA);
    Pat( 8, $FF, $00, $00, $00, $FF, $00, $00, $00);
    Pat( 9, $88, $88, $88, $88, $88, $88, $88, $88);
    Pat(10, $81, $42, $24, $18, $81, $42, $24, $18);
    Pat(11, $18, $24, $42, $81, $18, $24, $42, $81);
    Pat(12, $11, $22, $44, $88, $11, $22, $44, $88);
    Pat(13, $88, $44, $22, $11, $88, $44, $22, $11);
    Pat(14, $FF, $80, $80, $80, $FF, $08, $08, $08);
    Pat(15, $FF, $88, $88, $88, $FF, $88, $88, $88);
    Pat(16, $F0, $F0, $F0, $F0, $0F, $0F, $0F, $0F);
    Pat(17, $CC, $CC, $33, $33, $CC, $CC, $33, $33);
    Pat(18, $00, $66, $66, $00, $00, $66, $66, $00);
    Pat(19, $18, $3C, $7E, $FF, $7E, $3C, $18, $00);
    Pat(20, $00, $18, $24, $42, $42, $24, $18, $00);
    Pat(21, $3C, $42, $81, $81, $81, $81, $42, $3C);
    Pat(22, $01, $02, $04, $08, $10, $20, $40, $80);
    Pat(23, $80, $40, $20, $10, $08, $04, $02, $01);
    Pat(24, $FF, $FF, $00, $00, $FF, $FF, $00, $00);
    Pat(25, $C0, $C0, $00, $00, $0C, $0C, $00, $00);
    Pat(26, $E7, $E7, $00, $E7, $E7, $00, $E7, $E7);
    Pat(27, $10, $38, $7C, $38, $10, $00, $00, $00);
    Pat(28, $FE, $FE, $FE, $00, $EF, $EF, $EF, $00);
    Pat(29, $82, $44, $28, $10, $28, $44, $82, $01);
    Pat(30, $F8, $74, $22, $47, $8F, $17, $22, $71);
    Pat(31, $AA, $00, $AA, $00, $AA, $00, $AA, $00);
    Pat(32, $55, $FF, $55, $FF, $55, $FF, $55, $FF);
    Pat(33, $DD, $FF, $77, $FF, $DD, $FF, $77, $FF);
    Pat(34, $BB, $EE, $BB, $EE, $BB, $EE, $BB, $EE);
    Pat(35, $40, $A0, $00, $00, $04, $0A, $00, $00);
    Pat(36, $0F, $1E, $3C, $78, $F0, $E1, $C3, $87);
    Pat(37, $FC, $84, $84, $84, $FC, $00, $00, $00);
END;

FUNCTION  GetResource{(theType: ResType; id: INTEGER): Handle};
BEGIN
    GetResource := NIL;
    IF theType = 'PAT#' THEN
        BEGIN
        MakePatterns;
        patHandle := @patList;
        GetResource := @patHandle;
        END;
END;

{ MacPaint's strings, from its resource file }
FUNCTION  GetString{(id: INTEGER): StringHandle};
BEGIN
    CASE id OF
        2201: strHolder := 'LisaPaint';
        2202: strHolder := '<>';
        2204: strHolder := 'untitled';
        OTHERWISE
            strHolder := '';
        END;
    strPtr := @strHolder;
    GetString := @strPtr;
END;

{ The system's cursors, which MacPaint asks for: an I-beam (1), a cross
  (2), a plus (3) and a watch (4). Of our own design, made the first time
  each is asked for }
FUNCTION  MacGetCursor{(id: INTEGER): Handle};
CONST iBeam = 1; cross = 2; plus = 3; watch = 4;
VAR h: Handle;
    c: ^Cursor;
    i: INTEGER;

    PROCEDURE Row(r: INTEGER; bits: INTEGER);
    BEGIN
        c^.data[r] := bits;
    END;

BEGIN
    IF (id < iBeam) OR (id > watch) THEN
        MacGetCursor := NIL
    ELSE
        BEGIN
        IF cursors[id] = NIL THEN
            BEGIN
            h := MacNewHandle(SIZEOF(Cursor));
            cursors[id] := h;
            c := POINTER(ORD(h^));
            FOR i := 0 TO 15 DO
                c^.data[i] := 0;
            CASE id OF
                iBeam:
                    BEGIN
                    Row(0, $0C60);  Row(1, $0280);
                    FOR i := 2 TO 13 DO Row(i, $0100);
                    Row(14, $0280); Row(15, $0C60);
                    SetPt(c^.hotSpot, 7, 8);
                    END;
                cross:
                    BEGIN
                    FOR i := 0 TO 15 DO Row(i, $0100);
                    Row(7, $FFFE);
                    SetPt(c^.hotSpot, 7, 7);
                    END;
                plus:
                    BEGIN
                    FOR i := 2 TO 12 DO Row(i, $0380);
                    Row(6, $3FF8); Row(7, $3FF8); Row(8, $3FF8);
                    SetPt(c^.hotSpot, 7, 7);
                    END;
                watch:
                    BEGIN
                    Row(0, $3FF8);  Row(1, $3FF8);  Row(2, $1010);
                    Row(3, $1290);  Row(4, $0920);  Row(5, $0540);
                    Row(6, $0280);  Row(7, $0100);  Row(8, $0280);
                    Row(9, $0440);  Row(10, $0920); Row(11, $1290);
                    Row(12, $17D0); Row(13, $3FF8); Row(14, $3FF8);
                    SetPt(c^.hotSpot, 7, 7);
                    END;
                END;
            c^.mask := c^.data;
            END;
        MacGetCursor := cursors[id];
        END;
END;

FUNCTION  GetPicture{(id: INTEGER): PicHandle};
BEGIN
    GetPicture := NIL;
END;

{ MacPaint declares it and does not call it: SetToolCursor makes the cursor
  of a tool from font 249 }
PROCEDURE MapCursor{(tool, lineSize, brush: INTEGER; dstPtr: QDPtr)};
BEGIN
END;

PROCEDURE MacMoov{(dh, dv: INTEGER)};
BEGIN
    Move(dh, dv);
END;


{ ---------------------------------------------------------- the scrap }

{ The scrap is a file in memory, which MacPaint writes and reads itself:
  a type, a length and the data. It is not the Lisa's Clipboard, which UPaint
  copies from and to, and goes when the document is put away }

FUNCTION  ZeroScrap{: LONGINT};
VAR result: INTEGER;
BEGIN
    scrapName := 'LisaPaint scrap';
    scrap.scrapSize := 0;
    scrapText := FALSE;
    result := DeleteFile(0, 0, scrapName);
    ZeroScrap := MacCreateFile(0, 0, scrapName);
END;

FUNCTION  UnloadScrap{: LONGINT};   BEGIN UnloadScrap := 0; END;

FUNCTION  InfoScrap{: pScrapStuff};
BEGIN
    scrapName := 'LisaPaint scrap';
    scrap.scrapName := @scrapName;
    InfoScrap := @scrap;
END;

{ A scrap file is 'PICT' or 'TEXT', the size and the picture or text }
PROCEDURE ScrapPut{(isText: BOOLEAN; addr, size: LONGINT)};
VAR ref, result: INTEGER;
    at: LONGINT;
    kind: ResType;
BEGIN
    IF ZeroScrap = 0 THEN
        IF OpenFile(0, 0, scrapName, NIL, ref) = 0 THEN
            BEGIN
            at := 0;
            kind := 'PICT';
            IF isText THEN
                kind := 'TEXT';
            scrapText := isText;
            result := WriteData(ref, at, 4, @kind);
            IF result = 0 THEN
                result := WriteData(ref, at, 4, @size);
            IF result = 0 THEN
                result := WriteData(ref, at, size, POINTER(addr));
            IF result = 0 THEN
                scrap.scrapSize := at;
            result := CloseFile(ref);
            END;
END;

FUNCTION  MacGetScrap{(h: Handle; theType: ResType; VAR offset: LONGINT): LONGINT};
VAR size, at, master: LONGINT;
    ref, result: INTEGER;
    room: Handle;
    old: QDPtr;
BEGIN
    IF (scrap.scrapSize <= 8) OR ((theType = 'TEXT') <> scrapText) THEN
        MacGetScrap := -102         { noTypeErr }
    ELSE
        BEGIN
        size := scrap.scrapSize - 8;
        offset := 8;
        MacGetScrap := size;
        IF h <> NIL THEN
            BEGIN
            { h gets a block as big as the data, and its own is freed }
            room := MacNewHandle(size);
            IF room = NIL THEN
                MacGetScrap := -108
            ELSE
                BEGIN
                old := h^;
                h^ := room^;
                room^ := old;
                master := LongAt(ORD(h^) - 4);
                SetLongAt(ORD(h^) - 4, LongAt(ORD(old) - 4));
                SetLongAt(ORD(old) - 4, master);
                DisposHandle(room);
                result := OpenFile(0, 0, scrapName, NIL, ref);
                IF result = 0 THEN
                    BEGIN
                    at := 8;
                    result := ReadData(ref, at, size, h^);
                    IF result <> 0 THEN
                        MacGetScrap := result;
                    result := CloseFile(ref);
                    END
                ELSE
                    MacGetScrap := result;
                END;
            END;
        END;
END;

FUNCTION  MacPutScrap{(length: LONGINT; theType: ResType; source: Ptr): LONGINT};
BEGIN
    MacPutScrap := 0;
END;


{ ---------------------------------------------------------- printing }

PROCEDURE PrDrvrOpen;               BEGIN END;
PROCEDURE PrDrvrClose;              BEGIN END;
FUNCTION  PrDrvrVers{: INTEGER};    BEGIN PrDrvrVers := 2; END;
PROCEDURE PrNoPurge;                BEGIN END;
PROCEDURE PrPurge;                  BEGIN END;

{ The printer driver's calls. MacPaint's PrintDoc sends the page from the top
  in strips, of 576 dots at 72 to the inch or, made twice as fine and
  smoothed, of 1152 at 144: each goes below the one before, to the port of
  the Lisa's printer, at its size. It is copied through the process's own
  memory, as to a window, and 576 dots at a time: the Lisa's print server
  hangs on a bitmap of 1152 }
PROCEDURE PrCtlCall{(iWhichCtl: INTEGER; lParam1, lParam2, lParam3: LONGINT)};
CONST
    prBits = 4;             { iPrBitsCtl }
VAR src:    ^BitMap;
    area:   ^Rect;
    strip:  BitMap;
    dst:    Rect;
    save:   GrafPtr;
    from, into: BytePtr;
    rows, scale, part, i: INTEGER;
    pageH, pageV: LONGINT;
BEGIN
    IF printPort <> NIL THEN
        IF iWhichCtl <> prBits THEN
            printRow := 0
        ELSE
            BEGIN
            src := POINTER(lParam1);
            area := POINTER(lParam2);
            rows := area^.bottom - area^.top;
            strip.baseAddr := @bandBuf;
            strip.rowBytes := 72;
            SetRect(strip.bounds, 0, 0, 576, rows);
            scale := 1152 DIV (area^.right - area^.left);
            pageH := printPage.right - printPage.left;
            pageV := printPage.bottom - printPage.top;
            dst.top := printPage.top + printRow * pageV DIV 1440;
            printRow := printRow + rows * scale;
            dst.bottom := printPage.top + printRow * pageV DIV 1440;
            GetPort(save);
            SetPort(printPort);
            { scale is 1 for the two halves of a fine strip, 2 for a whole one }
            FOR part := 0 TO 2 - scale DO
                BEGIN
                FOR i := 0 TO rows - 1 DO
                    BEGIN
                    from := POINTER(ORD(src^.baseAddr) + ORD4(i) * src^.rowBytes + part * 72);
                    into := POINTER(ORD(@bandBuf) + ORD4(i) * 72);
                    MoveLeft(from^, into^, 72);
                    END;
                dst.left := printPage.left + part * pageH DIV 2;
                dst.right := printPage.left + (part + scale) * pageH DIV 2;
                CopyBits(strip, printPort^.portBits, strip.bounds, dst, srcCopy, NIL);
                END;
            SetPort(save);
            END;
END;


{ ---------------------------------------------------------- Standard File }

PROCEDURE SFGetFile{(where: Point; prompt: Str255; fileFilter: ProcPtr; numTypes: INTEGER;
                    typeList: Ptr; dlgHook: ProcPtr; reply: Ptr)};
VAR r: ^SFReply;
BEGIN
    r := POINTER(ORD(reply));
    r^.good := FALSE;
END;

PROCEDURE SFPutFile{(where: Point; prompt: Str255; origName: Str255; dlgHook: ProcPtr;
                    reply: Ptr)};
VAR r: ^SFReply;
BEGIN
    r := POINTER(ORD(reply));
    r^.good := FALSE;
END;


{ ---------------------------------------------------------- segments }

PROCEDURE UnloadSeg{(p: Ptr)};      BEGIN END;
PROCEDURE ExitToShell;              BEGIN END;
PROCEDURE EjectReset;               BEGIN END;


{ ---------------------------------------------------------- files }

{ Files in memory: a name and a handle of the heap. MacPaint's scratch
  files, Paint1 and Paint2, are the page as it is being painted }

FUNCTION FindFile(name: Str255): INTEGER;
VAR i: INTEGER;
BEGIN
    FindFile := 0;
    FOR i := 1 TO maxFiles DO
        IF files[i].data <> NIL THEN
            IF files[i].name = name THEN
                FindFile := i;
END;

PROCEDURE FlushVol{(driveNum: INTEGER)};    BEGIN END;

FUNCTION  FinderDoc{(VAR drive, version: INTEGER; strPtr: QDPtr): INTEGER};
VAR s: StringPtr;
BEGIN
    drive := 0;
    version := 0;
    s := POINTER(ORD(strPtr));
    s^ := '';
    FinderDoc := 0;
END;

PROCEDURE SetDocType{(drive, version: INTEGER; docName: Str255)};  BEGIN END;
FUNCTION  CheckPntg{(drive, version: INTEGER; docName: Str255): BOOLEAN};  BEGIN CheckPntg := TRUE; END;

PROCEDURE FileInfo{(drive, version: INTEGER; fName: Str255; VAR fileDate, fileSize: LONGINT)};
VAR i: INTEGER;
BEGIN
    fileDate := 0;
    fileSize := 0;
    i := FindFile(fName);
    IF i > 0 THEN
        fileSize := files[i].size;
END;

FUNCTION  DiskSpace{(drive: INTEGER): LONGINT};
BEGIN
    DiskSpace := 1000000;
END;

FUNCTION  CountFiles{(drive: INTEGER; VAR str: Str255): INTEGER};  BEGIN CountFiles := 0; END;
FUNCTION  NextFile{(drive: INTEGER; index: INTEGER; fileType: ResType;
                   VAR str: Str255; VAR version: INTEGER): BOOLEAN};
BEGIN
    NextFile := FALSE;
END;

FUNCTION  MacCreateFile{(drive, version: INTEGER; fileName: Str255): INTEGER};
VAR i, free: INTEGER;
BEGIN
    IF FindFile(fileName) > 0 THEN
        MacCreateFile := dupFNErr
    ELSE
        BEGIN
        free := 0;
        FOR i := maxFiles DOWNTO 1 DO
            IF files[i].data = NIL THEN
                free := i;
        IF free = 0 THEN
            MacCreateFile := tooManyErr
        ELSE
            WITH files[free] DO
                BEGIN
                name := fileName;
                room := 1024;
                data := MacNewHandle(room);
                size := 0;
                isOpen := FALSE;
                IF data = NIL THEN
                    MacCreateFile := -108
                ELSE
                    MacCreateFile := 0;
                END;
        END;
END;

FUNCTION  DeleteFile{(drive, version: INTEGER; fileName: Str255): INTEGER};
VAR i: INTEGER;
BEGIN
    i := FindFile(fileName);
    IF i = 0 THEN
        DeleteFile := fnfErr
    ELSE
        BEGIN
        DisposHandle(files[i].data);
        files[i].data := NIL;
        DeleteFile := 0;
        END;
END;

FUNCTION  OpenFile{(drive, version: INTEGER; fileName: Str255;
                   ownBuf: QDPtr; VAR refNum: INTEGER): INTEGER};
VAR i: INTEGER;
BEGIN
    i := FindFile(fileName);
    refNum := i;
    IF i = 0 THEN
        OpenFile := fnfErr
    ELSE
        BEGIN
        files[i].isOpen := TRUE;
        OpenFile := 0;
        END;
END;

FUNCTION  CloseFile{(refNum: INTEGER): INTEGER};
BEGIN
    IF (refNum >= 1) AND (refNum <= maxFiles) THEN
        files[refNum].isOpen := FALSE;
    CloseFile := 0;
END;

{ Makes the block of h big enough for bytes, if what follows it is free }
FUNCTION RoomAfter(h: Handle; bytes: LONGINT): BOOLEAN;
VAR b, next, need, total: LONGINT;
BEGIN
    RoomAfter := FALSE;
    b := ORD(h^) - 8;
    next := b + LongAt(b);
    need := (bytes + 8 + 3) DIV 4 * 4;
    IF next < heapLim THEN
        IF LongAt(next + 4) = 0 THEN
            BEGIN
            total := LongAt(b) + LongAt(next);
            IF total >= need THEN
                BEGIN
                IF total - need >= 16 THEN
                    BEGIN
                    SetLongAt(b + need, total - need);
                    SetLongAt(b + need + 4, 0);
                    total := need;
                    END;
                SetLongAt(b, total);
                RoomAfter := TRUE;
                END;
            END;
END;

{ Makes room for need bytes in the file refNum: where it is if it can, as a
  copy needs memory for both }
FUNCTION Grow(refNum: INTEGER; need: LONGINT): BOOLEAN;
VAR h: Handle;
    newRoom: LONGINT;
BEGIN
    Grow := TRUE;
    { not need in a WITH files[refNum]: there size is the file's }
    IF need > files[refNum].room THEN
        BEGIN
        newRoom := (need + 4095) DIV 4096 * 4096;
        IF RoomAfter(files[refNum].data, newRoom) THEN
            BEGIN
            files[refNum].room := newRoom;
            EXIT(Grow);
            END;
        h := MacNewHandle(newRoom);
        IF h = NIL THEN
            Grow := FALSE
        ELSE
            WITH files[refNum] DO
                BEGIN
                IF size > 0 THEN
                    MoveLeft(data^^, h^^, size);
                DisposHandle(data);
                data := h;
                room := newRoom;
                END;
        END;
END;

FUNCTION  SetEOF{(refNum: INTEGER; byteCount: LONGINT): INTEGER};
BEGIN
    { an empty file gives its memory back }
    IF (byteCount = 0) AND (refNum >= 1) AND (refNum <= maxFiles) THEN
        WITH files[refNum] DO
            IF room > 1024 THEN
                BEGIN
                DisposHandle(data);
                room := 1024;
                data := MacNewHandle(room);
                END;
    IF (refNum < 1) OR (refNum > maxFiles) THEN
        SetEOF := -51
    ELSE IF NOT Grow(refNum, byteCount) THEN
        SetEOF := -34
    ELSE
        BEGIN
        files[refNum].size := byteCount;
        SetEOF := 0;
        END;
END;

FUNCTION  ReadData{(refNum: INTEGER; VAR startByte: LONGINT; byteCount: LONGINT;
                   bufPtr: QDPtr): INTEGER};
VAR n: LONGINT;
    src: BytePtr;
BEGIN
    IF (refNum < 1) OR (refNum > maxFiles) THEN
        ReadData := -51
    ELSE WITH files[refNum] DO
        BEGIN
        n := byteCount;
        IF startByte + n > size THEN
            n := size - startByte;
        IF n < 0 THEN
            n := 0;
        IF n > 0 THEN
            BEGIN
            src := POINTER(ORD(data^) + startByte);
            MoveLeft(src^, bufPtr^, n);
            END;
        startByte := startByte + n;
        IF n < byteCount THEN
            ReadData := eofErr
        ELSE
            ReadData := 0;
        END;
END;

FUNCTION  WriteData{(refNum: INTEGER; VAR startByte: LONGINT; byteCount: LONGINT;
                    bufPtr: QDPtr): INTEGER};
VAR dst: BytePtr;
BEGIN
    IF (refNum < 1) OR (refNum > maxFiles) THEN
        WriteData := -51
    ELSE IF NOT Grow(refNum, startByte + byteCount) THEN
        WriteData := -34        { dskFulErr }
    ELSE WITH files[refNum] DO
        BEGIN
        dst := POINTER(ORD(data^) + startByte);
        MoveLeft(bufPtr^, dst^, byteCount);
        startByte := startByte + byteCount;
        IF startByte > size THEN
            size := startByte;
        WriteData := 0;
        END;
END;


{ ---------------------------------------------------------- PackBits }

{ PackBits as the Macintosh's ROM has it, written here: runs of a byte as a
  count from -1 to -127 and the byte, other bytes as a count from 0 to 127
  (one less than how many) and the bytes }
PROCEDURE MacPackBits{(VAR srcPtr, dstPtr: QDPtr; srcBytes: INTEGER)};
VAR src, dst: LONGINT;
    lim, run, i: LONGINT;
    lit: LONGINT;           { where the count of the literal bytes is }
    litCount: INTEGER;
    b: QDByte;

    FUNCTION ByteAt(a: LONGINT): INTEGER;
    VAR p: BytePtr;
    BEGIN
        p := POINTER(a);
        ByteAt := p^;
    END;

    PROCEDURE Put(a: LONGINT; v: INTEGER);
    VAR p: BytePtr;
    BEGIN
        p := POINTER(a);
        IF v > 127 THEN
            v := v - 256;
        p^ := v;
    END;

BEGIN
    src := ORD(srcPtr);
    dst := ORD(dstPtr);
    lim := src + srcBytes;
    litCount := 0;
    WHILE src < lim DO
        BEGIN
        run := 1;
        WHILE (src + run < lim) AND (run < 128) AND (ByteAt(src + run) = ByteAt(src)) DO
            run := run + 1;
        IF run >= 3 THEN
            BEGIN
            litCount := 0;
            Put(dst, 257 - run);
            Put(dst + 1, ByteAt(src));
            dst := dst + 2;
            src := src + run;
            END
        ELSE
            BEGIN
            IF litCount = 0 THEN
                BEGIN
                lit := dst;
                dst := dst + 1;
                END;
            Put(dst, ByteAt(src));
            dst := dst + 1;
            src := src + 1;
            litCount := litCount + 1;
            Put(lit, litCount - 1);
            IF litCount = 128 THEN
                litCount := 0;
            END;
        END;
    srcPtr := POINTER(src);
    dstPtr := POINTER(dst);
END;

PROCEDURE MacUnpackBits{(VAR srcPtr, dstPtr: QDPtr; dstBytes: INTEGER)};
VAR src, dst, lim: LONGINT;
    n, i, v: INTEGER;
    p: BytePtr;

    FUNCTION ByteAt(a: LONGINT): INTEGER;
    VAR q: BytePtr;
    BEGIN
        q := POINTER(a);
        ByteAt := q^;
    END;

BEGIN
    src := ORD(srcPtr);
    dst := ORD(dstPtr);
    lim := dst + dstBytes;
    WHILE dst < lim DO
        BEGIN
        n := ByteAt(src);
        src := src + 1;
        IF n >= 0 THEN
            BEGIN
            FOR i := 0 TO n DO
                BEGIN
                p := POINTER(dst);
                p^ := ByteAt(src);
                src := src + 1;
                dst := dst + 1;
                END;
            END
        ELSE IF n <> -128 THEN
            BEGIN
            v := ByteAt(src);
            src := src + 1;
            FOR i := 0 TO -n DO
                BEGIN
                p := POINTER(dst);
                p^ := v;
                dst := dst + 1;
                END;
            END;
        END;
    srcPtr := POINTER(src);
    dstPtr := POINTER(dst);
END;

END.
