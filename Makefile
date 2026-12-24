# LisaPaint: a painting tool of the Lisa Office System, on the way to a port
# of MacPaint 1.3, built as a developer of 1984 would have: with Apple's Lisa
# Workshop 3.0 and its ToolKit, in the izlisa emulator. `make` runs every
# step that is out of date:
#
#   fetch     clones izlisa at a pinned commit and builds it, and downloads
#             Apple's diskettes from Bitsavers, checked against SHA256SUMS:
#             Workshop 3.0 1-6, 8 (the ToolKit libraries) and 9 (the
#             ToolKit's phrase file and Alert tool), and Office System 3.1 1-5
#   workshop  installs the Workshop from its diskettes on a blank 10 MB
#             ProFile: out/checkpoints/workshop.image
#   office    installs the Office System from its diskettes on a blank 5 MB
#             ProFile: out/checkpoints/office.image
#   build     the tool, built by the Workshop and written by it on a
#             diskette: out/workshop.dc42. PAINT/MAKE (scripts/exec)
#             compiles src/upaint.pas and src/mpaint.pas, the phrase file
#             src/phrase.text, and links them with the ToolKit;
#             scripts/host/checkbuild.py reads the listings
#   diskette  out/LisaPaint.dc42: that diskette after the Office System has
#             made its catalog, as it does when a diskette has none
#             (out/catalog.dc42), and has been used to arrange it as Apple's
#             tool diskettes: a name with VERSION, the tool, its paper and
#             a folder of examples. Drag them from it onto the ProFile
#   image     out/LisaPaint.image: a 5 MB ProFile that starts the Office
#             System, with LisaPaint installed from its diskette
#
# Other targets:
#   test      opens the tool from the diskette in the Office System, paints
#             with the mouse and takes pictures: out/test.png; the ProFile
#             as the test left it is out/work/test.image
#   test-menus does the same with MacPaint's menus: out/test-menus.png and
#             out/work/menus-*.png
#   test-cursors does the same with the cursor of each tool:
#             out/test-cursors.png and out/work/cursors-*.png
#   test-dialogs does the same with its dialogs, Show Page and double clicks:
#             out/test-dialogs.png and out/work/dialogs-*.png
#   test-clipboard does the same with Revert and with the Clipboard, between
#             two documents: out/test-clipboard.png and
#             out/work/clipboard-*.png
#   test-calculator pastes what the Lisa's Calculator copied:
#             out/test-calculator.png and out/work/calculator-*.png
#   test-text pastes text, the name of the Clock's icon: out/test-text.png
#             and out/work/text-*.png
#   test-print does the same with an ImageWriter, at high and low
#             resolution: the pages are out/work/print-page_*.png
#   test-fixes repeats what was once wrong: a new window's size, a quick drag
#             of a selection, Shift and Backspace, and a document named
#             Paint1: out/test-fixes.png and out/work/fixes-*.png
#   Those tests only take pictures: they do not fail if one is wrong
#   test-image starts the Lisa from out/LisaPaint.image, paints, and fails if
#             the document is not the same when it is opened again:
#             out/test-image.png and out/work/image-*.png
#   test-all  all the tests
#   help      lists the targets
#   clean     removes out/, everything made here
#   distclean also removes what was fetched: fetched/
#
# Works with GNU make 3.81: a recipe that needs one shell for several
# commands (a cd) joins them with ; and \, and -e and pipefail come with
# SHELL

SHELL := /bin/bash -eo pipefail
.DELETE_ON_ERROR:
.NOTPARALLEL:
.SUFFIXES:

IZLISA_REPO   := https://github.com/ivanizag/izlisa.git
IZLISA_COMMIT := 26d3d00391fd950c7ca2d13fb093653255241750
MIRROR ?= https://bitsavers.mirrorservice.org/bits/Apple/Lisa
OFFICE_ARCHIVE := Lisa_Office_System_3.1.7z
# in the name of the diskette, after `make clean` if it changes
VERSION ?= 1.0

