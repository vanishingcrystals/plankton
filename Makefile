# Plankton - cross-building the Windows version on Linux
#
#   make                 plankton.exe and bin/kbrun.exe
#   make help            docs/plankton.hlp (needs the kbc docs, see KBC)
#   make test            the unit tests of the core (runs on Linux)
#   make package         the folder out/Plankton, ready to zip
#   make installer       out/plankton-1.0.0-setup.exe (needs makensis)
#
# On Windows use build.bat instead.

VERSION  = 1.0.0
FBC      = fbc
WINDRES  = x86_64-w64-mingw32-windres
STRIP    = x86_64-w64-mingw32-strip
TARGET   = -target x86_64-w64-mingw32

# where the other parts come from
KBC      = ../kalkulbasic
TCC      = ../tinycc/win64
GDB      = ../gdb-build
PTHREAD  = /usr/x86_64-w64-mingw32/lib/libwinpthread-1.dll

SRC      = $(wildcard src/*.bas src/*/*.bi)
OUT      = out/Plankton

all: plankton.exe bin/kbrun.exe

plankton.exe: $(SRC) res/plankton.o
	$(FBC) $(TARGET) -s gui -mt src/plankton.bas res/plankton.o -x $@

res/plankton.o: res/plankton.rc res/plankton.manifest $(wildcard res/*.bmp res/*.ico)
	cd res && $(WINDRES) -O coff plankton.rc -o plankton.o

bin/kbrun.exe: kbrun/kbrun.bas
	mkdir -p bin
	$(FBC) $(TARGET) -s console kbrun/kbrun.bas -x $@

help: docs/plankton.hlp

docs/plankton.hlp: tools/mkhelp.py docs/src/plankton.txt docs/src/zelle.txt $(wildcard $(KBC)/docs/*.md)
	python3 tools/mkhelp.py $(KBC)/docs $@

test:
	$(FBC) -mt tests/core_test.bas -x tests/core_test
	tests/core_test $(KBC)/docs/keywords.ini

package: all help
	rm -rf $(OUT)
	mkdir -p $(OUT)/bin $(OUT)/tcc $(OUT)/gdb $(OUT)/docs
	cp plankton.exe package/readme.txt $(OUT)/
	$(STRIP) $(OUT)/plankton.exe
	cp $(KBC)/bin/kbc.exe bin/kbrun.exe $(OUT)/bin/
	$(STRIP) $(OUT)/bin/kbc.exe
	cp -r $(TCC)/* $(OUT)/tcc/
	cp $(GDB)/gdb/gdb.exe $(PTHREAD) $(OUT)/gdb/
	$(STRIP) $(OUT)/gdb/gdb.exe
	cp -r zelle templates $(KBC)/examples $(OUT)/
	cp docs/plankton.hlp package/licences.txt $(OUT)/docs/
	cp $(KBC)/docs/MANUAL.md $(KBC)/docs/COMMANDS.md $(KBC)/docs/RUNTIME.md $(KBC)/docs/keywords.ini $(OUT)/docs/
	cp $(KBC)/docs/CHANGES.txt $(OUT)/docs/kbc-changes.txt

installer: package
	cd installer && makensis -V2 -DSRC=../$(OUT) -DVERSION=$(VERSION) plankton.nsi
	mv installer/plankton-$(VERSION)-setup.exe out/

clean:
	rm -f plankton.exe bin/kbrun.exe res/plankton.o tests/core_test

.PHONY: all help test package installer clean
