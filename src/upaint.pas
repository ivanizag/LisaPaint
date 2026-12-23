UNIT UPaint;

{ LisaPaint: MacPaint 1.3 in a ToolKit application of the Lisa Office
  System.

  MacPaint (UMacPaint, made from MacPaint.p) draws on a screen of its own,
  an offscreen bitmap, with its window, tool palette and pattern palette at
  the places the Macintosh had them. The view here is that screen: Draw
  copies it to the pad, and a press of the mouse is given to MacPaint as
  its main program gave it a mouseDown. While MacPaint follows the mouse it
  copies its screen to the window itself, through UMacTB's GetMouse. }

INTERFACE

USES
    {$U UObject        } UObject,
    {$U QuickDraw      } QuickDraw,
    {$U UDraw          } UDraw,
    {$U UABC           } UABC,
    {$U UUnivText      } UTKUniversalText,
    {$U PAINT/UMOUSE   } UMouse,
    {$U PAINT/UMACPAINT} UMacPaint;

CONST
    screenWidth  = 512;         { the Macintosh's screen, which MacPaint is laid out on }
    screenHeight = 342;
    menuHeight   = 20;          { MacPaint's menu bar, which is the Lisa's: not shown }
    barWide      = 22;          { what a new window has for the strips at its edges }
    barHigh      = 8;
    paintKind    = 1;           { the panel's selection: MacPaint has the mouse }
    blockBytes   = 512;         { the document is kept in blocks of 512 bytes, }
    arrayBlocks  = 48;          { 48 in each TArray: a heap object must be under 32K }
    menuCommands = 1000;        { a command of MacPaint's: 1000 * its menu + its item }
    editUndo     = 3001;        { Undo, the first of them in the menus }
    editCut      = 3003;
    editCopy     = 3004;
    editPaste    = 3005;
    editClear    = 3006;        { Clear, which is the ToolKit's uClear }
    notSaved     = 315;         { the error of a page that could not be saved: no memory }
    paintCursor  = 100;         { MacPaint's, to the ToolKit, plus MPCursor's number: from its firstUserCursor }
    phNoMemory   = 1101;        { our alerts, in the phrase file }
    phPicTrouble    = 1102;
    phClipTrouble = 1103;
    phNotSaved   = 1104;
    phNotShown   = 1105;
    maxArrays    = 3;           { 72K: a MacPaint document is 53K at most }

TYPE

    TPaintProcess = SUBCLASS OF TProcess
        FUNCTION  {TPaintProcess.}CREATE(object: TObject; itsHeap: THeap): TPaintProcess;
        FUNCTION  {TPaintProcess.}NewDocManager(volumePrefix: TFilePath; openAsTool: BOOLEAN)
                                               : TDocManager; OVERRIDE;
        PROCEDURE {TPaintProcess.}DoCursorChange(cursorNumber: TCursorNumber); OVERRIDE;
        PROCEDURE {TPaintProcess.}CursorAgain;
        END;

    TPaintDocManager = SUBCLASS OF TDocManager
        FUNCTION  {TPaintDocManager.}CREATE(object: TObject; itsHeap: THeap;
                                           itsPathPrefix: TFilePath): TPaintDocManager;
        FUNCTION  {TPaintDocManager.}NewWindow(heap: THeap; wmgrID: TWindowID): TWindow; OVERRIDE;
        PROCEDURE {TPaintDocManager.}SaveVersion(VAR error: INTEGER; volumePrefix: TFilePath;
                                                andContinue: BOOLEAN); OVERRIDE;
        PROCEDURE {TPaintDocManager.}Suspend(VAR error: INTEGER); OVERRIDE;
        PROCEDURE {TPaintDocManager.}Close(afterSuspend: BOOLEAN); OVERRIDE;
        END;

    TPaintWindow = SUBCLASS OF TWindow
        FUNCTION  {TPaintWindow.}CREATE(object: TObject; itsHeap: THeap;
                                       itsWmgrID: TWindowID): TPaintWindow;
        PROCEDURE {TPaintWindow.}BlankStationery; OVERRIDE;
        END;

    TPaintView = SUBCLASS OF TView
      {Variables: the document, as MacPaint saved it}
        docBytes:   LONGINT;
        blocks:     ARRAY [1..maxArrays] OF TArray;

        FUNCTION  {TPaintView.}CREATE(object: TObject; itsHeap: THeap; itsPanel: TPanel): TPaintView;
        PROCEDURE {TPaintView.}Draw; OVERRIDE;
        FUNCTION  {TPaintView.}CursorAt(mouseLPt: LPoint): TCursorNumber; OVERRIDE;
        FUNCTION  {TPaintView.}MaxPageToPrint: LONGINT; OVERRIDE;
        PROCEDURE {TPaintView.}ShowAll;
        PROCEDURE {TPaintView.}InHost(PROCEDURE Act);
        FUNCTION  {TPaintView.}StoreDoc(quiet: BOOLEAN): BOOLEAN;
        PROCEDURE {TPaintView.}StartPaint;
        END;

    { Prints the document's page, not what the view shows: MacPaint's screen }
    TPagePrint = SUBCLASS OF TPrintManager
        FUNCTION  {TPagePrint.}CREATE(object: TObject; itsHeap: THeap): TPagePrint;
        PROCEDURE {TPagePrint.}DrawPage; OVERRIDE;
        END;

    { What was cut or copied, on the Lisa's Clipboard: a bitmap. From its Draw
      the ToolKit makes the picture that other tools paste }
    TPaintClip = SUBCLASS OF TView
        high, wide: INTEGER;    { in pixels }
        rowBytes:   INTEGER;
        lasso:      BOOLEAN;    { it was taken with the lasso }
        rows:       TArray;

        FUNCTION  {TPaintClip.}CREATE(object: TObject; itsHeap: THeap; itsPanel: TPanel;
                                     VAR bits: BitMap; fromLasso: BOOLEAN): TPaintClip;
        PROCEDURE {TPaintClip.}Draw; OVERRIDE;
        END;

    TPaintSelection = SUBCLASS OF TSelection
        FUNCTION  {TPaintSelection.}CREATE(object: TObject; itsHeap: THeap;
                                          itsView: TPaintView): TPaintSelection;
        PROCEDURE {TPaintSelection.}MousePress(mouseLPt: LPoint); OVERRIDE;
        FUNCTION  {TPaintSelection.}CanDoCommand(cmdNumber: TCmdNumber;
                                                VAR checkIt: BOOLEAN): BOOLEAN; OVERRIDE;
        FUNCTION  {TPaintSelection.}NewCommand(cmdNumber: TCmdNumber): TCommand; OVERRIDE;
        PROCEDURE {TPaintSelection.}PutClip;
        FUNCTION  {TPaintSelection.}GetClip: BOOLEAN;
        FUNCTION  {TPaintSelection.}GetText: BOOLEAN;
        PROCEDURE {TPaintSelection.}IdleContinue(centiSeconds: LONGINT); OVERRIDE;
        PROCEDURE {TPaintSelection.}TypeKey(ch: CHAR);
        PROCEDURE {TPaintSelection.}KeyChar(ch: CHAR); OVERRIDE;
        PROCEDURE {TPaintSelection.}KeyBack(fWord: BOOLEAN); OVERRIDE;
        PROCEDURE {TPaintSelection.}KeyForward(fWord: BOOLEAN); OVERRIDE;
        PROCEDURE {TPaintSelection.}KeyReturn; OVERRIDE;
        PROCEDURE {TPaintSelection.}KeyEnter(dh, dv: INTEGER); OVERRIDE;
        END;


IMPLEMENTATION

{$S LPaint }    { a segment of its own: the blank one is MacPaint's, and full }

VAR
    started:    BOOLEAN;        { MacPaint has been started, for paintView }
    refused:    BOOLEAN;        { it could not be: not tried again at each Draw }
    paintView:  TPaintView;     { the document's view: one a process }
    clipMine:   BOOLEAN;        { MacPaint's scrap is what this process put on the Clipboard }
    clipBuf:    ARRAY [0..2047] OF INTEGER;     { rows of TPaintClip, to draw them, and GetText's text }


{ Shows the alert MacPaint wanted }
PROCEDURE ShowAlert;
VAR id, phrase: INTEGER;
BEGIN
    id := MPAlert;
    IF id <> 0 THEN
        BEGIN
        phrase := phPicTrouble;
        CASE id OF
            { its disk is memory here }
            2102, 2103, 2110, 2113, 2114: phrase := phNoMemory;
            2107, 2108: phrase := phClipTrouble;
            OTHERWISE
            END;
        IF NOT started THEN
            phrase := phNotShown;
        process.Stop(phrase);
        END;
END;


METHODS OF TPaintProcess;

    FUNCTION  {TPaintProcess.}CREATE{(object: TObject; itsHeap: THeap): TPaintProcess};
    BEGIN
        IF object = NIL THEN
            object := NewObject(itsHeap, THISCLASS);
        SELF := TPaintProcess(TProcess.CREATE(object, itsHeap));
        started := FALSE;
        refused := FALSE;
        paintView := NIL;
        clipMine := FALSE;
        MouseInit;
    END;

    FUNCTION  {TPaintProcess.}NewDocManager{(volumePrefix: TFilePath; openAsTool: BOOLEAN)
                                           : TDocManager};
    { Opened as a tool, by its own icon, it opens the document the ToolKit
      keeps with the tool, as it does by default: a refusal is "technical
      difficulties" to the Office System }
    BEGIN
        NewDocManager := TPaintDocManager.CREATE(NIL, mainHeap, volumePrefix);
    END;

    PROCEDURE {TPaintProcess.}DoCursorChange{(cursorNumber: TCursorNumber)};
    BEGIN
        IF cursorNumber > paintCursor THEN
            MPSetCursor
        ELSE IF cursorNumber <> noCursor THEN
            SUPERSELF.DoCursorChange(cursorNumber);
    END;

    { MacPaint may have set the cursor, or changed the tool: the ToolKit,
      which sets it only when its number changes, is to set it again }
    PROCEDURE {TPaintProcess.}CursorAgain;
    BEGIN
        SELF.ChangeCursor(noCursor);
        IF currentWindow <> NIL THEN
            IF currentWindow.IsActive THEN
                SELF.TrackCursor;
        { MacPaint hides it from the text being typed, until the mouse moves }
        IF MPObscured THEN
            ObscureCursor;
    END;

END;


METHODS OF TPaintDocManager;

    FUNCTION  {TPaintDocManager.}CREATE{(object: TObject; itsHeap: THeap;
                                        itsPathPrefix: TFilePath): TPaintDocManager};
    BEGIN
        IF object = NIL THEN
            object := NewObject(itsHeap, THISCLASS);
        SELF := TPaintDocManager(TDocManager.CREATE(object, itsHeap, itsPathPrefix));
    END;

    FUNCTION  {TPaintDocManager.}NewWindow{(heap: THeap; wmgrID: TWindowID): TWindow};
    BEGIN
        NewWindow := TPaintWindow.CREATE(NIL, heap, wmgrID);
    END;

    { The page goes into the document's heap before the ToolKit writes it }
    PROCEDURE {TPaintDocManager.}SaveVersion{(VAR error: INTEGER; volumePrefix: TFilePath;
                                             andContinue: BOOLEAN)};
    VAR stored: BOOLEAN;
    BEGIN
        stored := TRUE;
        IF started THEN
            stored := paintView.StoreDoc(FALSE);
        IF stored THEN
            SUPERSELF.SaveVersion(error, volumePrefix, andContinue)
        ELSE
            { the ToolKit says so, and leaves the document open }
            error := notSaved;
    END;

    { When the Lisa is switched off. No alert of ours then: it would wait for
      an answer under the Office System's own message }
    PROCEDURE {TPaintDocManager.}Suspend{(VAR error: INTEGER)};
    VAR stored: BOOLEAN;
    BEGIN
        stored := TRUE;
        IF started THEN
            stored := paintView.StoreDoc(TRUE);
        IF stored THEN
            SUPERSELF.Suspend(error)
        ELSE
            { the document would keep the page of the last time: it stays open }
            error := notSaved;
    END;

    { MacPaint starts again for the next document }
    PROCEDURE {TPaintDocManager.}Close{(afterSuspend: BOOLEAN)};
    BEGIN
        started := FALSE;
        refused := FALSE;
        paintView := NIL;
        SUPERSELF.Close(afterSuspend);
    END;

END;


METHODS OF TPaintWindow;

    FUNCTION  {TPaintWindow.}CREATE{(object: TObject; itsHeap: THeap;
                                    itsWmgrID: TWindowID): TPaintWindow};
    BEGIN
        IF object = NIL THEN
            object := NewObject(itsHeap, THISCLASS);
        SELF := TPaintWindow(TWindow.CREATE(object, itsHeap, itsWmgrID, TRUE));
    END;

    { A new document: one panel, MacPaint's screen below its menu bar, all of
      it, in a window as big as that, as MacWorks shows a Macintosh's }
    PROCEDURE {TPaintWindow.}BlankStationery;
    VAR heap:       THeap;
        panel:      TPanel;
        view:       TPaintView;
        selection:  TSelection;
        size:       Point;
    BEGIN
        heap := SELF.Heap;
        panel := TPanel.CREATE(NIL, heap, SELF, 40, 40, [], []);
        view := TPaintView.CREATE(NIL, heap, panel);
        selection := panel.selection.FreedAndReplacedBy(TPaintSelection.CREATE(NIL, heap, view));
        { and the strips where scroll bars would be. The lower one gets less
          than it takes, for the window to fit on the Lisa's screen: what it
          hides is the grey under the patterns }
        SetPt(size, screenWidth + barWide, screenHeight - menuHeight + barHigh);
        SELF.ResizeTo(size);
    END;

END;


METHODS OF TPaintView;

    FUNCTION  {TPaintView.}CREATE{(object: TObject; itsHeap: THeap; itsPanel: TPanel): TPaintView};
    VAR extent: LRect;
        i:      INTEGER;
    BEGIN
        IF object = NIL THEN
            object := NewObject(itsHeap, THISCLASS);
        SetLRect(extent, 0, menuHeight, screenWidth, screenHeight);
        SELF := TPaintView(itsPanel.NewView(object, extent, TPagePrint.CREATE(NIL, itsHeap),
                                            stdMargins, FALSE));
        SELF.docBytes := 0;
        FOR i := 1 TO maxArrays DO
            SELF.blocks[i] := NIL;
    END;

    { MacPaint saves the page, and its bytes go into the view's blocks: FALSE,
      after telling the user, if it could not, and they are as they were }
    FUNCTION  {TPaintView.}StoreDoc{(quiet: BOOLEAN): BOOLEAN};
    VAR id: INTEGER;
        size, offset, n: LONGINT;
        i, k, need: INTEGER;
        arr: TArray;
        block: ARRAY [0..255] OF INTEGER;
    BEGIN
        StoreDoc := FALSE;
        size := MPSave;
        IF (size >= 0) AND (size <= maxArrays * arrayBlocks * ORD4(blockBytes)) THEN
            BEGIN
            { the arrays there are used again, and those missing are made before
              any is written: if the document cannot grow, the ToolKit ends the
              process, and what the document had is still whole }
            need := (size + arrayBlocks * ORD4(blockBytes) - 1) DIV (arrayBlocks * ORD4(blockBytes));
            FOR k := 1 TO need DO
                IF SELF.blocks[k] = NIL THEN
                    BEGIN
                    arr := TArray.CREATE(NIL, SELF.Heap, arrayBlocks, blockBytes);
                    SELF.blocks[k] := arr;
                    END;
            offset := 0;
            FOR k := 1 TO need DO
                FOR i := 1 TO arrayBlocks DO
                    BEGIN
                    n := size - offset;
                    IF n > blockBytes THEN
                        n := blockBytes;
                    IF n > 0 THEN
                        BEGIN
                        MPGet(offset, n, ORD(@block));
                        IF i <= SELF.blocks[k].size THEN
                            SELF.blocks[k].PutAt(i, @block)
                        ELSE
                            SELF.blocks[k].InsLast(@block);
                        END;
                    offset := offset + blockBytes;
                    END;
            FOR k := need + 1 TO maxArrays DO
                IF SELF.blocks[k] <> NIL THEN
                    BEGIN
                    SELF.blocks[k].Free;
                    SELF.blocks[k] := NIL;
                    END;
            SELF.docBytes := size;
            StoreDoc := TRUE;
            END
        ELSE
            BEGIN
            id := MPAlert;      { this says more }
            IF NOT quiet THEN
                process.Stop(phNotSaved);
            END;
        MPRelease;
    END;

    { Starts MacPaint, with the page the document has }
    PROCEDURE {TPaintView.}StartPaint;
    VAR offset, n, i: LONGINT;
        k:          INTEGER;
        savePort:   GrafPtr;
        pages:      TPagePrint;
    BEGIN
        GetPort(savePort);
        MPHost(NIL, 0, 0);
        started := MPInit;
        clipMine := FALSE;
        IF started THEN
            BEGIN
            offset := 0;
            FOR k := 1 TO maxArrays DO
                IF SELF.blocks[k] <> NIL THEN
                    FOR i := 1 TO SELF.blocks[k].size DO
                        BEGIN
                        n := SELF.docBytes - offset;
                        IF n > blockBytes THEN
                            n := blockBytes;
                        IF n > 0 THEN
                            MPPut(offset, n, ORD(SELF.blocks[k].At(i)));
                        offset := offset + blockBytes;
                        END;
            started := MPStart(SELF.docBytes > 0);
            END;
        refused := NOT started;
        paintView := SELF;
        IF SELF.printManager = NIL THEN
            BEGIN
            { a document made before LisaPaint could print }
            pages := TPagePrint.CREATE(NIL, SELF.Heap);
            SELF.printManager := pages;
            SELF.isPrintable := TRUE;
            SELF.panel.window.panelToPrint := SELF.panel;
            pages.Init(SELF, stdMargins);
            { which gives it the paper's measures }
            SELF.ReactToPrinterChange;
            END;
        SetPort(savePort);
        thePad.Focus;
    END;

    FUNCTION  {TPaintView.}MaxPageToPrint{: LONGINT};
    BEGIN
        MaxPageToPrint := 1;
    END;

    { The tool's cursor over the page, the arrow elsewhere }
    FUNCTION  {TPaintView.}CursorAt{(mouseLPt: LPoint): TCursorNumber};
    VAR cursor: INTEGER;
    BEGIN
        CursorAt := arrowCursor;
        IF started THEN
            BEGIN
            cursor := MPCursor(mouseLPt.h, mouseLPt.v);
            IF cursor > 0 THEN
                CursorAt := paintCursor + cursor;
            END;
    END;

    { MacPaint's screen. MacPaint is started the first time it is shown }
    PROCEDURE {TPaintView.}Draw;
    VAR bits:       BitMap;
        srcRect:    Rect;
        top:        INTEGER;
        dstLRect:   LRect;
        first:      BOOLEAN;
    BEGIN
        first := NOT started;
        IF NOT started AND NOT refused THEN
            SELF.StartPaint;
        SetLRect(dstLRect, 0, 0, screenWidth, screenHeight);
        IF started THEN
            BEGIN
            top := 0;
            WHILE top < screenHeight DO
                BEGIN
                MPBand(top, bits);
                srcRect := bits.bounds;
                SetLRect(dstLRect, srcRect.left, srcRect.top, srcRect.right, srcRect.bottom);
                thePad.DrawLBits(bits, srcRect, dstLRect, srcCopy, NIL);
                top := srcRect.bottom;
                END;
            { later, this may be only the part of the window a dialog was
              over: MPShowAll still has to show what changed in the rest }
            IF first THEN
                MPShown;
            END
        ELSE
            FillLRect(dstLRect, lPatGray);
    END;

    { Shows the whole screen in every pane, after MacPaint has had an event }
    PROCEDURE {TPaintView.}ShowAll;

        PROCEDURE DrawOnThePad;
        BEGIN
            SELF.Draw;
        END;

    BEGIN
        SELF.panel.OnAllPadsDo(DrawOnThePad);
    END;

    { Does Act, which calls MacPaint, with MacPaint's screen in the window:
      then shows what it drew }
    PROCEDURE {TPaintView.}InHost{(PROCEDURE Act)};

        PROCEDURE ActOnThePad;
        VAR origin: Point;
            port:   GrafPtr;
        BEGIN
            thePad.LPtToPt(zeroLPt, origin);
            GetPort(port);
            MPHost(port, origin.h, origin.v);
            Act;
            MPShowAll;
            MPHost(NIL, 0, 0);
            SetPort(port);
        END;

    BEGIN
        SELF.panel.OnAllPadsDo(ActOnThePad);
    END;

END;


METHODS OF TPagePrint;

    FUNCTION  {TPagePrint.}CREATE{(object: TObject; itsHeap: THeap): TPagePrint};
    BEGIN
        IF object = NIL THEN
            object := NewObject(itsHeap, THISCLASS);
        SELF := TPagePrint(TPrintManager.CREATE(object, itsHeap));
    END;

    { MacPaint's page is 8 by 10 inches: in the middle of what the printer
      can print of the paper, or smaller, in proportion, if it does not fit }
    PROCEDURE {TPagePrint.}DrawPage;
    CONST topRows = 10;
        gapRows = 80;           { of 144 to the inch }
    VAR paper, page: Rect;
        res:        Point;
        wide, high, paperH, paperV, skip: LONGINT;
        port:       GrafPtr;
    BEGIN
        IF started THEN
            BEGIN
            paper := SELF.printerMetrics.printRect;
            res := SELF.printerMetrics.res;
            wide := 8 * ORD4(res.h);
            high := 10 * ORD4(res.v);
            paperH := paper.right - paper.left;
            paperV := paper.bottom - paper.top;
            { the server says 96 by 64 for its sideways page of 144 by 96 }
            IF res.v = 64 THEN
                BEGIN
                wide := wide * 3 DIV 2;
                high := high * 3 DIV 2;
                END;
            { rows at the top of the paper to keep out of }
            IF (res.v = 64) OR (res.h = res.v) THEN
                { sideways the print server draws the page in bands 112 dots
                  wide, and QuickDraw, scaling a strip, starts each row of a
                  band as far back as the strip's left edge: up to 9 rows
                  before. On the first rows that is before the band's segment,
                  and the server dies with nothing printed }
                skip := topRows
            ELSE
                { upright, those above the print head when a sheet starts: the
                  server feeds a whole sheet to print there }
                skip := gapRows * res.v DIV 144;
            IF high > paperV - skip THEN
                BEGIN
                wide := wide * (paperV - skip) DIV high;
                high := paperV - skip;
                END;
            IF wide > paperH THEN
                BEGIN
                high := high * paperH DIV wide;
                wide := paperH;
                END;
            IF (paperV - high) DIV 2 > skip THEN
                skip := (paperV - high) DIV 2;
            page.left := paper.left + (paperH - wide) DIV 2;
            page.top := paper.top + skip;
            page.right := page.left + wide;
            page.bottom := page.top + high;
            GetPort(port);
            MPHost(NIL, 0, 0);
            MPPrint(port, page, wide >= 1152);
            SetPort(port);
            process.ChangeCursor(noCursor);
            END;
    END;

END;


METHODS OF TPaintClip;

    FUNCTION  {TPaintClip.}CREATE{(object: TObject; itsHeap: THeap; itsPanel: TPanel;
                                  VAR bits: BitMap; fromLasso: BOOLEAN): TPaintClip};
    VAR extent: LRect;
        arr:    TArray;
        i:      INTEGER;
        size:   Point;
    BEGIN
        IF object = NIL THEN
            object := NewObject(itsHeap, THISCLASS);
        WITH bits.bounds DO
            SetPt(size, right - left, bottom - top);
        SetLRect(extent, 0, 0, size.h, size.v);
        SELF := TPaintClip(itsPanel.NewView(object, extent, NIL, stdMargins, FALSE));
        SELF.wide := size.h;
        SELF.high := size.v;
        SELF.rowBytes := bits.rowBytes;
        SELF.lasso := fromLasso;
        arr := TArray.CREATE(NIL, itsHeap, size.v, bits.rowBytes);
        SELF.rows := arr;
        FOR i := 0 TO size.v - 1 DO
            BEGIN
            XferLeft(POINTER(ORD(bits.baseAddr) + ORD4(i) * bits.rowBytes), @clipBuf, bits.rowBytes);
            arr.InsLast(@clipBuf);
            END;
    END;

    { In bands, from the process's memory }
    PROCEDURE {TPaintClip.}Draw;
    VAR bits:       BitMap;
        srcRect:    Rect;
        dstLRect:   LRect;
        top, n, i:  INTEGER;
    BEGIN
        { MacPaint's own mark, in the picture, of what the lasso took }
        IF genClipPic AND SELF.lasso THEN
            PicComment(12345, 0, NIL);
        bits.baseAddr := @clipBuf;
        bits.rowBytes := SELF.rowBytes;
        top := 0;
        WHILE top < SELF.high DO
            BEGIN
            n := SIZEOF(clipBuf) DIV SELF.rowBytes;
            IF n > SELF.high - top THEN
                n := SELF.high - top;
            FOR i := 1 TO n DO
                XferLeft(POINTER(ORD(SELF.rows.At(top + i))),
                         POINTER(ORD(@clipBuf) + ORD4(i - 1) * SELF.rowBytes), SELF.rowBytes);
            SetRect(bits.bounds, 0, top, SELF.rowBytes * 8, top + n);
            SetRect(srcRect, 0, top, SELF.wide, top + n);
            SetLRect(dstLRect, 0, top, SELF.wide, top + n);
            thePad.DrawLBits(bits, srcRect, dstLRect, srcCopy, NIL);
            top := top + n;
            END;
    END;

END;


METHODS OF TPaintSelection;

    FUNCTION  {TPaintSelection.}CREATE{(object: TObject; itsHeap: THeap;
                                       itsView: TPaintView): TPaintSelection};
    BEGIN
        IF object = NIL THEN
            object := NewObject(itsHeap, THISCLASS);
        SELF := TPaintSelection(TSelection.CREATE(object, itsHeap, itsView, paintKind, zeroLPt));
    END;

    { The mouse goes to MacPaint, at its screen's coordinates, which are the
      view's. MacPaint draws in the window it was pressed in, where the pad
      puts the screen's top left }
    PROCEDURE {TPaintSelection.}MousePress{(mouseLPt: LPoint)};
    VAR pad:        TPad;
        origin:     Point;
        port:       GrafPtr;
        keys:       INTEGER;
    BEGIN
        IF started THEN
            BEGIN
            pad := thePad;
            pad.Focus;
            pad.LPtToPt(zeroLPt, origin);
            GetPort(port);
            MPHost(port, origin.h, origin.v);
            { the Macintosh's modifiers }
            keys := 0;
            IF clickState.fApple THEN
                keys := keys + 256;
            IF clickState.fShift THEN
                keys := keys + 512;
            IF clickState.fOption THEN
                keys := keys + 2048;
            MPMouseDown(mouseLPt.h, mouseLPt.v, keys, clickState.clickCount > 1);
            IF MPDirty THEN
                SELF.MarkChanged;
            { what MacPaint drew once the button was up }
            MPShowAll;
            MPHost(NIL, 0, 0);
            SetPort(port);
            pad.Focus;
            TPaintProcess(process).CursorAgain;
            ShowAlert;
            END;
    END;

    { MacPaint's menus: it says which items can be chosen, and are checked.
      The ToolKit asks for every item before a menu is shown, Undo first of
      MacPaint's }
    FUNCTION  {TPaintSelection.}CanDoCommand{(cmdNumber: TCmdNumber;
                                             VAR checkIt: BOOLEAN): BOOLEAN};
    VAR enabled, checked: BOOLEAN;
        command: INTEGER;
    BEGIN
        command := cmdNumber;
        IF command = uClear THEN
            command := editClear;
        IF command < menuCommands THEN
            CanDoCommand := SUPERSELF.CanDoCommand(cmdNumber, checkIt)
        ELSE IF NOT started THEN
            CanDoCommand := FALSE
        ELSE
            BEGIN
            { Clear may be asked for alone, by the Clear key }
            IF (command = editUndo) OR (command = editClear) THEN
                MPReady;
            MPItemState(command DIV menuCommands, command MOD menuCommands, enabled, checked);
            checkIt := checked;
            CanDoCommand := enabled;
            END;
    END;

    { MacPaint does its commands itself, and undoes them: there is no TCommand
      for the ToolKit }
    FUNCTION  {TPaintSelection.}NewCommand{(cmdNumber: TCmdNumber): TCommand};
    VAR command: INTEGER;
        ready:  BOOLEAN;

        PROCEDURE Choose;
        BEGIN
            MPMenu(command DIV menuCommands, command MOD menuCommands);
        END;

    BEGIN
        command := cmdNumber;
        IF command = uClear THEN
            command := editClear;
        IF command < menuCommands THEN
            NewCommand := SUPERSELF.NewCommand(cmdNumber)
        ELSE
            BEGIN
            NewCommand := NIL;
            ready := started;
            IF ready AND (command = editPaste) THEN
                ready := SELF.GetClip;
            IF ready THEN
                BEGIN
                paintView.InHost(Choose);
                TPaintProcess(process).CursorAgain;
                IF (command = editCut) OR (command = editCopy) THEN
                    SELF.PutClip;
                ShowAlert;
                IF MPDirty THEN
                    SELF.MarkChanged;
                END;
            END;
    END;

    { What MacPaint has just cut or copied goes on the Lisa's Clipboard. There
      is no undoing that, as on the Macintosh }
    PROCEDURE {TPaintSelection.}PutClip;
    VAR bits:       BitMap;
        lasso:      BOOLEAN;
        clipSel:    TSelection;
        heap:       THeap;
        panel:      TPanel;
        view:       TPaintClip;
    BEGIN
        IF MPClip(bits, lasso) THEN
            BEGIN
            clipboard.AboutToCut;
            clipboard.BeginCut;
            clipSel := clipboard.window.selectPanel.selection;
            heap := clipSel.Heap;
            panel := clipSel.panel;
            PushFocus;
            clipboard.window.Focus;
            view := TPaintClip.CREATE(NIL, heap, panel, bits, lasso);
            PopFocus;
            clipSel := clipSel.FreedAndReplacedBy(
                TSelection.CREATE(NIL, heap, view, paintKind, zeroLPt));
            clipboard.EndCut;
            clipboard.CommitCut;
            MPClipDrop;
            clipMine := TRUE;
            END;
    END;

    { What is on the Lisa's Clipboard becomes MacPaint's scrap, unless it is
      that already: FALSE, after telling the user, if there is no picture or
      text }
    FUNCTION  {TPaintSelection.}GetClip{: BOOLEAN};
    VAR pic: LONGINT;
        good: BOOLEAN;
    BEGIN
        good := clipMine AND (clipboard.cuttingProcessID = myProcessID);
        IF NOT good THEN
            BEGIN
            clipMine := FALSE;
            { the picture is made when the document is left: this process may
              have put there what another document of its had }
            IF clipboard.cuttingProcessID = myProcessID THEN
                clipboard.Publicize;
            clipboard.Bind;
            pic := ClipPicture;
            IF pic <> 0 THEN
                good := MPClipPut(pic);
            IF NOT good AND clipboard.hasUniversalText THEN
                good := SELF.GetText;
            clipboard.Unbind;
            IF NOT good THEN
                IF clipboard.hasView OR clipboard.hasPicture OR clipboard.hasUniversalText THEN
                    process.Stop(phUnkClip)
                ELSE
                    process.Stop(phNoClip);
            END;
        GetClip := good;
    END;

    { The Clipboard's universal text, which Bind has made ready, without its
      fonts and margins, becomes MacPaint's scrap: its first 4096 characters,
      which is more than the window can show }
    FUNCTION  {TPaintSelection.}GetText{: BOOLEAN};
    TYPE Chars = PACKED ARRAY [0..4095] OF CHAR;
    VAR reader: TTKReadUnivText;
        text:   ^Chars;
        ch:     CHAR;
        size, n, i: INTEGER;
    BEGIN
        GetText := FALSE;
        reader := TTKReadUnivText.CREATE(NIL, mainHeap, NIL, 256, []);
        IF reader <> NIL THEN
            BEGIN
            text := POINTER(ORD(@clipBuf));
            size := 0;
            REPEAT
                reader.ReadRun;
                n := reader.data.size;
                FOR i := 1 TO n DO
                    IF size < SIZEOF(clipBuf) THEN
                        BEGIN
                        ch := reader.data.At(i);
                        { a tab, or another without a shape }
                        IF (ORD(ch) < 32) AND (ORD(ch) <> 13) THEN
                            ch := ' ';
                        text^[size] := ch;
                        size := size + 1;
                        END;
            UNTIL (n = 0) OR (size = SIZEOF(clipBuf));
            reader.Free;
            GetText := MPTextPut(ORD(text), size);
            END;
    END;

    PROCEDURE {TPaintSelection.}IdleContinue{(centiSeconds: LONGINT)};

        PROCEDURE Idle;
        BEGIN
            MPIdle;
        END;

    BEGIN
        SUPERSELF.IdleContinue(centiSeconds);
        IF SELF.window.IsActive THEN
            BEGIN
            IF started THEN
                paintView.InHost(Idle);
            { and those of starting MacPaint }
            ShowAlert;
            END;
    END;

    PROCEDURE {TPaintSelection.}TypeKey{(ch: CHAR)};

        PROCEDURE Press;
        BEGIN
            MPKey(ch, 0);
        END;

    BEGIN
        IF started THEN
            BEGIN
            paintView.InHost(Press);
            TPaintProcess(process).CursorAgain;
            ShowAlert;
            IF MPDirty THEN
                SELF.MarkChanged;
            END;
    END;

    PROCEDURE {TPaintSelection.}KeyChar{(ch: CHAR)};
    BEGIN
        SELF.TypeKey(ch);
    END;

    PROCEDURE {TPaintSelection.}KeyBack{(fWord: BOOLEAN)};
    BEGIN
        SELF.TypeKey(CHR(8));
    END;

    { Shift and Backspace, which MacPaint does not tell from Backspace }
    PROCEDURE {TPaintSelection.}KeyForward{(fWord: BOOLEAN)};
    BEGIN
        SELF.TypeKey(CHR(8));
    END;

    PROCEDURE {TPaintSelection.}KeyReturn;
    BEGIN
        SELF.TypeKey(CHR(13));
    END;

    { Enter; the arrows, which are the ToolKit's KeyEnter too, do nothing }
    PROCEDURE {TPaintSelection.}KeyEnter{(dh, dv: INTEGER)};
    BEGIN
        IF (dh = 0) AND (dv = 0) THEN
            SELF.TypeKey(CHR(3));
    END;

END;

END.