R     := $(CURDIR)
O     := $(R)/fetched/originals
IZLISA := $(R)/fetched/repositories/izlisa
IZLISA_PIN := $(IZLISA)/.git/pinned-$(IZLISA_COMMIT)
OUT   := $(R)/out
EMU   := $(OUT)/bin/izlisa-headless
UN7Z  := $(OUT)/bin/un7z
C     := $(OUT)/checkpoints
W     := $(OUT)/work
STAGE := $(OUT)/stage
P     := $(R)/scripts/izlisa
H     := $(R)/scripts/host
PY    := PYTHONPATH=$(H) python3
# script FILE: a scripts/izlisa/ emulator script as one -script argument
script = "$$(tr '\n' ' ' < $(P)/$(1))"
# a blank ProFile of 10 MB: 19,456 blocks of 532 bytes
BLANK_PROFILE = head -c 10350592 /dev/zero >
# and one of 5 MB: 9,728 blocks
BLANK_PROFILE5 = head -c 5175296 /dev/zero >
# has DISK NAME...: fails unless the disk has each file
has = for f in $(2); do $(PY) $(H)/lisaget.py $(1) | grep -qi "  $$f$$" \
  || { echo "$(1) has no $$f" >&2; exit 1; }; done

WS     := $(foreach n,1 2 3 4 5 6,$(O)/688-00$(shell echo $$((35+$(n))))_Pascal_Workshop_3.0_$(n).dc42)
WS8    := $(O)/688-0043_Pascal_Workshop_3.0_8.dc42
WS9    := $(O)/688-0044_Pascal_Workshop_3.0_9.dc42
OFFICE := $(O)/682-0096-B_Office_System_3.1_1.dc42 \
  $(O)/682-0097-B_Office_System_3.1_2.dc42 \
  $(O)/682-0097-B_Office_System_3.1_3.dc42 \
  $(O)/682-0099-B_Office_System_3.1_4.dc42 \
  $(O)/682-0100-B_Office_System_3.1_5.dc42
WORKSHOP := $(C)/workshop.image
INSTALLED := $(C)/office.image
PRINTER   := $(C)/printer.image

# What the build takes from Workshop diskettes 8 and 9, DISKETTE:NAME:LISANAME
COPIES := $(WS8):TKLIB.Obj:TKLIB.OBJ $(WS8):TK2LIB.Obj:TK2LIB.OBJ \
  $(WS9):ALERT:TK/ALERT.OBJ $(WS9):LIBTK/PABC.TEXT:TK/PABC.TEXT \
  $(WS9):QD/graftypes.text:QD/GRAFTYPES.TEXT
# The files of the build, on the build disk as PAINT/<name>
STAGED := $(STAGE)/PAINT-PAINTASM.TEXT $(STAGE)/PAINT-LPASM.TEXT \
  $(STAGE)/PAINT-UMOUSE.TEXT \
  $(STAGE)/PAINT-UMACTB.TEXT $(STAGE)/PAINT-MACPAINT.TEXT \
  $(STAGE)/PAINT-GLUE.TEXT $(STAGE)/PAINT-FONT249.TEXT \
  $(STAGE)/PAINT-UPAINT.TEXT $(STAGE)/PAINT-MPAINT.TEXT \
  $(STAGE)/PAINT-PHRASE.TEXT $(STAGE)/PAINT-TOOLDISK.TEXT \
  $(STAGE)/PAINT-ICON.TEXT $(STAGE)/PAINT-MAKE.TEXT
DISKTOOLS := $(H)/lisavol.py $(H)/dc42vol.py $(H)/lisaget.py

.PHONY: all fetch workshop office build diskette image test test-image test-all test-menus test-cursors test-dialogs test-clipboard test-calculator test-text test-print clean distclean help
all: diskette image
fetch: $(EMU) $(WS) $(WS8) $(WS9) $(OFFICE)
workshop: fetch $(WORKSHOP)
office: fetch $(INSTALLED)
build: fetch $(OUT)/workshop.dc42
diskette: fetch $(OUT)/LisaPaint.dc42
image: fetch $(OUT)/LisaPaint.image
help:
	@sed -n '1,/^$$/s/^# \{0,1\}//p' $(R)/Makefile
clean:
	rm -rf $(OUT)
distclean: clean
	rm -rf $(R)/fetched

$(O) $(C) $(W) $(STAGE):
	mkdir -p $@

# ---- fetch

