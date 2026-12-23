UNIT UMouse;

{ The mouse as MacPaint reads it: GetMouse and StillDown, from the Window
  Manager's Events unit; and MacPaint's data segment, from SysCall. They are here, in a unit of their own, because
  Events uses Storage, whose names (Ptr, Handle) clash with the ToolKit's
  UObject: UPaint uses this unit, and only its QuickDraw types. }

INTERFACE

USES
    {$U SysCall     } SysCall,
    {$U HWInt       } HWInt,
    {$U UnitStd     } UnitStd,
    {$U UnitHz      } UnitHz,
    {$U Storage     } Storage,
    {$U PmDecl      } PmDecl,
    {$U PmM         } PmM,
    {$U QuickDraw   } QuickDraw,
    {$U FontMgr     } FontMgr,
    {$U WM.Events   } Events,
    {$U Scrap       } Scrap;

{ Where the mouse is, in the current port's coordinates }
PROCEDURE MouseAt(VAR pt: Point);

{ TRUE while the button is still down since it was pressed }
FUNCTION  MouseStillDown: BOOLEAN;

{ Whether a Shift key and an Option key are down now }
PROCEDURE KeysHeld(VAR shift, option: BOOLEAN);

{ The next event, for a loop of MacPaint's that waits for one: evNone, or a
  press at a point of area, a release or a key, which it takes from the
  queue. Any other is the ToolKit's (a press elsewhere, an Apple key, the
  window's own events): it stays in the queue, and the answer is evOther, as
  it is when the tool is not active: the loop must end. port's coordinates }
CONST
    evNone  = 0;
    evPress = 1;
    evLift  = 2;
    evKey   = 3;
    evOther = 4;
FUNCTION  HostEvent(port: GrafPtr; area: Rect; VAR pt: Point; VAR ch: CHAR;
                    VAR shifted: BOOLEAN): INTEGER;

{ The picture on the Lisa's Clipboard, which the ToolKit has bound: its
  address, or 0 if there is none }
FUNCTION  ClipPicture: LONGINT;

{ A private data segment of the process, of size bytes, at addr: FALSE if
  there is no memory for it. Only one, of 256K at most: logical data
  segments 10 and 11. The ToolKit has 1 to 4, the printing library 5 to 9
  and 12, the Clipboard 13 and 14, and the Font Manager 16. QuickDraw
  hangs copying from such a
  segment to the display (whatever its number): copy through the
  process's own memory }
{ Before MakeSegment: when the process starts }
PROCEDURE MouseInit;

FUNCTION  MakeSegment(size: LONGINT; VAR addr: LONGINT): BOOLEAN;

{ A clock in milliseconds: the hardware's timer }
FUNCTION  Millis: LONGINT;

{ For finding faults: a line at the end of the file LPTRACE of the boot
  disk, a number after it and the time in milliseconds, if tracing is
  TRUE }
PROCEDURE Trace(s: Str255; n: LONGINT);
PROCEDURE TraceFlush;
PROCEDURE TraceStart;       { before any trace: no traces waiting }

IMPLEMENTATION

VAR
    traceBuf:   PACKED ARRAY [1..4096] OF CHAR;   { Trace's lines, for TraceFlush }
    traceLen:   INTEGER;

{$S MacTB }    { a segment of its own: the blank one is MacPaint's, and full }

PROCEDURE MouseAt{(VAR pt: Point)};
BEGIN
    GetMouse(pt);
END;

FUNCTION  MouseStillDown{: BOOLEAN};
BEGIN
    MouseStillDown := StillDown;
END;

PROCEDURE KeysHeld{(VAR shift, option: BOOLEAN)};
CONST { the keyboard's codes: both Shifts have one }
    leftOption = 104; rightOption = 78; anyShift = 126;
BEGIN
    shift := KeyIsDown(anyShift);
    option := KeyIsDown(leftOption) OR KeyIsDown(rightOption);
END;

FUNCTION  HostEvent{(port: GrafPtr; area: Rect; VAR pt: Point; VAR ch: CHAR;
                    VAR shifted: BOOLEAN): INTEGER};
VAR event: EventRecord;
    savePort: GrafPtr;
    kind: INTEGER;
BEGIN
    kind := evNone;
    IF NOT ImActive THEN
        kind := evOther
    ELSE IF PeekEvent(event) THEN
        BEGIN
        { where it was: from the coordinates of the event's window to port's }
        pt := event.where;
        GetPort(savePort);
        IF event.who <> NIL THEN
            BEGIN
            SetPort(event.who);
            LocalToGlobal(pt);
            END;
        SetPort(port);
        GlobalToLocal(pt);
        SetPort(savePort);
        ch := event.ascii;
        shifted := event.shiftKey;
        kind := evOther;
        IF event.what = buttonUp THEN
            kind := evLift
        ELSE IF event.what = buttonDown THEN
            BEGIN
            IF (event.who = activeFolder) AND PtInRect(pt, area) THEN
                kind := evPress;
            END
        ELSE IF event.what = keyDown THEN
            IF NOT event.appleKey THEN
                kind := evKey;
        IF kind <> evOther THEN
            GetEvent(event);
        END
    ELSE
        { the next event may be another process's }
        LetOthersRun;
    HostEvent := kind;
END;

FUNCTION  ClipPicture{: LONGINT};
VAR pic: PicHandle;
BEGIN
    ClipPicture := 0;
    GetGrScrap(pic);
    IF pic <> NIL THEN
        ClipPicture := ORD(pic^);
END;

FUNCTION  Millis{: LONGINT};
BEGIN
    Millis := Timer;
END;

{ The traces wait in traceBuf, and TraceFlush writes them: a write of the
  file takes long enough to change what is timed }
PROCEDURE TraceStart{};
BEGIN
    traceLen := 0;
END;

PROCEDURE TraceFlush{};
VAR err, refnum, cerr: INTEGER;
    path: Pathname;
    actual: LONGINT;
BEGIN
    IF traceLen > 0 THEN
        BEGIN
        path := '-#BOOT-LPTRACE';
        Make_File(err, path, 0);
        Open(err, path, refnum, [dwrite, append]);
        IF err <= 0 THEN
            BEGIN
            Write_Data(err, refnum, ORD(@traceBuf), traceLen, actual, sequential, 0);
            Close_Object(cerr, refnum);
            END;
        traceLen := 0;
        END;
END;

PROCEDURE Trace{(s: Str255; n: LONGINT)};
CONST tracing = FALSE;      { TRUE to find faults, with LPTRACE (macpaintp2lisa.py) }
VAR line: Str255;
    t: LONGINT;
    i: INTEGER;

    { n in decimal, at the end of line }
    PROCEDURE Digits(n: LONGINT);
    VAR d: STRING[12];
        neg: BOOLEAN;
    BEGIN
        d := '';
        neg := n < 0;
        IF neg THEN n := -n;
        REPEAT
            d := CONCAT(' ', d);
            d[1] := CHR(ORD('0') + n MOD 10);
            n := n DIV 10;
        UNTIL n = 0;
        IF neg THEN d := CONCAT('-', d);
        line := CONCAT(line, d);
    END;

BEGIN
    IF NOT tracing THEN
        EXIT(Trace);
    t := Timer;
    line := CONCAT(s, ' ');
    Digits(n);
    line := CONCAT(line, ' @');
    Digits(t);
    line := CONCAT(line, ' ');
    line[LENGTH(line)] := CHR(13);
    IF traceLen + LENGTH(line) > SIZEOF(traceBuf) THEN
        TraceFlush;
    FOR i := 1 TO LENGTH(line) DO
        traceBuf[traceLen + i] := line[i];
    traceLen := traceLen + LENGTH(line);
END;

VAR segMade:    BOOLEAN;     { the segment is made, at segAddr }
    segAddr:    LONGINT;

PROCEDURE MouseInit;
BEGIN
    segMade := FALSE;
END;

{ The segment is made once a process: the process lives on after its
  document is put away, and opens the next one }
FUNCTION  MakeSegment{(size: LONGINT; VAR addr: LONGINT): BOOLEAN};
VAR err, refnum: INTEGER;
    name: Pathname;
BEGIN
    IF NOT segMade THEN
        BEGIN
        name := 'LISAPAINT';
        Make_Dataseg(err, name, size, size, refnum, segAddr, 10, ds_private);
        segMade := err <= 0;
        END;
    addr := segAddr;
    MakeSegment := segMade;
END;

END.
