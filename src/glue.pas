{ PAINT/GLUE.TEXT: UMacPaint's routines for the ToolKit application, in
  place of MacPaint's main program, which was its event loop. Each makes
  the event MacPaint's loop would have got and gives it to
  ProcessTheEvent, or calls what the loop called }

{$S MacTB }

{ The events the Macintosh's Window Manager made: an activate, and an
  update for each window, desk first }
PROCEDURE GlueEvent(what: INTEGER; w: WindowPtr; modifiers: INTEGER);
BEGIN
    theEvent.what := what;
    theEvent.message := ORD(w);
    theEvent.when := TickCount;
    theEvent.where.h := 0;
    theEvent.where.v := 0;
    theEvent.modifiers := modifiers;
    ProcessTheEvent;
END;

PROCEDURE GlueUpdate;
BEGIN
    GlueEvent(updateEvt, @deskWind, 0);
    GlueEvent(updateEvt, @myWind, 0);
END;

VAR clipBits: BitMap;           { what Cut or Copy takes, }
    clipHandle: Handle;         { its bits, or NIL }
    clipLasso: BOOLEAN;

VAR docFile: Str255;         { the document, as a file of UMacTB's }

FUNCTION  MPInit{(title: Str255): BOOLEAN};
VAR ready: BOOLEAN;
BEGIN
    ready := MacInit;
    MPInit := ready;
    IF NOT ready THEN
        alertWanted := memFull;
    heapJam := FALSE;
    { the document's file is named as the document, as MacPaint's window
      will be }
    IF LENGTH(title) = 0 THEN
        title := 'LisaPaint';
    IF LENGTH(title) > 63 THEN
        title := COPY(title, 1, 63);
    docFile := title;
END;

{ The document's file, open, or 0 }
FUNCTION  DocRef: INTEGER;
VAR ref, result: INTEGER;
BEGIN
    result := MacCreateFile(0, 0, docFile);
    result := OpenFile(0, 0, docFile, NIL, ref);
    IF result <> 0 THEN
        ref := 0;
    DocRef := ref;
END;

PROCEDURE MPPut{(offset, count, addr: LONGINT)};
VAR ref, result: INTEGER;
BEGIN
    ref := DocRef;
    IF ref <> 0 THEN
        BEGIN
        IF WriteData(ref, offset, count, POINTER(addr)) <> 0 THEN
            alertWanted := memFull;
        result := CloseFile(ref);
        END
    ELSE
        alertWanted := memFull;
END;

FUNCTION  MPStart{(hasDoc: BOOLEAN): BOOLEAN};
BEGIN
    MPStart := FALSE;
    { not all of the document is here: a part of it must not be saved }
    IF alertWanted <> 0 THEN
        EXIT(MPStart);
    clipHandle := NIL;
    InitFonts;
    InitWindows;
    InitOnce;
    IF quitFlag THEN
        EXIT(MPStart);
    NewDocInit;
    IF hasDoc THEN
        BEGIN
        docName := docFile;
        docDrive := 0;
        docVersion := 0;
        END;
    OpenFirstDoc;
    IF quitFlag OR (alertWanted <> 0) THEN
        EXIT(MPStart);
    { MacPaint has it in its work file now; the document has it too }
    MPRelease;
    { a blank page is saved there too, without asking where }
    docName := docFile;
    SetWTitle(@myWind, docName);
    GlueEvent(activateEvt, @myWind, 1);
    GlueUpdate;
    MPStart := TRUE;
END;

PROCEDURE MPRelease;
VAR result: INTEGER;
BEGIN
    result := DeleteFile(0, 0, docFile);
END;

{ As ProcessTheEvent does before an event: no caret on the screen, and
  no moving edges of a selection in the page }
PROCEDURE Settle;
BEGIN
    SetPort(@myWind);
    IF caretState THEN
        InvertCaret;
    KillEdges;
END;

PROCEDURE Track; FORWARD;

FUNCTION  MPAlert{: INTEGER};
BEGIN
    { MacPaint only notes that a selection's mask had no memory }
    IF heapJam AND (alertWanted = 0) THEN
        alertWanted := memFull;
    heapJam := FALSE;
    MPAlert := alertWanted;
    alertWanted := 0;
END;

FUNCTION  MPSave{: LONGINT};
VAR fileDate, fileSize: LONGINT;
    result: INTEGER;
BEGIN
    MPSave := -1;
    { as MacPaint's File menu does: the last thing painted is only in the
      undo buffer until then }
    Settle;
    KillStuff;
    AcceptEdits;
    { the page is in workFrom: workTo has what it was before, or nothing,
      and its memory is for the document }
    result := SetEOF(workTo, 0);
    IF SaveDoc(FALSE) THEN
        BEGIN
        FileInfo(0, 0, docFile, fileDate, fileSize);
        MPSave := fileSize;
        END;
END;

PROCEDURE MPGet{(offset, count, addr: LONGINT)};
VAR ref, result: INTEGER;
BEGIN
    result := OpenFile(0, 0, docFile, NIL, ref);
    IF result = 0 THEN
        BEGIN
        result := ReadData(ref, offset, count, POINTER(addr));
        result := CloseFile(ref);
        END;
END;

FUNCTION  MPDirty{: BOOLEAN};
BEGIN
    MPDirty := docDirty OR workDirty;
END;

PROCEDURE MPBand{(top: INTEGER; VAR band: BitMap)};
BEGIN
    MacBand(top, band);
END;

PROCEDURE MPHost{(port: GrafPtr; h, v: INTEGER)};
BEGIN
    hostPort := port;
    hostOffset.h := h;
    hostOffset.v := v;
    hostLive := port <> NIL;
END;

{ again: the press is the second of a double click, or a later one. MacPaint
  counts them from the release before, which it is not told of }
PROCEDURE MPMouseDown{(h, v: INTEGER; modifiers: INTEGER; again: BOOLEAN)};
BEGIN
    brushNow := theBrush;
    theEvent.what := mouseDown;
    theEvent.message := 0;
    theEvent.when := TickCount;
    theEvent.where.h := h;
    theEvent.where.v := v;
    theEvent.modifiers := modifiers;
    IF again THEN
        BEGIN
        clickTime := theEvent.when;
        clickLoc := theEvent.where;
        END;
    { whether the press is in the selection, which it drags then }
    MacDownStart(h, v);
    Track;
    MacDownStart(h, v);
    ProcessTheEvent;
    MacDownEnd;
END;

PROCEDURE MPKey{(ch: CHAR; modifiers: INTEGER)};
BEGIN
    theEvent.what := keyDown;
    theEvent.message := ORD(ch);
    theEvent.when := TickCount;
    theEvent.where.h := 0;
    theEvent.where.v := 0;
    theEvent.modifiers := modifiers;
    ProcessTheEvent;
END;

PROCEDURE MPReady;
BEGIN
    CheckMenus;
END;

PROCEDURE MPItemState{(menu, item: INTEGER; VAR enabled, checked: BOOLEAN)};
BEGIN
    enabled := FALSE;
    checked := FALSE;
    IF (menu >= firstMenu) AND (menu <= lastMenu) THEN
        BEGIN
        enabled := BitTst(@myMenus[menu]^^.enableFlags, 31 - item);
        checked := BitTst(@myMenus[menu]^^.checks, 31 - item);
        { their pictures are not in MacPaint's source }
        IF (menu = aidsMenu) AND (item >= introItem) THEN
            enabled := FALSE;
        { the Macintosh stretched a font to the sizes it lacked; the Lisa
          does not }
        IF menu = sizeMenu THEN
            enabled := enabled AND RealFont(theFontID, fontSizes[item]);
        END;
END;

{ The size of the font that is nearest to the one chosen }
PROCEDURE FitSize;
VAR i, best: INTEGER;
BEGIN
    best := 0;
    FOR i := firstSize TO lastSize DO
        IF RealFont(theFontID, fontSizes[i]) THEN
            IF best = 0 THEN
                best := i
            ELSE IF ABS(fontSizes[i] - fontSizes[theFontSize])
                    < ABS(fontSizes[best] - fontSizes[theFontSize]) THEN
                best := i;
    IF (best <> 0) AND (best <> theFontSize) THEN
        MenuCommand(sizeMenu, best);
END;

PROCEDURE MPClipDrop{};
BEGIN
    IF clipHandle <> NIL THEN
        DisposHandle(clipHandle);
    clipHandle := NIL;
END;

{ The selection, as CutOrCopy finds it: with the lasso, only what is in
  the mask }
PROCEDURE GrabClip;
VAR r: Rect;
BEGIN
    MPClipDrop;
    IF (selFlag OR maskFlag) AND SectRect(selRect, altBits.bounds, r) THEN
        BEGIN
        clipBits.bounds := r;
        clipBits.rowBytes := ((r.right - r.left + 15) DIV 16) * 2;
        clipHandle := MacNewHandle(LONGINT(clipBits.rowBytes) * (r.bottom - r.top));
        IF clipHandle <> NIL THEN
            BEGIN
            clipBits.baseAddr := clipHandle^;
            CopyBits(altBits, clipBits, r, r, srcCopy, NIL);
            clipLasso := maskFlag;
            IF maskFlag THEN
                BEGIN
                maskBits.baseAddr := POINTER(ORD(maskHandle^));
                CopyBits(maskBits, clipBits, r, r, notSrcBic, NIL);
                END;
            END;
        END;
END;

FUNCTION  MPClip{(VAR bits: BitMap; VAR lasso: BOOLEAN): BOOLEAN};
BEGIN
    MPClip := clipHandle <> NIL;
    IF clipHandle <> NIL THEN
        BEGIN
        bits := clipBits;
        lasso := clipLasso;
        END;
END;

FUNCTION  MPClipPut{(addr: LONGINT): BOOLEAN};
VAR pic: PicPtr;
    size: LONGINT;
BEGIN
    MPClipPut := FALSE;
    pic := POINTER(addr);
    { its size is a word: up to 64K }
    size := BitAnd(pic^.picSize, 65535);
    IF (size > 10) AND NOT EmptyRect(pic^.picFrame) THEN
        BEGIN
        ScrapPut(FALSE, addr, size);
        MPClipPut := InfoScrap^.scrapSize = size + 8;
        END;
END;

FUNCTION  MPTextPut{(addr, size: LONGINT): BOOLEAN};
BEGIN
    MPTextPut := FALSE;
    IF size > 0 THEN
        BEGIN
        ScrapPut(TRUE, addr, size);
        MPTextPut := InfoScrap^.scrapSize = size + 8;
        END;
END;

PROCEDURE MPMenu{(menu, item: INTEGER)};
VAR enabled, checked: BOOLEAN;
BEGIN
    brushNow := theBrush;
    Settle;
    CheckMenus;
    MPItemState(menu, item, enabled, checked);
    IF enabled THEN
        BEGIN
        IF (menu = editMenu) AND ((item = cutItem) OR (item = copyItem)) THEN
            GrabClip;
        MenuCommand(menu, item);
        IF menu = fontMenu THEN
            FitSize;
        END;
END;

{ MacPaint's TrackCursor, which its main program called between events. It
  does not set the cursor here: the ToolKit has it }
PROCEDURE Track;
BEGIN
    hostCursor := FALSE;
    TrackCursor;
    hostCursor := TRUE;
    cursorFlag := TRUE;
END;

{ As TrackCursor finds it. inSel is from the last Track, which MPIdle calls
  while there is a selection }
FUNCTION  MPCursor{(h, v: INTEGER): INTEGER};
VAR savePort: GrafPtr;
    pt: Point;
BEGIN
    GetPort(savePort);
    SetPort(@myWind);
    SetPortBits(docBits);
    SetPt(pt, h, v);
    GlobalToLocal(pt);
    MPCursor := 0;
    IF windOpen AND PtInRect(pt, myWind.port.portRect)
        AND NOT ((selFlag OR maskFlag) AND inSel) THEN
        IF fatScroll THEN
            MPCursor := 2
        ELSE
            MPCursor := 1;
    SetPort(savePort);
END;

PROCEDURE MPSetCursor;
BEGIN
    SetCursor(toolCursor);
END;

PROCEDURE MPIdle;
BEGIN
    { the pencil in FatBits may become the hand, or no longer be it }
    IF textFlag OR selFlag OR maskFlag OR (fatFlag AND (theTool = pencilTool)) THEN
        Track;
END;

PROCEDURE MPShowAll{};
BEGIN
    MacShowAll;
END;

PROCEDURE MPShown{};
BEGIN
    MacShown;
END;

PROCEDURE MPPrint{(port: GrafPtr; page: Rect; fine: BOOLEAN)};
CONST
    maxFine = 28000;
VAR size:   LONGINT;
    dirty:  BOOLEAN;
    alert:  INTEGER;
BEGIN
    Settle;
    KillStuff;
    IF fine THEN
        BEGIN
        { the print server has the whole page in memory, and a fine one is
          four times what the document is: with 1 MB one of 30K prints, and
          with one of 37K the Lisa does nothing but swap. Saving it tells
          how much it is }
        dirty := docDirty;
        alert := alertWanted;
        size := MPSave;
        MPRelease;
        docDirty := dirty;
        alertWanted := alert;
        fine := (size >= 0) AND (size <= maxFine);
        END;
    printPort := port;
    printPage := page;
    hiResFlag := fine;
    PrintDoc;
    printPort := NIL;
    MacInitCursor;
END;