$(IZLISA_PIN):
	[ -d $(IZLISA)/.git ] || git clone -q $(IZLISA_REPO) $(IZLISA)
	git -C $(IZLISA) cat-file -e $(IZLISA_COMMIT)^{commit} 2>/dev/null || git -C $(IZLISA) fetch -q origin
	git -C $(IZLISA) checkout -q $(IZLISA_COMMIT)
	touch $@

$(EMU): $(IZLISA_PIN)
	cd $(IZLISA) && go build -o $@ ./frontend/headless

$(UN7Z): $(H)/un7z/main.go $(H)/un7z/go.mod $(H)/un7z/go.sum
	cd $(H)/un7z && go build -o $@ .

# keep a fetched file FILE.part as FILE if SHA256SUMS has its hash
keep = [ "$$(shasum -a 256 < $@.part | cut -d' ' -f1)" = \
  "$$(grep ' $(notdir $@)$$' $(R)/SHA256SUMS | cut -d' ' -f1)" ] && mv $@.part $@ \
  || { echo "$(notdir $@) is not the file SHA256SUMS expects" >&2; exit 1; }

$(O)/688-%.dc42: | $(O)
	curl -fsS -o $@.part $(MIRROR)/workshop_3.0/$(notdir $@)
	$(keep)

$(O)/$(OFFICE_ARCHIVE): | $(O)
	curl -fsS -o $@.part $(MIRROR)/office_3.x/$(notdir $@)
	$(keep)

# the Office System diskettes come in one archive; as secondary files, it and
# un7z are made only when a diskette is missing, and never deleted
.SECONDARY: $(O)/$(OFFICE_ARCHIVE) $(UN7Z)
$(O)/682-%.dc42: $(O)/$(OFFICE_ARCHIVE) | $(UN7Z)
	$(UN7Z) $< $(notdir $@) > $@.part
	$(keep)

# ---- the Workshop and the Office System, installed from their diskettes

# The Workshop installs from diskette 1, booted with Apple-2 from the boot
# menu; the emulator puts in the next diskette each time one is ejected
$(WORKSHOP): $(WS) $(P)/workshop.script $(DISKTOOLS) | $(EMU) $(C) $(W)
	cd $(W); \
	n=1; for f in $(WS); do cp $$f w$$n.dc42; n=$$((n+1)); done; \
	$(BLANK_PROFILE) w.image; \
	$(EMU) -pram "" -profile w.image -frames 3000 \
	  -script $(call script,workshop.script) -png workshop.png \
	  w1.dc42 w2.dc42 w3.dc42 w4.dc42 w5.dc42 w6.dc42 w1.dc42 | tail -1; \
	rm -f w?.dc42; \
	$(call has,w.image,Pascal.Obj Code.Obj Assembler.Obj Linker.Obj \
	  Sys1Lib.Obj IOSPasLib.Obj SysCall.Obj PasLibCall.Obj); \
	mv w.image $@

# The Office System installs from diskette 1; then it starts once, and is
# switched off
$(INSTALLED): $(OFFICE) $(P)/office.script $(DISKTOOLS) | $(EMU) $(C) $(W)
	cd $(W); \
	n=1; for f in $(OFFICE); do cp $$f o$$n.dc42; n=$$((n+1)); done; \
	$(BLANK_PROFILE5) o.image; \
	$(EMU) -pram "" -profile o.image -frames 600 -floppyboot -after 9000 \
	  -script $(call script,office.script) -png office.png \
	  o1.dc42 o2.dc42 o3.dc42 o4.dc42 o5.dc42 o1.dc42 | tail -1; \
	rm -f o?.dc42; \
	$(EMU) -pram "" -profile o.image -frames 1 \
	  -script "idle=1800,100000 png=office-desktop.png power idle=1800,100000" \
	  | tee office.log | tail -1; \
	grep -q "The Lisa is off" office.log \
	  || { echo "the Office System did not switch off" >&2; exit 1; }; \
	$(call has,o.image,system.os 'shell.Office System' QPLIB.OBJ TKLIB.OBJ); \
	mv o.image $@

# ---- the tool

