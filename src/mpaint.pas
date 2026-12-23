PROGRAM MPaint;

{ LisaPaint: the main program of a ToolKit application. The process object
  reads the phrase file, then obeys the Desktop Manager's events until the
  last document is closed. }

USES
    {$U UObject     } UObject,
    {$U QuickDraw   } QuickDraw,
    {$U UDraw       } UDraw,
    {$U UABC        } UABC,
    {$U UUnivText   } UTKUniversalText,
    {$U PAINT/UPAINT} UPaint;

CONST
    phraseVersion = 1;          { the first line of PAINT/PHRASE.TEXT }

BEGIN
    process := TPaintProcess.CREATE(NIL, mainHeap);
    process.Commence(phraseVersion);
    process.Run;
    process.Complete(TRUE);
END.
