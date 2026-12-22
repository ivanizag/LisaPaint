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

VAR docFile: Str255;         { the document, as a file of UMacTB's }

FUNCTION  MPInit{(title: Str255): BOOLEAN};
BEGIN
    MPInit := MacInit;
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
        result := WriteData(ref, offset, count, POINTER(addr));
        result := CloseFile(ref);
        END;
END;

FUNCTION  MPStart{(hasDoc: BOOLEAN): BOOLEAN};
BEGIN
    MPStart := FALSE;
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
    IF quitFlag THEN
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

FUNCTION  MPSave{: LONGINT};
VAR fileDate, fileSize: LONGINT;
BEGIN
    MPSave := -1;
    { as MacPaint's File menu does: the last thing painted is only in the
      undo buffer until then }
    SetPort(@myWind);
    KillStuff;
    AcceptEdits;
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

PROCEDURE MPMouseDown{(h, v: INTEGER; modifiers: INTEGER)};
BEGIN
    theEvent.what := mouseDown;
    theEvent.message := 0;
    theEvent.when := TickCount;
    theEvent.where.h := h;
    theEvent.where.v := v;
    theEvent.modifiers := modifiers;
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

PROCEDURE MPMenu{(menu, item: INTEGER)};
BEGIN
    CheckMenus;
    MenuCommand(menu, item);
END;

PROCEDURE MPItemState{(menu, item: INTEGER; VAR enabled, checked: BOOLEAN)};
BEGIN
    enabled := TRUE;
    checked := FALSE;
    IF (menu >= 1) AND (menu <= 8) THEN
        IF shimMenus[menu] <> NIL THEN
            BEGIN
            enabled := BitTst(@shimMenus[menu]^^.enableFlags, 31 - item);
            checked := BitTst(@shimMenus[menu]^^.checks, 31 - item);
            END;
END;

PROCEDURE MPShowAll{};
BEGIN
    MacShowAll;
END;

PROCEDURE MPShown{};
BEGIN
    MacShown;
END;