# MacPaint 1.3, as the Computer History Museum published it
MACPAINT := $(R)/third_party/macpaint
$(STAGE)/PAINT-PAINTASM.TEXT: $(MACPAINT)/PaintAsm.a $(H)/macpaint2lisa.py | $(STAGE)
	python3 $(H)/macpaint2lisa.py $(MACPAINT)/PaintAsm.a $@
$(STAGE)/PAINT-LPASM.TEXT: $(R)/src/lpasm.text | $(STAGE)
	cp $< $@
$(STAGE)/PAINT-UMOUSE.TEXT: $(R)/src/umouse.pas | $(STAGE)
	cp $< $@
$(STAGE)/PAINT-UMACTB.TEXT: $(R)/src/umactb.pas | $(STAGE)
	cp $< $@
$(STAGE)/PAINT-MACPAINT.TEXT: $(MACPAINT)/MacPaint.p $(R)/src/glueint.pas \
  $(H)/macpaintp2lisa.py | $(STAGE)
	python3 $(H)/macpaintp2lisa.py $(MACPAINT)/MacPaint.p $(R)/src/glueint.pas $@
$(STAGE)/PAINT-GLUE.TEXT: $(R)/src/glue.pas | $(STAGE)
	cp $< $@
$(STAGE)/PAINT-FONT249.TEXT: $(R)/src/font249.txt $(H)/mkfont249.py | $(STAGE)
	python3 $(H)/mkfont249.py $< $@
$(STAGE)/PAINT-UPAINT.TEXT: $(R)/src/upaint.pas | $(STAGE)
	cp $< $@
$(STAGE)/PAINT-MPAINT.TEXT: $(R)/src/mpaint.pas | $(STAGE)
	cp $< $@
$(STAGE)/PAINT-PHRASE.TEXT: $(R)/src/phrase.text | $(STAGE)
	cp $< $@
$(STAGE)/PAINT-TOOLDISK.TEXT: $(R)/src/tooldisk.pas | $(STAGE)
	cp $< $@
$(STAGE)/PAINT-ICON.TEXT: $(H)/mkicon.py | $(STAGE)
	python3 $< $@
$(STAGE)/PAINT-MAKE.TEXT: $(R)/scripts/exec/PAINT-MAKE.TEXT | $(STAGE)
	cp $< $@

# The sources and the ToolKit go on a copy of the Workshop's ProFile; the
# Workshop builds the tool and writes it on a blank diskette, then switches
# the Lisa off (about two minutes)
$(OUT)/workshop.dc42: $(STAGED) $(WORKSHOP) $(WS8) $(WS9) $(P)/build.script \
  $(H)/checkbuild.py $(H)/mkbuilddisk.py $(H)/sourcelist.py \
  $(H)/blankdc42.py $(DISKTOOLS) | $(EMU) $(W)
	cd $(W); rm -f b.image tool.dc42; \
	$(PY) $(H)/mkbuilddisk.py $(WORKSHOP) $(STAGE) b.image $(COPIES) > /dev/null; \
	$(PY) $(H)/blankdc42.py tool.dc42; \
	$(EMU) -pram "" -ram 2048 -profile b.image -frames 14000 \
	  -script $(call script,build.script) -png build.png | tail -1; \
	$(PY) $(H)/checkbuild.py b.image; \
	mv tool.dc42 $@

# The Office System, finding no catalog on the diskette, offers to repair
# it: Repair, then Check (the diskette was "in use"), and it makes one,
# with the tool's name from the label PAINT/TOOLDISK wrote. Switching the
# Lisa off puts the diskette away
$(OUT)/catalog.dc42: $(OUT)/workshop.dc42 $(INSTALLED) $(P)/catalog.script \
  $(DISKTOOLS) | $(EMU) $(W)
	cd $(W); cp $(INSTALLED) los.image; cp $< tool.dc42; \
	$(EMU) -pram "" -ram 2048 -profile los.image -frames 1 \
	  -script $(call script,catalog.script) -png catalog.png | tee catalog.log | tail -1; \
	grep -q "The Lisa is off" catalog.log \
	  || { echo "the Lisa did not switch off" >&2; exit 1; }; \
	$(call has,tool.dc42,{!CATALOG}); \
	rm los.image; mv tool.dc42 $@

# The diskette as Apple's: its name and place on the desktop, a folder of
# examples with a picture painted in LisaPaint, and no pad of folders
$(OUT)/LisaPaint.dc42: $(OUT)/catalog.dc42 $(INSTALLED) $(P)/diskette.script \
  $(DISKTOOLS) | $(EMU) $(W)
	mkdir -p $(W)/diskette; cd $(W)/diskette; cp $(INSTALLED) los.image; cp $< tool.dc42; \
	$(EMU) -pram "" -ram 2048 -profile los.image -frames 1 \
	  -script "$$(sed 's/@VERSION@/$(VERSION)/' $(P)/diskette.script | tr '\n' ' ')" \
	  -png diskette.png | tee diskette.log | tail -1; \
	grep -q "The Lisa is off" diskette.log \
	  || { echo "the Lisa did not switch off" >&2; exit 1; }; \
	$(call has,tool.dc42,{!CATALOG} {T6801}obj {T6801}phrase {T6801}icon '{D[0-9]*T6801}'); \
	mv diskette-*.png ..; rm los.image; mv tool.dc42 $@

# The Office System with LisaPaint dragged from its diskette to the Disk
$(OUT)/LisaPaint.image: $(OUT)/LisaPaint.dc42 $(INSTALLED) $(P)/install.script \
  $(DISKTOOLS) | $(EMU) $(W)
	mkdir -p $(W)/install; cd $(W)/install; cp $(INSTALLED) profile.image; cp $< LisaPaint.dc42; \
	$(EMU) -pram "" -ram 2048 -profile profile.image -frames 1 \
	  -script $(call script,install.script) -png install.png | tee install.log | tail -1; \
	grep -q "The Lisa is off" install.log \
	  || { echo "the Lisa did not switch off" >&2; exit 1; }; \
	$(call has,profile.image,{T6801}obj {T6801}phrase {T6801}icon '{D[0-9]*T6801}'); \
	mv install-*.png ..; rm LisaPaint.dc42; mv profile.image $@

test: diskette $(P)/test.script | $(W)
	cd $(W); cp $(INSTALLED) los.image; cp $(OUT)/LisaPaint.dc42 LisaPaint.dc42; \
	$(EMU) -pram "" -ram 2048 -profile los.image -frames 1 \
	  -script $(call script,test.script) -png $(OUT)/test.png | tail -1; \
	mv los.image test.image; rm LisaPaint.dc42
	@echo "out/test.png: the tool's window"

# In a folder of its own, so that it can run while test does
test-menus: diskette $(P)/test-menus.script | $(W)
	mkdir -p $(W)/menus; cd $(W)/menus; cp $(INSTALLED) los.image; cp $(OUT)/LisaPaint.dc42 LisaPaint.dc42; \
	$(EMU) -pram "" -ram 2048 -profile los.image -frames 1 \
	  -script $(call script,test-menus.script) -png $(OUT)/test-menus.png | tail -1; \
	mv menus-*.png ..; rm los.image LisaPaint.dc42
	@echo "out/test-menus.png: the document, reopened"

test-cursors: diskette $(P)/test-cursors.script | $(W)
	mkdir -p $(W)/cursors; cd $(W)/cursors; cp $(INSTALLED) los.image; cp $(OUT)/LisaPaint.dc42 LisaPaint.dc42; \
	$(EMU) -pram "" -ram 2048 -profile los.image -frames 1 \
	  -script $(call script,test-cursors.script) -png $(OUT)/test-cursors.png | tail -1; \
	mv cursors-*.png ..; rm los.image LisaPaint.dc42
	@echo "out/test-cursors.png: the document, reopened"

test-calculator: diskette $(P)/test-calculator.script | $(W)
	mkdir -p $(W)/calculator; cd $(W)/calculator; cp $(INSTALLED) los.image; cp $(OUT)/LisaPaint.dc42 LisaPaint.dc42; \
	$(EMU) -pram "" -ram 2048 -profile los.image -frames 1 \
	  -script $(call script,test-calculator.script) -png $(OUT)/test-calculator.png | tail -1; \
	mv calculator-*.png ..; rm los.image LisaPaint.dc42
	@echo "out/test-calculator.png: the document, reopened"

test-text: diskette $(P)/test-text.script | $(W)
	mkdir -p $(W)/text; cd $(W)/text; cp $(INSTALLED) los.image; cp $(OUT)/LisaPaint.dc42 LisaPaint.dc42; \
	$(EMU) -pram "" -ram 2048 -profile los.image -frames 1 \
	  -script $(call script,test-text.script) -png $(OUT)/test-text.png | tail -1; \
	mv text-*.png ..; rm los.image LisaPaint.dc42
	@echo "out/test-text.png: the document, reopened"

test-dialogs: diskette $(P)/test-dialogs.script | $(W)
	mkdir -p $(W)/dialogs; cd $(W)/dialogs; cp $(INSTALLED) los.image; cp $(OUT)/LisaPaint.dc42 LisaPaint.dc42; \
	$(EMU) -pram "" -ram 2048 -profile los.image -frames 1 \
	  -script $(call script,test-dialogs.script) -png $(OUT)/test-dialogs.png | tail -1; \
	mv dialogs-*.png ..; rm los.image LisaPaint.dc42
	@echo "out/test-dialogs.png: the document, reopened"

# From the hard disk: the diskette has no room for two open documents
test-clipboard: image $(P)/test-clipboard.script | $(W)
	mkdir -p $(W)/clipboard; cd $(W)/clipboard; cp $(OUT)/LisaPaint.image los.image; \
	$(EMU) -pram "" -ram 2048 -profile los.image -frames 1 \
	  -script $(call script,test-clipboard.script) -png $(OUT)/test-clipboard.png | tail -1; \
	mv clipboard-*.png ..; rm los.image
	@echo "out/test-clipboard.png: the document, reopened"

test-fixes: diskette $(P)/test-fixes.script | $(W)
	mkdir -p $(W)/fixes; cd $(W)/fixes; cp $(INSTALLED) los.image; cp $(OUT)/LisaPaint.dc42 LisaPaint.dc42; \
	$(EMU) -pram "" -ram 2048 -profile los.image -frames 1 \
	  -script $(call script,test-fixes.script) -png $(OUT)/test-fixes.png | tail -1; \
	mv fixes-*.png ..; rm los.image LisaPaint.dc42
	@echo "out/test-fixes.png: the document named Paint1, reopened"

# The same disk, with an ImageWriter on the serial port B in Preferences
$(PRINTER): $(INSTALLED) $(P)/printer.script | $(W)
	mkdir -p $(W)/printer; cd $(W)/printer; cp $(INSTALLED) los.image; \
	$(EMU) -pram "" -serial-b imagewriter:none -profile los.image -frames 1 \
	  -script $(call script,printer.script) | tail -1; \
	mv los.image $@

test-print: diskette $(PRINTER) $(P)/test-print.script | $(W)
	mkdir -p $(W)/print; cd $(W)/print; cp $(PRINTER) los.image; cp $(OUT)/LisaPaint.dc42 LisaPaint.dc42; \
	$(EMU) -pram "" -ram 2048 -serial-b imagewriter:print-page -profile los.image -frames 1 \
	  -script $(call script,test-print.script) -png $(OUT)/test-print.png | tail -1; \
	mv print-*.png ..; rm los.image LisaPaint.dc42
	@echo "out/work/print-page_*.png: the pages; out/test-print.png: the document, reopened"

# On the Lisa of 1 MB izlisa has by default, and with no diskette
test-image: image $(P)/test-image.script $(H)/checkimage.py | $(W)
	mkdir -p $(W)/image; cd $(W)/image; cp $(OUT)/LisaPaint.image los.image; \
	$(EMU) -pram "" -profile los.image -frames 1 \
	  -script $(call script,test-image.script) -png end.png | tee image.log | tail -1; \
	grep -q "The Lisa is off" image.log \
	  || { echo "the Lisa did not switch off" >&2; exit 1; }; \
	python3 $(H)/checkimage.py image-paint.png image-reopen.png; \
	cp image-reopen.png $(OUT)/test-image.png; mv image-*.png ..; rm los.image
	@echo "out/test-image.png: a document painted from out/LisaPaint.image, reopened"

test-all: test test-menus test-cursors test-dialogs test-clipboard test-calculator test-text test-print test-fixes test-image
